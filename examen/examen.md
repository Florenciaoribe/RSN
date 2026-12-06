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