#!/usr/bin/env bash
# Servidor OpenVPN con su propia autoridad de certificados. Para Ubuntu 24.04.
#
#   sudo ./vpn.sh montar 192.168.1.0/24          el servidor, con paso a esa red y a ninguna otra
#   sudo ./vpn.sh alta movil mi-casa.duckdns.org   crea movil.ovpn, para un solo aparato
#   sudo ./vpn.sh baja movil                       ese perfil deja de valer
set -euo pipefail

AQUI=$(cd "$(dirname "$0")" && pwd)
SERVIDOR=/etc/openvpn/server
SERVICIO=openvpn-server@server

export EASYRSA_PKI=/etc/openvpn/ca EASYRSA_BATCH=1
export EASYRSA_ALGO=ec EASYRSA_CURVE=secp384r1 EASYRSA_DIGEST=sha384
export EASYRSA_CRL_DAYS=3650    # de fábrica son 180, y con la lista de bajas caducada no entra nadie

easyrsa() { /usr/share/easy-rsa/easyrsa "$@"; }
muere() { echo "$*" >&2; exit 1; }
nombre() { [[ ${1:-} =~ ^[a-z0-9][a-z0-9-]*$ && $1 != servidor ]] || muere "El nombre, con minúsculas, números y guiones"; }

publica_bajas() {
    easyrsa gen-crl
    install -m 644 "$EASYRSA_PKI/crl.pem" "$SERVIDOR/crl.pem"    # OpenVPN la lee ya sin permisos de administrador
}

montar() {
    local red=${1:-} direccion mascara
    [[ ! -e $EASYRSA_PKI ]] || muere "Ya hay una autoridad en $EASYRSA_PKI: no la piso"
    [[ -n $red ]] || muere "Falta la red de casa, por ejemplo 192.168.1.0/24"
    read -r direccion mascara < <(python3 -c 'import ipaddress, sys; r = ipaddress.ip_network(sys.argv[1]); print(r.network_address, r.netmask)' "$red")
    [[ -n ${mascara:-} ]] || muere "«$red» no es una red"

    apt-get update -qq
    apt-get install -y -qq openvpn easy-rsa nftables
    umask 077

    easyrsa init-pki
    EASYRSA_REQ_CN="Autoridad de mi VPN" easyrsa build-ca      # pide una contraseña: es la que firma los perfiles
    EASYRSA_PASSOUT="" easyrsa build-server-full servidor nopass
    install -m 644 "$EASYRSA_PKI/ca.crt" "$EASYRSA_PKI/issued/servidor.crt" "$SERVIDOR/"
    install -m 600 "$EASYRSA_PKI/private/servidor.key" "$SERVIDOR/"
    openvpn --genkey secret "$SERVIDOR/ta.key"
    publica_bajas

    { cat "$AQUI/servidor.conf"; echo "push \"route $direccion $mascara\""; } > "$SERVIDOR/server.conf"
    sed "s|@RED@|$red|" "$AQUI/paso.nft" > /etc/openvpn/paso.nft
    echo "net.ipv4.ip_forward = 1" | install -m 644 /dev/stdin /etc/sysctl.d/90-vpn.conf
    sysctl -q -p /etc/sysctl.d/90-vpn.conf
    # Las reglas de paso se ponen y se quitan con el servicio
    install -d -m 755 "/etc/systemd/system/$SERVICIO.service.d"
    install -m 644 /dev/stdin "/etc/systemd/system/$SERVICIO.service.d/paso.conf" <<'FIN'
[Service]
ExecStartPre=+/usr/sbin/nft -f /etc/openvpn/paso.nft
ExecStopPost=+-/usr/sbin/nft delete table ip vpn
FIN
    systemctl daemon-reload
    systemctl enable --now "$SERVICIO"
    echo "Servidor en marcha. Falta abrir el puerto UDP 1194 en el router hacia este equipo."
}

alta() {
    local n=${1:-} direccion=${2:-} perfil
    nombre "$n"
    [[ $direccion =~ ^[A-Za-z0-9.:-]+$ ]] || muere "Falta la dirección de casa: un dominio o una IP"
    perfil=$AQUI/$n.ovpn
    [[ ! -e $perfil ]] || muere "Ya existe $perfil"
    umask 077
    easyrsa build-client-full "$n"    # pide una contraseña para el perfil y la de la autoridad
    {
        cat <<FIN
client
dev tun
proto udp
remote $direccion 1194
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
verify-x509-name servidor name
tls-version-min 1.2
data-ciphers AES-256-GCM:CHACHA20-POLY1305
auth-nocache
verb 3
FIN
        echo "<ca>"; cat "$EASYRSA_PKI/ca.crt"; echo "</ca>"
        echo "<cert>"; openssl x509 -in "$EASYRSA_PKI/issued/$n.crt"; echo "</cert>"
        echo "<key>"; cat "$EASYRSA_PKI/private/$n.key"; echo "</key>"
        echo "<tls-crypt>"; cat "$SERVIDOR/ta.key"; echo "</tls-crypt>"
    } > "$perfil"
    chown "${SUDO_UID:-0}:${SUDO_GID:-0}" "$perfil"
    # La llave es del aparato. El servidor no se queda copia
    rm -f "$EASYRSA_PKI/private/$n.key" "$EASYRSA_PKI/inline/$n.inline" "$EASYRSA_PKI/inline/private/$n.inline"
    echo "Creado $perfil. Pásalo por un sitio seguro y bórralo de aquí."
}

baja() {
    nombre "${1:-}"
    easyrsa revoke "$1"
    publica_bajas
    systemctl restart "$SERVICIO"    # si estaba dentro, sale ahora
    echo "$1 ya no puede entrar."
}

[[ $EUID -eq 0 ]] || muere "Hace falta sudo"
case ${1:-} in
    montar | alta | baja) "$@" ;;
    *) muere "Uso: sudo ./vpn.sh montar RED | alta NOMBRE DIRECCION | baja NOMBRE" ;;
esac
