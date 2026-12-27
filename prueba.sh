#!/usr/bin/env bash
# Prueba de punta a punta en un solo equipo, con cada parte en su propia red aislada:
#
#   fuera (198.51.100.2)  →  servidor  →  casa (192.168.77.10)
#                                      →  trabajo (192.168.88.10), a la que no se debe llegar
#
# Instala el servidor de verdad: solo para una máquina de usar y tirar. La usa GitHub en cada cambio.
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID -eq 0 ]] || { echo "Hace falta sudo" >&2; exit 1; }
[[ ${CI:-} == true || ${1:-} == --si ]] || { echo "Esto cambia el equipo. Si es de usar y tirar: sudo ./prueba.sh --si" >&2; exit 1; }

T=$(mktemp -d)
bien() { echo "  bien   $*"; }
mal() {
    echo "  MAL    $*" >&2
    tail -n 40 "$T"/*.log >&2 2>/dev/null || true
    journalctl -u openvpn-server@server --no-pager -n 60 >&2
    exit 1
}

aislada() {    # nombre, dirección del servidor, dirección del otro lado
    ip netns add "$1"
    ip link add "v-$1" type veth peer name eth0 netns "$1"
    ip addr add "$2/24" dev "v-$1"
    ip link set "v-$1" up
    ip -n "$1" link set lo up
    ip -n "$1" addr add "$3/24" dev eth0
    ip -n "$1" link set eth0 up
}
debe()    { local que=$1; shift; if "$@"; then bien "$que"; else mal "$que"; fi; }
no_debe() { local que=$1; shift; if "$@"; then mal "$que"; else bien "$que"; fi; }

desde_fuera() { ip netns exec fuera "$@"; }
llega() { desde_fuera ping -c 2 -W 2 "$1" >/dev/null 2>&1; }

contesta_a_un_desconocido() {    # el saludo normal de OpenVPN, sin la clave
    desde_fuera python3 - <<'PY'
import socket, sys
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.settimeout(4)
s.sendto(b"\x38" + b"12345678" + b"\x00" * 5, ("198.51.100.1", 1194))
try:
    s.recvfrom(2048)
except socket.timeout:
    sys.exit(1)
PY
}

conecta() {    # nombre del registro, segundos de espera
    desde_fuera openvpn --config movil.ovpn --askpass "$T/clave" --daemon --writepid "$T/pid" --log "$T/$1.log"
    for _ in $(seq "$2"); do
        if grep -q 'Initialization Sequence Completed' "$T/$1.log"; then return 0; fi
        sleep 1
    done
    return 1
}
desconecta() { kill "$(cat "$T/pid")" 2>/dev/null || true; sleep 2; }
rastro() { journalctl -u openvpn-server@server --no-pager > "$T/servidor.log"; grep 'certificate revoked' "$T/servidor.log" | tail -n 1; }

echo "Preparando las redes y el servidor"
aislada fuera 198.51.100.1 198.51.100.2
aislada casa 192.168.77.1 192.168.77.10
aislada trabajo 192.168.88.1 192.168.88.10
if command -v iptables >/dev/null; then iptables -P FORWARD ACCEPT; fi    # con Docker instalado, cierra el paso entre redes
# Dos líneas iguales: si la entrada y la salida leen el mismo fichero, OpenSSL usa una para cada cosa
printf '%s\n%s\n' prueba-de-usar-y-tirar prueba-de-usar-y-tirar > "$T/clave"
export EASYRSA_PASSIN="file:$T/clave" EASYRSA_PASSOUT="file:$T/clave"
{ ./vpn.sh montar 192.168.77.0/24 && ./vpn.sh alta movil 198.51.100.1; } > "$T/montaje.log" 2>&1 || mal "no se ha podido montar"

echo "Comprobaciones"
no_debe "el puerto no contesta a quien no tiene la clave" contesta_a_un_desconocido
no_debe "sin la VPN no se llega a casa" llega 192.168.77.10
debe "el cliente conecta" conecta primera 30
debe "con la VPN se llega a casa" llega 192.168.77.10
ip -n fuera route add 192.168.88.0/24 via 10.8.0.1
no_debe "y a ninguna otra red" llega 192.168.88.10
desconecta

./vpn.sh baja movil > "$T/baja.log" 2>&1 || mal "no se ha podido dar de baja"
no_debe "dado de baja, ya no entra" conecta segunda 20
desconecta
debe "y el intento queda en el registro" rastro
