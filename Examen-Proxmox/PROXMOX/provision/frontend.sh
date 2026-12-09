#!/usr/bin/env bash
set -euo pipefail
apt_seguro() {
    local intento
    for intento in 1 2 3 4 5; do
        if apt-get -o DPkg::Lock::Timeout=120 "$@"; then
            return 0
        fi
        echo "Reintentando APT ($intento/5)..."
        sleep 10
    done
    return 1
}
WEB_DIR="${1:?Directorio web}"
SSL_NAME="${2:?Nombre para HTTPS}"
FRONT_IP="${3:?IP del frontend}"

[[ "$SSL_NAME" =~ ^[a-zA-Z0-9-]+$ ]] || {
    echo "Nombre HTTPS no valido"
    exit 1
}
[[ "$WEB_DIR" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
export DEBIAN_FRONTEND=noninteractive
apt_seguro -o APT::Update::Error-Mode=any update
apt_seguro install -y apache2 php libapache2-mod-php php-mysql php-cli openssl

systemctl enable --now apache2
mkdir -p "/var/www/html/$WEB_DIR"
tar -xzf /root/paiporta-app.tar.gz -C "/var/www/html/$WEB_DIR"
install -d -o www-data -g www-data -m 0770 "/var/www/html/$WEB_DIR/uploads" "/var/www/html/$WEB_DIR/logs"
chown -R root:www-data "/var/www/html/$WEB_DIR"
chmod -R u=rwX,g=rX,o=rX "/var/www/html/$WEB_DIR"
chmod 0770 "/var/www/html/$WEB_DIR/uploads" "/var/www/html/$WEB_DIR/logs"
# El config.php ya se habrá subido y va con permisos restrictivos.

# Generar automáticamente el certificado HTTPS
echo "Generando certificado HTTPS para $SSL_NAME ..."

umask 077

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/paiporta-examen.key \
    -out /etc/ssl/certs/paiporta-examen.crt \
    -subj "/CN=$SSL_NAME" \
    -addext "subjectAltName=DNS:$SSL_NAME,IP:$FRONT_IP"

chmod 600 /etc/ssl/private/paiporta-examen.key
chmod 644 /etc/ssl/certs/paiporta-examen.crt

cat > /etc/apache2/sites-available/paiporta-examen.conf <<EOF

<VirtualHost *:80>
    ServerName $SSL_NAME
    DocumentRoot /var/www/html/$WEB_DIR

    <Directory /var/www/html/$WEB_DIR>
        Require all granted
        AllowOverride None
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/paiporta_error.log
    CustomLog \${APACHE_LOG_DIR}/paiporta_access.log combined
</VirtualHost>

<VirtualHost *:443>
    ServerName $SSL_NAME
    DocumentRoot /var/www/html/$WEB_DIR

    <Directory /var/www/html/$WEB_DIR>
        Require all granted
        AllowOverride None
    </Directory>

    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/paiporta-examen.crt
    SSLCertificateKeyFile /etc/ssl/private/paiporta-examen.key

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
a2enconf paiporta-seguridad
# Desactivar directorio predeterminado para servir el CRUD desde la IP frontal.
a2dissite 000-default.conf || true
a2ensite paiporta-examen.conf
a2enmod ssl
apache2ctl configtest
systemctl reload apache2
rm -f /root/paiporta-app.tar.gz
