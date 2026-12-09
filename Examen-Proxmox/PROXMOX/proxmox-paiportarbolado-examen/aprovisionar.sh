#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ -f .local.env && -f .db-secret.env && -f examen.auto.tfvars.json ]] || { echo 'Primero ./configurar.sh' >&2; exit 1; }
set -a; source .local.env; source .db-secret.env; set +a
: "${SSH_PRIVATE_KEY:?}" "${PAI_DB_PASSWORD:?}"
[[ "$PAI_DB_PASSWORD" =~ ^[a-f0-9]{36}$ ]] || { echo 'Clave local BD no valida'; exit 1; }
for cmd in tofu ssh scp tar mktemp php python3; do command -v "$cmd" >/dev/null || { echo "Falta $cmd" >&2; exit 1; };done
BIP=$(tofu output -raw backend_ip)
FIP=$(tofu output -raw frontend_ip)
WEB=$(python3 -c 'import json; print(json.load(open("examen.auto.tfvars.json"))["web_dir"])')
SSL_NAME=$(python3 -c 'import json; print(json.load(open("examen.auto.tfvars.json"))["ssl_name"])')
SSH_OPTS=(-i "$SSH_PRIVATE_KEY" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5)
function remote() { local ip="$1"; shift; ssh "${SSH_OPTS[@]}" "root@$ip" "$@"; }
function upload() { local f="$1" ip="$2" target="$3"; scp "${SSH_OPTS[@]}" "$f" "root@$ip:$target"; }
for IP in "$BIP" "$FIP"; do
  echo "Comprobando SSH a $IP ..."
  found=0
  for n in $(seq 1 36); do
    if remote "$IP" 'true' >/dev/null 2>&1; then found=1;break;fi
    sleep 5
  done
  [[ "$found" == 1 ]] || { echo "No hay SSH a $IP. Revisa bridges, rutas, firewall y sshd del LXC." >&2; exit 1; }
done
echo 'Configurando MariaDB en backend ...'
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
printf '%s' "$PAI_DB_PASSWORD" > "$T/dbpass";chmod 600 "$T/dbpass"
upload "$T/dbpass" "$BIP" /root/.paiporta-db-password
upload sql/schema.sql "$BIP" /root/paiporta-schema.sql
upload provision/backend.sh "$BIP" /root/paiporta-backend.sh
remote "$BIP" 'chmod 700 /root/paiporta-backend.sh; bash /root/paiporta-backend.sh' "$BIP" "$FIP"
# El CRUD utiliza las mismas fuentes PHP de AWS. El archivo config.php se genera aqui.
cat > "$T/config.php" <<PHP
<?php
define('DB_HOST', '$BIP');
define('DB_USER', 'paiporta_app');
define('DB_PASS', '$PAI_DB_PASSWORD');
define('DB_NAME', 'PaiportArbolado');
\$conn = new mysqli(DB_HOST, DB_USER, DB_PASS, DB_NAME);
if (\$conn->connect_error) { http_response_code(500); exit('No se pudo conectar a la base de datos'); }
\$conn->set_charset('utf8mb4');
define('LOG_FILE', __DIR__ . '/logs/actions.log');
function registerAction(\$action, \$user) {
    file_put_contents(LOG_FILE, date('[Y-m-d H:i:s] ') . \$user . ': ' . \$action . "\n", FILE_APPEND | LOCK_EX);
}
PHP
chmod 600 "$T/config.php"
# Ensamblar paquete fuera del directorio app para evitar incluir secretos anteriores.
mkdir -p "$T/web"
cp -R app/. "$T/web/"
rm -f "$T/web/config.php.example"
cp "$T/config.php" "$T/web/config.php"
( cd "$T/web" && tar -czf "$T/app.tar.gz" . )
echo 'Configurando Apache/PHP en frontend ...'
upload "$T/app.tar.gz" "$FIP" /root/paiporta-app.tar.gz
upload provision/frontend.sh "$FIP" /root/paiporta-frontend.sh
remote "$FIP" 'chmod 700 /root/paiporta-frontend.sh; bash /root/paiporta-frontend.sh' "$WEB" "$SSL_NAME" "$FIP"
# Restringir config.php que contiene la clave de la BD.
remote "$FIP" "chown root:www-data /var/www/html/$WEB/config.php && chmod 640 /var/www/html/$WEB/config.php && php -l /var/www/html/$WEB/login.php && php -l /var/www/html/$WEB/grafica.php"
echo '=== Creando cuenta de login sin guardar la contraseña en el estado de OpenTofu ==='
read -r -p 'Nombre de usuario admin del CRUD: ' ADMIN
[[ "$ADMIN" =~ ^[a-zA-Z0-9_-]{1,50}$ ]] || { echo 'Usuario invalido' >&2; exit 1; }
read -r -s -p 'Nueva contraseña del CRUD: ' ADMIN_PASS; echo
[[ ${#ADMIN_PASS} -ge 10 ]] || { echo 'Minimo 10 caracteres' >&2; exit 1; }
HASH=$(printf '%s' "$ADMIN_PASS" | remote "$FIP" "php -r 'echo password_hash(stream_get_contents(STDIN), PASSWORD_DEFAULT);'")
unset ADMIN_PASS
[[ "$HASH" =~ ^\$2y\$[0-9]{2}\$[./A-Za-z0-9]{53}$ || "$HASH" =~ ^\$argon2 ]] || { echo 'Hash PHP no reconocido' >&2; exit 1; }
# Validado ADMIN alfanumerico y HASH generado por PHP.
printf "INSERT INTO users (username, password) VALUES ('%s','%s') ON DUPLICATE KEY UPDATE password=VALUES(password);\n" "$ADMIN" "$HASH" | remote "$BIP" 'mariadb PaiportArbolado'
echo "OK: front HTTPS https://$SSL_NAME/ (IP $FIP, web dir $WEB), backend MariaDB $BIP"
echo "CERTIFICADO AUTOFIRMADO: el navegador mostrara aviso hasta que confies en la CA/certificado. Asegura TCP 443 en la red."
