
#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
umask 077

pedir() {
    local pregunta="$1"
    local defecto="$2"
    local respuesta

    read -rp "$pregunta [$defecto]: " respuesta
    printf '%s' "${respuesta:-$defecto}"
}

validar_ip() {
    local octeto
    local -a octetos

    [[ "$1" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1

    IFS=. read -ra octetos <<< "$1"
    for octeto in "${octetos[@]}"; do
        (( 10#$octeto <= 255 )) || return 1
    done
}

validar_cidr() {
    [[ "$1" =~ ^([0-9.]+)/([0-9]{1,2})$ ]] || return 1
    local ip="${BASH_REMATCH[1]}"
    local prefijo="${BASH_REMATCH[2]}"

    validar_ip "$ip" &&
        (( 10#$prefijo >= 1 && 10#$prefijo <= 30 ))
}

validar_pool() {
    [[ "$1" =~ ^([0-9.]+)-([0-9.]+)$ ]] || return 1

    local inicio="${BASH_REMATCH[1]}"
    local fin="${BASH_REMATCH[2]}"

    validar_ip "$inicio" && validar_ip "$fin"
}
echo "===== CONFIGURACION EXAMEN MIKROTIK ====="

MIKROTIK_HOST=$(pedir "IP actual de acceso SSH al MikroTik" "192.168.30.1")

echo ""
echo "===== RED DMZ - ether1 ====="

DMZ_IP=$(pedir "IP del MikroTik en ether1, con prefijo" "192.168.10.1/24")
DMZ_POOL=$(pedir "Rango DHCP DMZ" "192.168.10.100-192.168.10.199")
FRONTEND_IP=$(pedir "IP del frontend de Proxmox" "192.168.10.15")

echo ""
echo "===== RED LAN - ether2 ====="

LAN_IP=$(pedir "IP del MikroTik en ether2, con prefijo" "192.168.20.1/24")
LAN_POOL=$(pedir "Rango DHCP LAN" "192.168.20.100-192.168.20.199")
BACKEND_IP=$(pedir "IP del backend de Proxmox" "192.168.20.15")

echo ""
echo "===== WIFI ====="

echo "1) Casa"
echo "2) Colegio - WiFiEDU"

read -rp "Selecciona una opcion [1]: " OPCION
OPCION="${OPCION:-1}"

case "$OPCION" in
    1) WIFI_MODO="casa" ;;
    2) WIFI_MODO="colegio" ;;
    *) echo "Opcion no valida"; exit 1 ;;
esac

read -rp "Nombre de la red WiFi (SSID): " WIFI_SSID
[[ -n "$WIFI_SSID" ]] || {
    echo "ERROR: Debes indicar el SSID"
    exit 1
}

echo ""
echo "===== VALIDANDO DATOS ====="

validar_ip "$MIKROTIK_HOST" || { echo "IP SSH incorrecta"; exit 1; }
validar_cidr "$DMZ_IP" || { echo "IP DMZ incorrecta"; exit 1; }
validar_cidr "$LAN_IP" || { echo "IP LAN incorrecta"; exit 1; }
validar_pool "$DMZ_POOL" || { echo "Rango DHCP DMZ incorrecto"; exit 1; }
validar_pool "$LAN_POOL" || { echo "Rango DHCP LAN incorrecto"; exit 1; }
validar_ip "$FRONTEND_IP" || { echo "IP frontend incorrecta"; exit 1; }
validar_ip "$BACKEND_IP" || { echo "IP backend incorrecta"; exit 1; }

# Guardar los datos para el script de despliegue
{
    for variable in \
        MIKROTIK_HOST \
        DMZ_IP DMZ_POOL FRONTEND_IP \
        LAN_IP LAN_POOL BACKEND_IP \
        WIFI_MODO WIFI_SSID
    do
        printf '%s=%q\n' "$variable" "${!variable}"
    done
} > configuracion-mikrotik.env

echo ""
echo "Configuracion guardada correctamente."
echo "Archivo: configuracion-mikrotik.env"
echo "No se ha modificado el MikroTik."
