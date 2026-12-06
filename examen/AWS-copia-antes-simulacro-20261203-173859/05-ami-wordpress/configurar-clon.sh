#!/usr/bin/env bash
set -euo pipefail
exec > >(tee -a /var/log/compra-paiporta-clon.log) 2>&1

echo 'Configurando el clon de Compra Paiporta'

# Se usa IMDSv2, exigido por metadata_options en la instancia clon.
METADATA='http://169.254.169.254/latest'
TOKEN="$(curl -fsS --noproxy '*' -X PUT \
  -H 'X-aws-ec2-metadata-token-ttl-seconds: 21600' \
  "$METADATA/api/token")"
IP="$(curl -fsS --noproxy '*' \
  -H "X-aws-ec2-metadata-token: $TOKEN" \
  "$METADATA/meta-data/public-ipv4")"
NEW_URL="http://$IP"

echo "IP publica del clon: $IP"
systemctl enable --now mysql apache2

for intento in $(seq 1 36); do
  if mysqladmin ping --silent >/dev/null 2>&1; then break; fi
  sleep 5
done
mysqladmin ping --silent >/dev/null

WP='/usr/local/bin/wp'
DOCROOT='/var/www/html'
test -x "$WP"
test -f "$DOCROOT/wp-config.php"
runuser -u www-data -- "$WP" --path="$DOCROOT" core is-installed

OLD_URL="$(runuser -u www-data -- "$WP" --path="$DOCROOT" option get home)"
echo "Actualizando direccion clon (anterior $OLD_URL)"

# Sustitucion segura en tablas y contenido serializado, sin modificar GUID.
if [ "$OLD_URL" != "$NEW_URL" ]; then
  runuser -u www-data -- "$WP" --path="$DOCROOT" search-replace \
    "$OLD_URL" "$NEW_URL" --all-tables-with-prefix --skip-columns=guid
fi

runuser -u www-data -- "$WP" --path="$DOCROOT" option update home "$NEW_URL"
runuser -u www-data -- "$WP" --path="$DOCROOT" option update siteurl "$NEW_URL"
runuser -u www-data -- "$WP" --path="$DOCROOT" rewrite flush --hard

apache2ctl configtest
systemctl restart apache2

# Una comprobacion HTTP local, sin depender de puertos abiertos desde el cliente.
curl -fsS --max-time 15 -o /dev/null -H "Host: $IP" "http://127.0.0.1/"
echo "OK: Compra Paiporta clonada y configurada en $NEW_URL"
