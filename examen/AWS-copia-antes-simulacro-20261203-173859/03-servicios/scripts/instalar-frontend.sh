#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y apache2 php libapache2-mod-php php-mysql php-cli php-xml php-mbstring php-curl php-zip
systemctl enable --now apache2
apache2ctl configtest
php --version | head -n 1
printf 'Frontend preparado: Apache + PHP\n'
# No modifica /var/www/html/index.html. Conservamos la pagina de prueba.
