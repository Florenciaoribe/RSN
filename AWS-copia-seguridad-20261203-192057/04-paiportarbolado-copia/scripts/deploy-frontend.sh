#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
if ! php -m 2>/dev/null | grep -qx mysqli; then
  apt-get update -y
  apt-get install -y apache2 php libapache2-mod-php php-mysql
fi
mkdir -p /var/www/html/paiportarbolado
# No publicamos el config.php ORIGINAL con IP/clave antiguas.
rm -f /tmp/paiporta-app/config.php
cp -a /tmp/paiporta-app/. /var/www/html/paiportarbolado/
# Sobrescribir solo las paginas que incorporan auth y upload; mantener CSS/JS originales.
cp -a /tmp/paiporta-overrides/. /var/www/html/paiportarbolado/
install -o root -g www-data -m 0640 /tmp/paiporta-bootstrap/config.php /var/www/html/paiportarbolado/config.php
mkdir -p /var/www/html/paiportarbolado/uploads
chown www-data:www-data /var/www/html/paiportarbolado/uploads
chmod 0750 /var/www/html/paiportarbolado/uploads
mkdir -p /var/www/html/paiportarbolado/logs
chown www-data:www-data /var/www/html/paiportarbolado/logs
chmod 0750 /var/www/html/paiportarbolado/logs
# Restringir acceso web a logs y posibles ficheros ocultos.
cat >/etc/apache2/conf-available/paiporta-security.conf <<'APACHE'
<Directory /var/www/html/paiportarbolado/uploads>
    Options -Indexes -ExecCGI
    <FilesMatch "\.(php|phtml|phar|cgi|pl|py|sh|htaccess)$">
        Require all denied
    </FilesMatch>
    php_admin_flag engine off
</Directory>
<Directory /var/www/html/paiportarbolado>
    <Files "config.php">
        Require all denied
    </Files>
    <Files "auth.php">
        Require all denied
    </Files>
</Directory>
<Directory /var/www/html/paiportarbolado/logs>
    Require all denied
</Directory>
<FilesMatch "^\\.">
    Require all denied
</FilesMatch>
APACHE
a2enconf paiporta-security >/dev/null
systemctl enable --now apache2
apache2ctl configtest
systemctl reload apache2
php -m | grep -qx mysqli
# Crear/actualizar cuenta de laboratorio y comprobar el hash en la tabla users.
bash /tmp/paiporta-bootstrap/seed-admin.sh
printf 'OK: despliegue web y validacion de usuario completados.\\n'
