#!/bin/bash
set -euo pipefail

cd ~/RSN/examen/AWS

export AWS_DEFAULT_REGION=us-east-1
export AWS_PROFILE=laboratorio
KEY="$PWD/examen.pem"
FRONT=44.213.133.161
BACK=172.16.48.100
P=/flooritejAWS

ARCHIVO=${1:-$(find "$HOME/Baixades" "$HOME/RSN" \
-name pajaros.tar.gz -type f -print -quit 2>/dev/null || true)}

test -f "$ARCHIVO" || {
    echo "ERROR: No encuentro pajaros.tar.gz"
    exit 1
}

F=(ssh -i "$KEY" ubuntu@$FRONT)
B=(ssh -i "$KEY" \
-o "ProxyCommand=ssh -i '$KEY' -W %h:%p ubuntu@$FRONT" \
ubuntu@$BACK)

echo "===== CONFIGURACION EFS ====="

EFS=$(tofu -chdir=06-efs output -raw efs_id)
VPC=$(tofu -chdir=01-redes output -raw vpc_id)

aws efs describe-file-systems \
--file-system-id "$EFS" \
--output table

aws efs describe-lifecycle-configuration \
--file-system-id "$EFS"

IP=$(aws efs describe-mount-targets \
--file-system-id "$EFS" \
--query "MountTargets[?VpcId=='$VPC' && LifeCycleState=='available']|[0].IpAddress" \
--output text)

test "$IP" != None
test -n "$IP"

echo "IP EFS: $IP"

echo "===== CONFIGURACION DE USUARIOS Y MONTAJE ====="

for HOST in F B; do

declare -n H=$HOST

"${H[@]}" sudo bash -s -- "$IP" "$P" <<'EOF'
set -e

IP=$1
P=$2

hostname

if ! command -v mount.nfs4 >/dev/null; then
    apt-get update
    apt-get install -y nfs-common
fi

if ! getent group web >/dev/null; then
    groupadd -g 3000 web
fi

test "$(getent group web | cut -d: -f3)" = 3000

id back >/dev/null 2>&1 || useradd -m -u 3101 -s /bin/bash back
id front >/dev/null 2>&1 || useradd -m -u 3102 -s /bin/bash front

test "$(id -u back)" = 3101
test "$(id -u front)" = 3102

usermod -aG web back
usermod -aG web front

mkdir -p "$P"

if mountpoint -q "$P"; then
    test "$(findmnt -n -o SOURCE --target "$P")" = "$IP:/"
    mount -o remount,rw "$P"
else
    test -z "$(ls -A "$P")"
    mount -t nfs4 -o vers=4.1,rw "$IP:/" "$P"
fi

id back
id front
getent group web

df -hT | grep nfs
EOF

unset -n H
done

echo "===== COPIANDO IMAGENES AL BACKEND ====="

TMP=$("${B[@]}" 'mktemp /tmp/pajaros.XXXXXX')

cat "$ARCHIVO" | "${B[@]}" "cat > '$TMP'"

"${B[@]}" sudo bash -s -- "$P" "$TMP" <<'EOF'
set -e

P=$1
ARCHIVO=$2

hostname

mkdir -p "$P/birds"

TEMP=$(mktemp -d)
tar -xzf "$ARCHIVO" -C "$TEMP" --no-same-owner

find "$TEMP" -type f \
\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) \
-exec cp {} "$P/birds/" \;

chown -R back:web "$P/birds"
chmod 2775 "$P/birds"

find "$P/birds" -type f -exec chmod 664 {} \;

echo "===== IMAGENES ====="
ls -lh "$P/birds"

echo "===== BACK CREA SU FICHERO ====="

runuser -u back -- sh -c \
'echo "Fichero creado por back" > /flooritejAWS/birds/back.txt'

ls -l "$P/birds"

EOF

echo "===== FRONTEND CREA SU FICHERO ====="

"${F[@]}" sudo bash -s <<'EOF'
set -e

hostname

runuser -u front -- sh -c \
'echo "Fichero creado por front" > /flooritejAWS/birds/front.txt'

ls -l /flooritejAWS/birds

echo "===== FRONT LEE EL FICHERO DE BACK ====="

runuser -u front -- cat /flooritejAWS/birds/back.txt

EOF

echo "===== BACK LEE EL FICHERO DE FRONT ====="

"${B[@]}" sudo bash -s <<'EOF'
set -e

hostname

runuser -u back -- cat /flooritejAWS/birds/front.txt

ls -l /flooritejAWS/birds

EOF

echo "===== CONFIGURANDO MONTAJE PERMANENTE ====="

for HOST in B F; do

declare -n H=$HOST

MODE=rw

if [ "$HOST" = F ]; then
    MODE=ro
fi

"${H[@]}" sudo bash -s -- "$IP" "$P" "$MODE" <<'EOF'
set -e

IP=$1
P=$2
MODE=$3

hostname

cp -a /etc/fstab "/etc/fstab.backup.$(date +%s)"

awk -v p="$P" '$2 != p' /etc/fstab > /tmp/fstab-nuevo

echo "$IP:/ $P nfs4 $MODE,_netdev,vers=4.1 0 0" \
>> /tmp/fstab-nuevo

cat /tmp/fstab-nuevo > /etc/fstab

mount -o remount,"$MODE" "$P"

systemctl daemon-reload

echo "===== FSTAB ====="
cat /etc/fstab

echo "===== MONTAJE NFS ====="
df -hT | grep nfs
mount | grep flooritejAWS

echo "===== USUARIOS Y GRUPOS ====="
id back
id front
getent group web

echo "===== PERMISOS ====="
ls -ld "$P" "$P/birds"
ls -l "$P/birds"

EOF

unset -n H
done

echo "===== PRUEBA BACKEND: LECTURA Y ESCRITURA ====="

"${B[@]}" sudo bash -s <<'EOF'
set -e

hostname

runuser -u back -- sh -c \
'echo "Escritura backend OK" > /flooritejAWS/birds/escritura-back.txt'

runuser -u back -- cat /flooritejAWS/birds/escritura-back.txt

ls -l /flooritejAWS/birds

EOF

echo "===== PRUEBA FRONTEND: SOLO LECTURA ====="

"${F[@]}" sudo bash -s <<'EOF'
set -e

hostname

echo "===== PRUEBA DE LECTURA ====="

runuser -u front -- cat /flooritejAWS/birds/escritura-back.txt

echo "===== PRUEBA DE ESCRITURA ====="

if runuser -u front -- touch /flooritejAWS/birds/prueba-ro.txt; then
    echo "ERROR: frontend permite escritura"
    exit 1
fi

findmnt -n -o OPTIONS /flooritejAWS | grep -Eq '(^|,)ro(,|$)'

echo "OK: Frontend en modo solo lectura"

echo "===== CONFIGURACION APACHE ====="

usermod -aG web www-data

id www-data

cat > /etc/apache2/conf-available/birds-efs.conf <<'APACHE'
Alias /birds/ /flooritejAWS/birds/

<Directory /flooritejAWS/birds/>
    Options -Indexes
    AllowOverride None
    Require all granted
</Directory>
APACHE

a2enconf birds-efs

apache2ctl configtest
systemctl restart apache2

cat /etc/apache2/conf-available/birds-efs.conf

echo "===== VIRTUALHOST ====="

cat /etc/apache2/sites-available/flooritej.conf

echo "===== PRUEBA IMAGENES ====="

IMG=$(find /flooritejAWS/birds -maxdepth 1 -type f \
\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) \
-printf '%f\n' | head -n 1)

test -n "$IMG"

curl -k -f -I \
--resolve flooritej.test:443:127.0.0.1 \
"https://flooritej.test/birds/$IMG"

echo "===== URL PARA EL NAVEGADOR ====="

echo "https://flooritej.test/birds/$IMG"

echo "===== ALMACENAMIENTO CONFIGURADO ====="

EOF
