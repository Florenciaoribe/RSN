#!/usr/bin/env bash
set -euo pipefail
WEB_DIR="${1:?Directorio web}"
HTTPS_NAME="${2:?Nombre HTTPS}"
FRONT_IP="${3:?IP frontend}"
[[ "$WEB_DIR" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
[[ "$HTTPS_NAME" =~ ^[a-z0-9.-]+$ && "$HTTPS_NAME" == *.* ]] || exit 1
[[ "$FRONT_IP" =~ ^[0-9.]+$ ]] || exit 1
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y apache2 php libapache2-mod-php php-mysql php-cli openssl ca-certificates curl
systemctl enable --now apache2
mkdir -p "/var/www/html/$WEB_DIR"
tar -xzf /root/paiporta-app.tar.gz -C "/var/www/html/$WEB_DIR"
install -d -o www-data -g www-data -m 0770 "/var/www/html/$WEB_DIR/uploads" "/var/www/html/$WEB_DIR/logs"
chown -R root:www-data "/var/www/html/$WEB_DIR"
chmod -R u=rwX,g=rX,o=rX "/var/www/html/$WEB_DIR"
chmod 0770 "/var/www/html/$WEB_DIR/uploads" "/var/www/html/$WEB_DIR/logs"
# El config.php ya se habrá subido y va con permisos restrictivos.
# El certificado se genera en el LXC, nunca se copia una clave privada al proyecto de OpenTofu.
# SAN admite el nombre elegido por el usuario y la IP real del frontend.
install -d -m 0755 /etc/ssl/certs /etc/ssl/private
if [[ ! -s /etc/ssl/private/paiporta-examen.key || ! -s /etc/ssl/certs/paiporta-examen.crt ]] \
   || ! openssl x509 -in /etc/ssl/certs/paiporta-examen.crt -noout -checkhost "$HTTPS_NAME" >/dev/null 2>&1 \
   || ! openssl x509 -in /etc/ssl/certs/paiporta-examen.crt -noout -checkip "$FRONT_IP" >/dev/null 2>&1; then
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/paiporta-examen.key \
    -out /etc/ssl/certs/paiporta-examen.crt \
    -subj "/CN=$HTTPS_NAME" \
    -addext "subjectAltName=DNS:$HTTPS_NAME,IP:$FRONT_IP"
fi
chmod 0600 /etc/ssl/private/paiporta-examen.key
chmod 0644 /etc/ssl/certs/paiporta-examen.crt

cat > /etc/apache2/sites-available/paiporta-examen.conf <<EOF
<VirtualHost *:80>
    ServerName $HTTPS_NAME
    DocumentRoot /var/www/html/$WEB_DIR
    <Directory /var/www/html/$WEB_DIR>
        Require all granted
        AllowOverride None
    </Directory>
    ErrorLog \${APACHE_LOG_DIR}/paiporta_error.log
    CustomLog \${APACHE_LOG_DIR}/paiporta_access.log combined
</VirtualHost>
<VirtualHost *:443>
    ServerName $HTTPS_NAME
    DocumentRoot /var/www/html/$WEB_DIR
    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/paiporta-examen.crt
    SSLCertificateKeyFile /etc/ssl/private/paiporta-examen.key
    <Directory /var/www/html/$WEB_DIR>
        Require all granted
        AllowOverride None
    </Directory>
    ErrorLog \${APACHE_LOG_DIR}/paiporta_ssl_error.log
    CustomLog \${APACHE_LOG_DIR}/paiporta_ssl_access.log combined
</VirtualHost>
EOF
# No confiar en .htaccess. Bloquear archivos de configuración y directorios internos.
cat > /etc/apache2/conf-available/paiporta-seguridad.conf <<EOF
<Directory /var/www/html/$WEB_DIR>
    <FilesMatch "^(config\.php|config\.php\.example)$">
        Require all denied
    </FilesMatch>
</Directory>
<Directory /var/www/html/$WEB_DIR/logs>
    Require all denied
</Directory>
<Directory /var/www/html/$WEB_DIR/uploads>
    php_admin_flag engine off
</Directory>
EOF
# Proteger scripts subidos como imágenes aunque lleguen con extensiones extrañas.
a2enmod ssl
a2enconf paiporta-seguridad
# Desactivar directorio predeterminado para servir el CRUD desde la IP frontal.
a2dissite 000-default.conf || true
a2ensite paiporta-examen.conf
apache2ctl configtest
systemctl reload apache2
curl -ksSI --resolve "$HTTPS_NAME:443:127.0.0.1" "https://$HTTPS_NAME/" >/dev/null
rm -f /root/paiporta-app.tar.gz
