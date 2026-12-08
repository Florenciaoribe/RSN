nano ~/.aws/credentials
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1

aws sts get-caller-identity



CERTIFICADO 443 

# 1. Entrar al frontend por SSH
cd ~/Baixades/examen/AWS

FRONT=$(cd 02-ec2 && tofu output -raw frontend_public_ip)

ssh -i "labsuser(1).pem" ubuntu@"$FRONT"

# 2, Crear el certificado con OpenSSL
umask 077
openssl genrsa -out pruebaexamen.key 2048

openssl req -new \
  -key pruebaexamen.key \
  -out pruebaexamen.csr \
  -subj "/CN=pruebaexamen"


  sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
-keyout /etc/ssl/private/examen.key \
-out /etc/ssl/certs/examen.crt \
-subj "/CN=pruebaexamen" \
-addext "subjectAltName=DNS:pruebaexamen"



```bash
openssl x509 -req -days 365 -in arboles.csr -signkey arboles.key -out arboles.crt
```
 # 3. Copiar el certificado a las carpetas de Apache
sudo install -m 600 pruebaexamen.key /etc/ssl/private/pruebaexamen.key
sudo install -m 644 pruebaexamen.crt /etc/ssl/certs/pruebaexamen.crt

# 4, Configurar el VirtualHost HTTPS
<VirtualHost *:80>
    ServerName pruebaexamen
    DocumentRoot /var/www/html/pruebaexamen
</VirtualHost>


<VirtualHost *:443>
    ServerName pruebaexamen
    DocumentRoot /var/www/html/pruebaexamen

    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/examen.crt
    SSLCertificateKeyFile /etc/ssl/private/examen.key
</VirtualHost>


# 5. Activar y comprobar Apache
sudo a2ensite pruebaexamen.conf
sudo apache2ctl configtest

# 6. Probar HTTPS
Desde la EC2:
curl -k -I --resolve pruebaexamen:443:127.0.0.1 https://pruebaexamen/


# 7. Comprueba el puerto 443 en AWS
Entra en:

EC2 → Instancias → Frontend → Seguridad → Grupo de seguridad → Reglas de entrada

Comprueba que tengas esta regla:
Tipo	Protocolo	Puerto	Origen
HTTPS	TCP	443	Tu IP pública /32

# Copia con tar
mkdir -p ~/backups
sudo tar -czvf ~/backups/web.tar.gz -C /var/www/html pruebaexamen




cd ~/Baixades/examen/AWS

for modulo in 06-efs 05-ami-backend 04-paiportarbolado 03-servicios 02-ec2 01-redes; do
    echo "========== DESTRUYENDO $modulo =========="

    (cd "$modulo" && tofu destroy) || {
        echo "ERROR: se ha detenido en $modulo"
        break
    }
done


# TOKEN PROXMOX
a3852101-501f-4771-9972-85bc7e461b0a


# MIKROTIK
## SSH
ssh admin@192.168.30.1

## 1. Modificar las IP de las interfaces
Modificarlas
/ip address set [find where interface=ether1] address=192.168.10.1/24
/ip address set [find where interface=ether2] address=192.168.20.1/24

Crearlas
/ip address add address=192.168.10.1/24 interface=ether1
/ip address add address=192.168.20.1/24 interface=ether2

## 2. Crear los pools DHCP

Pool de la DMZ:
/ip pool add name=pool-dmz ranges=192.168.10.100-192.168.10.199

Pool de la LAN:
/ip pool add name=pool-lan ranges=192.168.20.100-192.168.20.199

- Modificar:
/ip pool set [find where name="pool-dmz"] ranges=192.168.10.100-192.168.10.199
/ip pool set [find where name="pool-lan"] ranges=192.168.20.100-192.168.20.199

## 3. Configurar las redes DHCP

DMZ:
/ip dhcp-server network add address=192.168.10.0/24 gateway=192.168.10.1 dns-server=1.1.1.1,10.239.3.7

LAN:
/ip dhcp-server network add address=192.168.20.0/24 gateway=192.168.20.1 dns-server=1.1.1.1,10.239.3.7

- Modificar: 
/ip dhcp-server network set [find where address=192.168.10.0/24] gateway=192.168.10.1 dns-server=1.1.1.1,8.8.8.8

/ip dhcp-server network set [find where address=192.168.20.0/24] gateway=192.168.20.1 dns-server=1.1.1.1,8.8.8.8

## 4. Crear los servidores DHCP

Servidor DHCP de la DMZ:
/ip dhcp-server add name=dhcp-dmz interface=ether1 address-pool=pool-dmz lease-time=10h30m disabled=no

Servidor DHCP de la LAN:
/ip dhcp-server add name=dhcp-lan interface=ether2 address-pool=pool-lan lease-time=10h30m disabled=no

- Modificar: 
/ip dhcp-server set [find where name="dhcp-dmz"] interface=ether1 address-pool=pool-dmz lease-time=10h30m disabled=no

/ip dhcp-server set [find where name="dhcp-lan"] interface=ether2 address-pool=pool-lan lease-time=10h30m disabled=no

## 5. Configurar el firewall

Permitir MariaDB
/ip firewall filter add chain=forward action=accept connection-state=new protocol=tcp src-address=192.168.10.15 dst-address=192.168.20.15 dst-port=3306 comment="EXAMEN permitir MariaDB"
Modificar: /ip firewall filter set [find where comment="EXAMEN permitir MariaDB"] src-address=192.168.10.15 dst-address=192.168.20.15 dst-port=3306

Bloquear DMZ hacia LAN
/ip firewall filter add chain=forward action=drop src-address=192.168.10.0/24 dst-address=192.168.20.0/24 comment="EXAMEN bloquear DMZ LAN"
Modificar: /ip firewall filter set [find where comment="EXAMEN bloquear DMZ LAN"] src-address=192.168.10.0/24 dst-address=192.168.20.0/24


## 6. Modificar el NAT
Redirigir HTTP hacia el frontend nuevo:
/ip firewall nat set [find where comment="HTTP hacia servidor DMZ"] to-addresses=192.168.10.15 to-ports=80

También habría que adaptar la regla del firewall que permite el HTTP exterior, actualmente dirigida al servidor antiguo:
/ip firewall filter set [find where comment="Permitir HTTP exterior a DMZ"] dst-address=192.168.10.15 dst-port=80

# PASOS:
1. **MikroTik**: configurar ether1 (DMZ: 192.168.10.1) y ether2 (LAN: 192.168.20.1). Revisar DHCP, firewall y NAT.

2.  **WiFi**: seleccionar el Security Profile wifiedu en wlan1 y comprobar que tenemos Internet.

3. **Proxmox**: entrar en System → Network y preparar las nuevas IP:
- vmbr1 (DMZ): 192.168.10.5/24.
- vmbr0 (LAN): 192.168.20.5/24, gateway 192.168.20.1.
4. **Cambiar cables**: pasar de ether3 y ether4 a ether1 y ether2. Aplicar las nuevas IP desde la consola de VirtualBox para no perder el acceso.

5. **Hosts**: actualizar /etc/hosts de Proxmox con la nueva IP 192.168.20.5.

6. **Comprobar**: acceder a https://192.168.20.5:8006 y verificar la conectividad.

7. **OpenTofu**: adaptar las IP del frontend (192.168.10.15) y backend (192.168.20.15), desplegar y comprobar MariaDB, CRUD y HTTPS.