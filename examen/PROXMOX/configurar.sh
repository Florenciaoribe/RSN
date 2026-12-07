#!/usr/bin/env bash
# Configurador del proyecto PaiportArbolado para Proxmox, sin Python.
# Solo escribe archivos locales; no modifica Proxmox ni el MikroTik.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
umask 077

pedir() {
  local titulo=$1 defecto=${2-} respuesta
  read -r -p "$titulo${defecto:+ [$defecto]}: " respuesta
  printf '%s' "${respuesta:-$defecto}"
}
pedir_numero() {
  local valor
  valor=$(pedir "$1" "$2")
  [[ $valor =~ ^[0-9]+$ ]] && (( 10#$valor >= $3 && 10#$valor <= $4 )) || {
    echo "ERROR: $1 debe estar entre $3 y $4" >&2; exit 1;
  }
  printf '%d' "$((10#$valor))"
}
validar_ip() {
  local ip=$1 octeto a b c d
  [[ $ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
  IFS=. read -r a b c d <<< "$ip"
  for octeto in "$a" "$b" "$c" "$d"; do
    (( 10#$octeto <= 255 )) || return 1
  done
}
numero_ip() {
  local ip=$1 a b c d
  IFS=. read -r a b c d <<< "$ip"
  printf '%u' "$(( (10#$a << 24) | (10#$b << 16) | (10#$c << 8) | 10#$d ))"
}
validar_cidr() {
  local valor=$1 ip pref
  [[ $valor == */* ]] || return 1
  ip=${valor%/*}; pref=${valor##*/}
  validar_ip "$ip" && [[ $pref =~ ^[0-9]{1,2}$ ]] && (( 10#$pref >= 1 && 10#$pref <= 30 ))
}
# Compara dos IPv4/CIDR; la comprobacion exige que bridge y LXC tengan misma red y prefijo.
misma_red() {
  local a=$1 b=$2 pref=${1##*/} mascara
  [[ ${b##*/} == "$pref" ]] || return 1
  mascara=$(( (0xFFFFFFFF << (32-10#$pref)) & 0xFFFFFFFF ))
  (( ( $(numero_ip "${a%/*}") & mascara ) == ( $(numero_ip "${b%/*}") & mascara ) ))
}
valida_gateway() {
  local bridge=$1 gateway=$2 pref=${1##*/} mascara network host total
  validar_ip "$gateway" || return 1
  mascara=$(( (0xFFFFFFFF << (32-10#$pref)) & 0xFFFFFFFF ))
  network=$(( $(numero_ip "${bridge%/*}") & mascara ))
  host=$(numero_ip "$gateway")
  total=$(( (~mascara) & 0xFFFFFFFF ))
  (( (host & mascara) == network && host != network && host != (network | total) ))
}
json_escape() {
  local texto=$1
  texto=${texto//\\/\\\\}
  texto=${texto//\"/\\\"}
  texto=${texto//$'\n'/\\n}
  texto=${texto//$'\r'/\\r}
  texto=${texto//$'\t'/\\t}
  printf '%s' "$texto"
}
json_cadena() { printf '  "%s": "%s",\n' "$1" "$(json_escape "$2")"; }
json_numero() { printf '  "%s": %s,\n' "$1" "$2"; }

printf '===== CONFIGURACION EXAMEN PROXMOX =====\n'
printf 'Solo se guarda la configuracion; no se cambia ninguna red ni se crea ningun LXC.\n\n'

# Los bridges son los existentes; sus IP se anotan para preparar el cambio por separado.
echo '===== REDES ====='
IP_BRIDGE_DMZ=$(pedir 'IP de vmbr1 (DMZ), con prefijo' '192.168.30.5/24')
GATEWAY_DMZ=$(pedir 'Gateway DMZ (MikroTik)' '192.168.30.1')
IP_BRIDGE_LAN=$(pedir 'IP de vmbr0 (LAN), con prefijo' '192.168.40.5/24')
GATEWAY_LAN=$(pedir 'Gateway LAN (MikroTik)' '192.168.40.1')
IP_FRONTEND=$(pedir 'IP frontend (con prefijo)' '192.168.30.8/24')
IP_BACKEND=$(pedir 'IP backend (con prefijo)' '192.168.40.8/24')
for v in "$IP_BRIDGE_DMZ" "$IP_BRIDGE_LAN" "$IP_FRONTEND" "$IP_BACKEND"; do
  validar_cidr "$v" || { echo "ERROR: IP/prefijo invalido: $v" >&2; exit 1; }
done
misma_red "$IP_BRIDGE_DMZ" "$IP_FRONTEND" && misma_red "$IP_BRIDGE_LAN" "$IP_BACKEND" || {
  echo 'ERROR: las IP de frontend/backend deben corresponder a sus bridges.' >&2; exit 1;
}
valida_gateway "$IP_BRIDGE_DMZ" "$GATEWAY_DMZ" && valida_gateway "$IP_BRIDGE_LAN" "$GATEWAY_LAN" || {
  echo 'ERROR: gateway fuera de su subred.' >&2; exit 1;
}
[[ ${IP_BRIDGE_DMZ%/*} != "${IP_FRONTEND%/*}" && $GATEWAY_DMZ != "${IP_BRIDGE_DMZ%/*}" && $GATEWAY_DMZ != "${IP_FRONTEND%/*}" &&
   ${IP_BRIDGE_LAN%/*} != "${IP_BACKEND%/*}" && $GATEWAY_LAN != "${IP_BRIDGE_LAN%/*}" && $GATEWAY_LAN != "${IP_BACKEND%/*}" ]] || {
  echo 'ERROR: IP repetida entre bridge, contenedor y gateway.' >&2; exit 1;
}
# No permitir redes DMZ/LAN superpuestas aunque sus prefijos sean distintos.
if valida_gateway "$IP_BRIDGE_DMZ" "${IP_BRIDGE_LAN%/*}" || valida_gateway "$IP_BRIDGE_LAN" "${IP_BRIDGE_DMZ%/*}"; then
  echo 'ERROR: DMZ y LAN se solapan.' >&2; exit 1
fi

echo; echo '===== CONTENEDORES ====='
FRONTEND=$(pedir 'Hostname frontend' 'front-examen')
BACKEND=$(pedir 'Hostname backend' 'back-examen')
for h in "$FRONTEND" "$BACKEND"; do
  [[ ${#h} -le 63 && $h =~ ^[[:alnum:]]([[:alnum:]-]*[[:alnum:]])?$ ]] || {
    echo "ERROR: hostname invalido: $h" >&2; exit 1;
  }
done
[[ $FRONTEND != "$BACKEND" ]] || { echo 'ERROR: hostnames repetidos' >&2; exit 1; }
FRONT_CTID=$(pedir_numero 'CTID frontend' 115 100 999999)
BACK_CTID=$(pedir_numero 'CTID backend' 116 100 999999)
[[ $FRONT_CTID != "$BACK_CTID" ]] || { echo 'ERROR: CTID repetido'; exit 1; }
FRONT_CPU=$(pedir_numero 'CPU frontend (nucleos)' 1 1 64)
FRONT_RAM=$(pedir_numero 'RAM frontend (MiB)' 1024 256 65536)
FRONT_SWAP=$(pedir_numero 'Swap frontend (MiB)' 0 0 65536)
FRONT_DISK=$(pedir_numero 'Disco frontend (GiB)' 10 2 1000)
BACK_CPU=$(pedir_numero 'CPU backend (nucleos)' 1 1 64)
BACK_RAM=$(pedir_numero 'RAM backend (MiB)' 1024 256 65536)
BACK_SWAP=$(pedir_numero 'Swap backend (MiB)' 0 0 65536)
BACK_DISK=$(pedir_numero 'Disco backend (GiB)' 10 2 1000)
STORAGE=$(pedir 'Storage para los LXC' 'LVM-Classic')
TEMPLATE=$(pedir 'Template LXC' 'local:vztmpl/ubuntu-26.04-standard_26.04-1_amd64.tar.zst')
[[ $STORAGE =~ ^[A-Za-z0-9_-]+$ && $TEMPLATE =~ ^[A-Za-z0-9_-]+:vztmpl/[A-Za-z0-9_.-]+$ ]] || {
  echo 'ERROR: storage o template no validos' >&2; exit 1;
}
read -r -s -p 'Contrasena root de los dos LXC: ' ROOT_PASSWORD; echo
read -r -s -p 'Repite la contrasena: ' ROOT_PASSWORD2; echo
[[ ${#ROOT_PASSWORD} -ge 8 && $ROOT_PASSWORD == "$ROOT_PASSWORD2" ]] || {
  echo 'ERROR: contrasena corta o no coincide' >&2; exit 1;
}
unset ROOT_PASSWORD2

echo; echo '===== HTTPS ====='

SSL_NAME=$(pedir 'Nombre para Apache y HTTPS' 'prueba')

[[ $SSL_NAME =~ ^[a-zA-Z0-9-]+$ ]] || {
  echo "ERROR: nombre no valido"
  exit 1
}

WEB_DIR="$SSL_NAME"

# La API debe ser accesible desde el ordenador donde se ejecutara OpenTofu.
echo; echo '===== API PROXMOX ====='
API_URL=$(pedir 'URL API Proxmox' 'https://192.168.40.5:8006/api2/json')
TOKEN_ID=$(pedir 'Token API ID' 'flor@pve!opentofu')
[[ $API_URL =~ ^https://[^[:space:]]+:8006/api2/json$ && $TOKEN_ID == *@*'!'* ]] || {
  echo 'ERROR: URL API o Token ID incorrectos' >&2; exit 1;
}
read -r -s -p 'Secreto del token API: ' TOKEN_SECRET; echo
[[ -n $TOKEN_SECRET ]] || { echo 'ERROR: falta el secreto del token' >&2; exit 1; }
SSH_PUB="$HOME/.ssh/id_ed25519.pub"
SSH_PRIV="$HOME/.ssh/id_ed25519"
[[ -f "$SSH_PUB" && -f "$SSH_PRIV" ]] || { echo 'ERROR: faltan las claves SSH'; exit 1; }

# Escribir el JSON de variables OpenTofu (sin secretos).
{
  echo '{'
  echo '  "pve_tls_insecure": true,'
  json_cadena pve_node proxmox
  json_cadena container_template "$TEMPLATE"
  json_cadena storage "$STORAGE"
  json_cadena ssh_public_key_path "$SSH_PUB"
  json_numero frontend_ctid "$FRONT_CTID"
  json_numero backend_ctid "$BACK_CTID"
  json_cadena frontend_hostname "$FRONTEND"
  json_cadena backend_hostname "$BACKEND"
  json_cadena frontend_bridge vmbr1
  json_cadena backend_bridge vmbr0
  json_cadena frontend_cidr "$IP_FRONTEND"
  json_cadena backend_cidr "$IP_BACKEND"
  json_cadena frontend_gateway "$GATEWAY_DMZ"
  json_cadena backend_gateway "$GATEWAY_LAN"
  json_cadena web_dir "$WEB_DIR"
  json_cadena ssl_name "$SSL_NAME"
  json_numero frontend_cores "$FRONT_CPU"
  json_numero frontend_memory "$FRONT_RAM"
  json_numero frontend_swap "$FRONT_SWAP"
  json_numero frontend_disk "$FRONT_DISK"
  json_numero backend_cores "$BACK_CPU"
  json_numero backend_memory "$BACK_RAM"
  json_numero backend_swap "$BACK_SWAP"
  printf '  "backend_disk": %s\n' "$BACK_DISK"
  echo '}'
} > examen.auto.tfvars.json.tmp
mv -f examen.auto.tfvars.json.tmp examen.auto.tfvars.json

# El despliegue actual espera estas variables. No revelar ni guardar secretos en JSON.
{
  printf 'export PM_API_URL=%q\n' "$API_URL"
  printf 'export PM_API_TOKEN_ID=%q\n' "$TOKEN_ID"
  printf 'export PM_API_TOKEN_SECRET=%q\n' "$TOKEN_SECRET"
  printf 'export SSH_PRIVATE_KEY=%q\n' "$SSH_PRIV"
  printf 'export TF_VAR_lxc_root_password=%q\n' "$ROOT_PASSWORD"
} > .local.env.tmp
mv -f .local.env.tmp .local.env
unset ROOT_PASSWORD TOKEN_SECRET

{
  printf 'IP_BRIDGE_DMZ=%q\n' "$IP_BRIDGE_DMZ"
  printf 'GATEWAY_DMZ=%q\n' "$GATEWAY_DMZ"
  printf 'IP_BRIDGE_LAN=%q\n' "$IP_BRIDGE_LAN"
  printf 'GATEWAY_LAN=%q\n' "$GATEWAY_LAN"
} > configuracion.env

# La contraseña de MariaDB permanece estable si ejecutas el configurador otra vez.
if [[ ! -f .db-secret.env ]]; then
  command -v openssl >/dev/null || { echo 'Falta openssl para generar el secreto de MariaDB'; exit 1; }
  printf 'export PAI_DB_PASSWORD=%q\n' "$(openssl rand -hex 18)" > .db-secret.env
fi
chmod 600 examen.auto.tfvars.json .local.env .db-secret.env configuracion.env

echo
printf 'Configuracion guardada: examen.auto.tfvars.json, configuracion.env y secretos locales.\n'
echo 'NO se han cambiado IPs de Proxmox, redes del MikroTik ni creado LXC.'
echo 'Antes de ./desplegar.sh, revisa el plan y comprueba que CTID e IP esten libres.'
