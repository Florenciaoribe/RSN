#!/usr/bin/env bash
set -euo pipefail
BACKEND_IP="${1:?IP backend}" FRONTEND_IP="${2:?IP frontend}"
DB_PASSWORD=$(cat /root/.paiporta-db-password)
[[ "$DB_PASSWORD" =~ ^[a-f0-9]{36}$ ]] || { echo "Clave de BD no valida" >&2; exit 1; }


export DEBIAN_FRONTEND=noninteractive

# Reintentar si otro proceso está utilizando APT
apt_seguro() {
    local intento log
    log=$(mktemp)

    for intento in {1..18}; do
        if apt-get -o DPkg::Lock::Timeout=180 "$@" 2>&1 | tee "$log"; then
            rm -f "$log"
            return 0
        fi

        if grep -Eqi 'Could not get lock|Unable to lock|is held by process' "$log" && (( intento < 18 )); then
            echo "APT ocupado. Reintentando..."
            sleep 10
        else
            rm -f "$log"
            return 1
        fi
    done
}

apt_seguro -o APT::Update::Error-Mode=any update
apt_seguro install -y mariadb-server


systemctl enable --now mariadb
printf '[mysqld]\nbind-address=%s\n' "$BACKEND_IP" > /etc/mysql/mariadb.conf.d/60-paiporta-bind.cnf
systemctl restart mariadb
mariadb <<SQL
CREATE DATABASE IF NOT EXISTS PaiportArbolado CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'paiporta_app'@'${FRONTEND_IP}' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER 'paiporta_app'@'${FRONTEND_IP}' IDENTIFIED BY '${DB_PASSWORD}';
GRANT SELECT, INSERT, UPDATE, DELETE ON PaiportArbolado.* TO 'paiporta_app'@'${FRONTEND_IP}';
SQL
mariadb PaiportArbolado < /root/paiporta-schema.sql
rm -f /root/.paiporta-db-password /root/paiporta-schema.sql
mariadb -N -e 'SELECT COUNT(*) FROM information_schema.tables WHERE table_schema="PaiportArbolado";'
