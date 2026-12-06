#!/usr/bin/env bash
set -euo pipefail

WEB_PATH="${1:?ERROR: falta el nombre de la web}"

if [[ ! "$WEB_PATH" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ ]] ||
   [[ ${#WEB_PATH} -gt 63 ]]; then
    echo "ERROR: nombre web no valido"
    exit 1
fi

WEB_DIR="/var/www/html/$WEB_PATH"

export DEBIAN_FRONTEND=noninteractive
if ! php -m 2>/dev/null | grep -qx mysqli; then
  apt-get update -y
  apt-get install -y apache2 php libapache2-mod-php php-mysql
fi
mkdir -p $WEB_DIR
# No publicamos el config.php ORIGINAL con IP/clave antiguas.
rm -f /tmp/paiporta-app/config.php
cp -a /tmp/paiporta-app/. $WEB_DIR/
# Sobrescribir solo las paginas que incorporan auth y upload; mantener CSS/JS originales.
cp -a /tmp/paiporta-overrides/. $WEB_DIR/
install -o root -g www-data -m 0640 /tmp/paiporta-bootstrap/config.php $WEB_DIR/config.php
mkdir -p $WEB_DIR/uploads
chown www-data:www-data $WEB_DIR/uploads
chmod 0750 $WEB_DIR/uploads
mkdir -p $WEB_DIR/logs
chown www-data:www-data $WEB_DIR/logs
chmod 0750 $WEB_DIR/logs
# Restringir acceso web a logs y posibles ficheros ocultos.
cat >/etc/apache2/conf-available/paiporta-security.conf <<APACHE
<Directory $WEB_DIR/uploads>
    Options -Indexes -ExecCGI
    <FilesMatch "\.(php|phtml|phar|cgi|pl|py|sh|htaccess)$">
        Require all denied
    </FilesMatch>
    php_admin_flag engine off
</Directory>
<Directory $WEB_DIR>
    <Files "config.php">
        Require all denied
    </Files>
    <Files "auth.php">
        Require all denied
    </Files>
</Directory>
<Directory $WEB_DIR/logs>
    Require all denied
</Directory>
<FilesMatch "^\\.">
    Require all denied
</FilesMatch>
APACHE
a2enconf paiporta-security >/dev/null
# Configurar VirtualHost con el nombre elegido
cat >"/etc/apache2/sites-available/${WEB_PATH}.conf" <<APACHE_SITE
<VirtualHost *:80>
    ServerName ${WEB_PATH}
    DocumentRoot ${WEB_DIR}
</VirtualHost>
APACHE_SITE

a2ensite "${WEB_PATH}.conf" >/dev/null
systemctl enable --now apache2
apache2ctl configtest
systemctl reload apache2
php -m | grep -qx mysqli
# Crear/actualizar cuenta de laboratorio y comprobar el hash en la tabla users.
bash /tmp/paiporta-bootstrap/seed-admin.sh
printf 'OK: despliegue web y validacion de usuario completados.\\n'
