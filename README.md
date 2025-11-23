# Servidor OpenVPN en Linux (CA, certificados, clientes y pruebas)

Este proyecto forma parte de mi formación en el Bootcamp de Ciberseguridad Full Stack de KeepCoding.  
Aquí despliego un **servidor OpenVPN completo**, incluyendo:

- Creación de una CA (Autoridad Certificadora)
- Generación de certificados y claves del servidor
- Configuración del archivo `server.conf`
- Creación de clientes (Windows y móvil)
- Pruebas de conexión en red local (LAN)
- Pruebas de conexión desde fuera de la red (WAN)

El objetivo es simular un entorno real de VPN para administración remota segura.

---

## 🚀 Tecnologías utilizadas
- Ubuntu Linux  
- OpenVPN  
- Easy-RSA  
- Certificados SSL  
- Redes privadas virtuales (VPN)  
- Firewall / apertura de puertos  

---

## 🧩 Arquitectura del despliegue

El sistema está compuesto por:

- **Servidor Ubuntu** con OpenVPN  
- **CA local** creada con Easy-RSA  
- Certificados y claves:  
  - CA  
  - Server  
  - Client  
- **Puerto UDP 1194** abierto en el router  
- Clientes configurados:  
  - **Windows (.ovpn)**  
  - **Smartphone (.ovpn + app OpenVPN)**  

---

## 📦 Instalación de OpenVPN y Easy-RSA

```bash
sudo apt update
sudo apt install openvpn easy-rsa
```

---

## 🔐 Crear la CA (Autoridad Certificadora)

```bash
make-cadir ~/openvpn-ca
cd ~/openvpn-ca
./easyrsa init-pki
./easyrsa build-ca
```

---

## 🔑 Generar certificado y clave del servidor

```bash
./easyrsa gen-req server nopass
./easyrsa sign-req server server
```

---

## 📁 Generar claves Diffie-Hellman y TLS

```bash
./easyrsa gen-dh
openvpn --genkey --secret ta.key
```

---

## 📝 Configuración del servidor OpenVPN (`server.conf`)

```bash
sudo nano /etc/openvpn/server/server.conf
```

Contenido básico:

```conf
port 1194
proto udp
dev tun
ca ca.crt
cert server.crt
key server.key
dh dh.pem
server 10.8.0.0 255.255.255.0
keepalive 10 120
persist-key
persist-tun
user nobody
group nogroup
cipher AES-256-CBC
auth SHA256
status openvpn-status.log
verb 3
```

---

## ▶️ Activar el servidor OpenVPN

```bash
sudo systemctl enable openvpn-server@server
sudo systemctl start openvpn-server@server
sudo systemctl status openvpn-server@server
```

---

## 📦 Generar cliente Windows / móvil

```bash
./easyrsa gen-req client1 nopass
./easyrsa sign-req client client1
```

Exportar perfil `.ovpn`:

```bash
sudo nano client1.ovpn
```

Contenido del `.ovpn`:

```
client
dev tun
proto udp
remote TU_IP_PUBLICA 1194
resolv-retry infinite
nobind
persist-key
persist-tun
cipher AES-256-CBC
auth SHA256
key-direction 1
```

Luego añadir:

- `ca.crt`
- `client1.crt`
- `client1.key`
- `ta.key`

---

## 🌐 Abrir el puerto UDP 1194 en el router

- Protocolo: **UDP**
- Puerto: **1194**
- IP interna del servidor Linux

---

## 🧪 Pruebas realizadas

**1. Conexión desde la LAN:**  
- Cliente Windows  
- Cliente móvil  
→ Conexión establecida correctamente  

**2. Conexión desde fuera (WAN):**  
- Usando IP pública  
→ La VPN funciona desde Internet  

**3. Ping a máquinas internas:**  
→ El túnel enruta tráfico correctamente  

---

## 📘 Qué aprendí

- Crear una Autoridad Certificadora (CA)  
- Generar certificados y claves  
- Configurar un servidor VPN real  
- Crear clientes Windows y móviles  
- Abrir puertos y probar conectividad  
- Asegurar accesos remotos con OpenVPN  
