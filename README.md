<p><picture><source media="(max-width: 860px)" srcset=".github/img/portada-movil.svg"><img src=".github/img/portada.svg" width="100%" alt="OpenVPN. Entrar en la red de casa desde fuera sin abrirla a todos. Con su propia autoridad de certificados."></picture></p>

**[En mi web](https://nicolasnavares.es/proyectos/infraestructura)** &nbsp;·&nbsp; [Montarla](#montarla) &nbsp;·&nbsp; [Lo que mira quien defiende](#lo-que-mira-quien-defiende) &nbsp;·&nbsp; [Lo que corregí](#lo-que-corregí) &nbsp;·&nbsp; [English](#in-english)

Una VPN para entrar en la red de casa desde la calle. Cada aparato tiene su propio perfil, firmado por una autoridad de certificados que también está hecha aquí. Si se pierde un móvil, se da de baja el suyo y los demás siguen igual.

Es una práctica del bootcamp de ciberseguridad de KeepCoding, de noviembre de 2025. Un año después la repasé y corregí lo que estaba mal.

## Montarla

En un Ubuntu 24.04 de casa, con el puerto UDP 1194 del router apuntando a él:

```bash
sudo ./vpn.sh montar 192.168.1.0/24             # el servidor, con paso solo a esa red
sudo ./vpn.sh alta movil mi-casa.duckdns.org    # crea movil.ovpn, protegido con contraseña
sudo ./vpn.sh baja movil                        # ese perfil deja de valer
```

| Decisión | Por qué |
|:--|:--|
| Sin la clave `tls-crypt`, el puerto no contesta | Desde Internet parece que no hay nada |
| Desde la VPN se llega a una red y a ninguna otra | Un perfil robado no abre todo |
| El servidor no se queda copia de la llave de cada perfil | Si entran en él, no se llevan las de los demás |
| La lista de bajas dura diez años | De fábrica caduca a los 180 días, y ese día no entra nadie |

## Lo que mira quien defiende

`journalctl -u openvpn-server@server` cuenta tres historias muy distintas:

| Si dice | Qué ha pasado | Qué haría |
|:--|:--|:--|
| `tls-crypt unwrapping failed` | Alguien ha llamado al puerto sin la clave | Nada. Es ruido de Internet y no ha recibido respuesta |
| `certificate revoked` | Han usado un perfil dado de baja | Avisar. Ese fichero lo tiene quien no debe |
| `new connection by client 'movil'` | El mismo perfil ha entrado dos veces | Preguntar a su dueño. Si acaba de cambiar de wifi a datos, es normal. Si no, alguien ha copiado el perfil |

## Lo que corregí

A la primera guía le faltaban pasos. Copiada tal cual, no arrancaba:

| Antes | Ahora |
|:--|:--|
| Los certificados no se copiaban a la carpeta del servidor | Se copian, con los permisos justos |
| Se creaba la clave `ta.key`, pero el servidor no la usaba | La usa, y además cifra el saludo |
| No había paso hacia la red de casa | Está en [`paso.nft`](paso.nft), y solo a esa red |
| El cliente no comprobaba que hablaba con el servidor de verdad | Lo comprueba |
| Las llaves de los clientes no tenían contraseña | Se pide al crear cada perfil |
| Pedía un cifrado antiguo, AES-256-CBC | Pide AES-256-GCM |

## Comprobarlo

[`prueba.sh`](prueba.sh) monta en un solo equipo un cliente de fuera, el servidor y dos redes de casa. Mira que el puerto no conteste a un desconocido, que sin VPN no se llegue, que con ella se llegue a una red y no a la otra, y que un perfil dado de baja no entre y quede apuntado. [GitHub lo hace en cada cambio](https://github.com/niconavares/openvpn-server/actions).

## Límites

- **La autoridad está en el propio servidor.** Su llave tiene contraseña, pero lo correcto es guardarla en otro equipo, apagado.
- **Con Docker o `ufw` en el mismo equipo hay que abrir el paso.** Los dos cierran el tráfico entre redes por su cuenta.

**Los otros servicios que monté:** [Zabbix](https://github.com/niconavares/zabbix-docker) &nbsp;·&nbsp; [Nextcloud](https://github.com/niconavares/nextcloud-docker) &nbsp;·&nbsp; [Apache con HTTPS](https://github.com/niconavares/apache-https-duckdns) &nbsp;·&nbsp; [Redmine](https://github.com/niconavares/redmine-manual-install)

## In English

<details>
<summary><b>An OpenVPN server with its own certificate authority, one profile per device</b><br></summary>
<br>

Coursework from the KeepCoding cybersecurity bootcamp (November 2025), reviewed a year later.

One script sets up the server, adds a device or revokes it. The port does not answer anyone without the shared key, VPN clients can only reach one home network, and each profile is protected with a password.

The README explains what three log messages mean for a defender: background noise, a revoked profile being used, and the same profile connecting twice.

The first guide did not work as written: certificates were never copied to the server folder, a key was created but not used, and there was no route to the home network. `prueba.sh` now builds an outside client, the server and two home networks on one machine and checks all of this. GitHub Actions runs it on every change.

</details>

<br>

<a href="https://nicolasnavares.es"><picture><source media="(max-width: 860px)" srcset=".github/img/pie-movil.svg"><img src=".github/img/pie.svg" width="100%" alt="Nicolás Navares, analista de ciberseguridad junior. Busco mi primer puesto en un SOC o en un Blue Team. nicolasnavares.es"></picture></a>
