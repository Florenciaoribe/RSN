
#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
umask 077

MODO="${1:---plan}"

if [[ "$MODO" != --plan && "$MODO" != --aplicar ]]; then
    echo "Uso: ./desplegar-mikrotik.sh --plan | --aplicar"
    exit 1
fi

[[ -f configuracion-mikrotik.env ]] || {
    echo "ERROR: Ejecuta primero ./configurar-mikrotik.sh"
    exit 1
}

source configuracion-mikrotik.env

: "${MIKROTIK_HOST:?}" "${DMZ_IP:?}" "${LAN_IP:?}"
: "${DMZ_POOL:?}" "${LAN_POOL:?}"
: "${FRONTEND_IP:?}" "${BACKEND_IP:?}"
: "${WIFI_MODO:?}" "${WIFI_SSID:?}"

# ==========================================
# VALIDACIONES DE DIRECCIONES IP
# ==========================================

ip_num() {
    local addr="$1" a b c d n

    [[ "$addr" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1

    IFS=. read -r a b c d <<< "$addr"

    for n in "$a" "$b" "$c" "$d"; do
        [[ ${#n} -le 3 ]] || return 1
        (( 10#$n <= 255 )) || return 1
    done

    printf '%u' "$(( (10#$a << 24) | (10#$b << 16) | (10#$c << 8) | 10#$d ))"
}

cidr_parts() {
    local val="$1" ip prefix num mask base

    [[ "$val" =~ ^([0-9.]+)/([0-9]{1,2})$ ]] || return 1

    ip="${BASH_REMATCH[1]}"
    prefix="${BASH_REMATCH[2]}"

    (( 10#$prefix >= 1 && 10#$prefix <= 30 )) || return 1

    num=$(ip_num "$ip") || return 1

    mask=$(( (0xffffffff << (32 - 10#$prefix)) & 0xffffffff ))
    base=$((num & mask))

    printf '%u %u %u %u\n' \
        "$num" "$base" "$mask" "$((10#$prefix))"
}

read -r DMZ_N DMZ_BASE DMZ_MASK DMZ_PREFIX < <(
    cidr_parts "$DMZ_IP"
) || {
    echo "ERROR: CIDR DMZ invalido"
    exit 1
}

read -r LAN_N LAN_BASE LAN_MASK LAN_PREFIX < <(
    cidr_parts "$LAN_IP"
) || {
    echo "ERROR: CIDR LAN invalido"
    exit 1
}

# ==========================================
# PROTEGER REDES ANTIGUAS
# ==========================================

for row in "$DMZ_BASE $DMZ_MASK" "$LAN_BASE $LAN_MASK"; do

    read -r base mask <<< "$row"

    for antigua in 192.168.30.0 192.168.40.0; do

        old=$(ip_num "$antigua")

        if (( (old & mask) == base ||
              (base & 0xffffff00) == old )); then

            echo "ERROR: La red propuesta coincide con una red antigua: $antigua/24"
            exit 1
        fi

    done
done

# Comprobar que DMZ y LAN no se solapan

if (( (DMZ_BASE & LAN_MASK) == LAN_BASE ||
      (LAN_BASE & DMZ_MASK) == DMZ_BASE )); then

    echo "ERROR: DMZ y LAN se solapan"
    exit 1
fi

# ==========================================
# COMPROBAR IP DE LOS CONTENEDORES
# ==========================================

FNUM=$(ip_num "$FRONTEND_IP") || {
    echo "ERROR: IP frontend invalida"
    exit 1
}

BNUM=$(ip_num "$BACKEND_IP") || {
    echo "ERROR: IP backend invalida"
    exit 1
}

if ! (( (FNUM & DMZ_MASK) == DMZ_BASE &&
        (BNUM & LAN_MASK) == LAN_BASE )); then

    echo "ERROR: Frontend o backend fuera de su subred"
    exit 1
fi

# ==========================================
# VALIDAR RANGOS DHCP
# ==========================================

for pair in \
    "$DMZ_POOL $DMZ_BASE $DMZ_MASK $DMZ_N $FNUM" \
    "$LAN_POOL $LAN_BASE $LAN_MASK $LAN_N $BNUM"
do

    read -r pool base mask gateway server <<< "$pair"

    [[ "$pool" =~ ^([0-9.]+)-([0-9.]+)$ ]] || {
        echo "ERROR: Pool incorrecto: $pool"
        exit 1
    }

    pool_inicio="${BASH_REMATCH[1]}"
    pool_fin="${BASH_REMATCH[2]}"

    inicio=$(ip_num "$pool_inicio") || exit 1
    fin=$(ip_num "$pool_fin") || exit 1

    if ! (( (inicio & mask) == base &&
            (fin & mask) == base &&
            inicio <= fin &&
            inicio > base &&
            fin < (base | (0xffffffff ^ mask)) )); then

        echo "ERROR: Rango DHCP incorrecto: $pool"
        exit 1
    fi

    if (( (gateway >= inicio && gateway <= fin) ||
          (server >= inicio && server <= fin) )); then

        echo "ERROR: Pool incluye gateway o IP del servidor"
        exit 1
    fi

done

netaddr() {
    local n="$1" p="$2"

    printf '%d.%d.%d.%d/%s' \
        "$(((n >> 24) & 255))" \
        "$(((n >> 16) & 255))" \
        "$(((n >> 8) & 255))" \
        "$((n & 255))" "$p"
}

DMZ_RED=$(netaddr "$DMZ_BASE" "$DMZ_PREFIX")
LAN_RED=$(netaddr "$LAN_BASE" "$LAN_PREFIX")

DMZ_GW="${DMZ_IP%/*}"
LAN_GW="${LAN_IP%/*}"

RSC="examen-mikrotik-redes.rsc"

# ==========================================
# GENERAR CONFIGURACION ROUTEROS
# ==========================================

cat > "$RSC" <<EOF
# EXAMEN - CONFIGURACION REDES
# Conserva ether3, ether4 y wlan1

# Comprobar que las interfaces no tienen varias IP
:if ([:len [/ip address find where interface=ether1]] > 1) do={ :error "ether1 tiene varias IP" }
:if ([:len [/ip address find where interface=ether2]] > 1) do={ :error "ether2 tiene varias IP" }

# Comprobar que no pertenecen a un bridge activo
:if ([:len [/interface bridge port find where interface=ether1 and disabled=no]] > 0) do={ :error "ether1 pertenece a un bridge activo" }
:if ([:len [/interface bridge port find where interface=ether2 and disabled=no]] > 0) do={ :error "ether2 pertenece a un bridge activo" }

# IP DMZ
:if ([:len [/ip address find where interface=ether1]] = 0) do={
    /ip address add address=$DMZ_IP interface=ether1 comment="EXAMEN DMZ"
} else={
    /ip address set [find where interface=ether1] address=$DMZ_IP
}

# IP LAN
:if ([:len [/ip address find where interface=ether2]] = 0) do={
    /ip address add address=$LAN_IP interface=ether2 comment="EXAMEN LAN"
} else={
    /ip address set [find where interface=ether2] address=$LAN_IP
}

# DHCP POOL DMZ
:if ([:len [/ip pool find where name="EXAMEN-DMZ"]] = 0) do={
    /ip pool add name="EXAMEN-DMZ" ranges=$DMZ_POOL
} else={
    /ip pool set [find where name="EXAMEN-DMZ"] ranges=$DMZ_POOL
}

# DHCP POOL LAN
:if ([:len [/ip pool find where name="EXAMEN-LAN"]] = 0) do={
    /ip pool add name="EXAMEN-LAN" ranges=$LAN_POOL
} else={
    /ip pool set [find where name="EXAMEN-LAN"] ranges=$LAN_POOL
}

# RED DHCP DMZ
:if ([:len [/ip dhcp-server network find where comment="EXAMEN-DMZ"]] = 0) do={
    /ip dhcp-server network add address=$DMZ_RED gateway=$DMZ_GW dns-server=1.1.1.1,8.8.8.8 comment="EXAMEN-DMZ"
} else={
    /ip dhcp-server network set [find where comment="EXAMEN-DMZ"] address=$DMZ_RED gateway=$DMZ_GW dns-server=1.1.1.1,8.8.8.8
}

# RED DHCP LAN
:if ([:len [/ip dhcp-server network find where comment="EXAMEN-LAN"]] = 0) do={
    /ip dhcp-server network add address=$LAN_RED gateway=$LAN_GW dns-server=1.1.1.1,8.8.8.8 comment="EXAMEN-LAN"
} else={
    /ip dhcp-server network set [find where comment="EXAMEN-LAN"] address=$LAN_RED gateway=$LAN_GW dns-server=1.1.1.1,8.8.8.8
}

# DHCP SERVER DMZ
:if ([:len [/ip dhcp-server find where name="EXAMEN-DMZ"]] = 0) do={
    /ip dhcp-server add name="EXAMEN-DMZ" interface=ether1 address-pool="EXAMEN-DMZ" lease-time=10h30m disabled=no
} else={
    /ip dhcp-server set [find where name="EXAMEN-DMZ"] interface=ether1 address-pool="EXAMEN-DMZ" disabled=no
}

# DHCP SERVER LAN
:if ([:len [/ip dhcp-server find where name="EXAMEN-LAN"]] = 0) do={
    /ip dhcp-server add name="EXAMEN-LAN" interface=ether2 address-pool="EXAMEN-LAN" lease-time=10h30m disabled=no
} else={
    /ip dhcp-server set [find where name="EXAMEN-LAN"] interface=ether2 address-pool="EXAMEN-LAN" disabled=no
}

# BLOQUEAR DMZ HACIA LAN
:if ([:len [/ip firewall filter find where comment="EXAMEN-BLOQUEO-DMZ"]] = 0) do={
    /ip firewall filter add chain=forward action=drop src-address=$DMZ_RED dst-address=$LAN_RED comment="EXAMEN-BLOQUEO-DMZ"
} else={
    /ip firewall filter set [find where comment="EXAMEN-BLOQUEO-DMZ"] src-address=$DMZ_RED dst-address=$LAN_RED
}

# PERMITIR FRONTEND HACIA MARIADB
:if ([:len [/ip firewall filter find where comment="EXAMEN-MARIADB"]] = 0) do={
    /ip firewall filter add chain=forward action=accept connection-state=new protocol=tcp src-address=$FRONTEND_IP dst-address=$BACKEND_IP dst-port=3306 comment="EXAMEN-MARIADB" place-before=[/ip firewall filter find where comment="EXAMEN-BLOQUEO-DMZ"]
} else={
    /ip firewall filter set [find where comment="EXAMEN-MARIADB"] src-address=$FRONTEND_IP dst-address=$BACKEND_IP dst-port=3306
}

# NAT HACIA WIFI
:if ([:len [/ip firewall nat find where chain=srcnat and action=masquerade and out-interface=wlan1]] = 0) do={
    /ip firewall nat add chain=srcnat action=masquerade out-interface=wlan1 comment="EXAMEN-NAT"
}
EOF

# ==========================================
# MOSTRAR PLAN
# ==========================================

echo ""
echo "========== PLAN MIKROTIK =========="
echo "Router SSH: $MIKROTIK_HOST"
echo ""
echo "DMZ ether1: $DMZ_IP"
echo "DHCP DMZ: $DMZ_POOL"
echo "Frontend: $FRONTEND_IP"
echo ""
echo "LAN ether2: $LAN_IP"
echo "DHCP LAN: $LAN_POOL"
echo "Backend: $BACKEND_IP"
echo ""
echo "WiFi: $WIFI_MODO ($WIFI_SSID)"
echo "wlan1 y su DHCP Client no se modifican en esta fase."
echo "ether3 y ether4 no se modifican."
echo ""
echo "Archivo generado: $RSC"

if [[ "$MODO" == --plan ]]; then
    echo ""
    echo "Solo vista previa. Ningun cambio en MikroTik."
    exit 0
fi

# ==========================================
# APLICAR CONFIGURACION
# ==========================================

command -v ssh >/dev/null || {
    echo "Falta SSH"
    exit 1
}

command -v scp >/dev/null || {
    echo "Falta SCP"
    exit 1
}

echo ""
echo "Revisa primero el archivo $RSC."

read -r -p "Escribe APLICAR para continuar: " CONFIRMA

[[ "$CONFIRMA" == "APLICAR" ]] || {
    echo "Cancelado"
    exit 0
}

echo "Comprobando conexion SSH..."

ssh "admin@$MIKROTIK_HOST" '/system identity print'

echo "Subiendo archivo de configuracion..."

scp -O "$RSC" "admin@$MIKROTIK_HOST:$RSC"

echo "Comprobando sintaxis de RouterOS..."

ssh "admin@$MIKROTIK_HOST" \
"/import file-name=$RSC verbose=yes dry-run"
read -r -p "Si la comprobacion fue correcta, escribe EJECUTAR: " EJECUTAR

[[ "$EJECUTAR" == "EJECUTAR" ]] || {
    echo "Cancelado"
    exit 0
}

ssh "admin@$MIKROTIK_HOST" \
    "/import file-name=$RSC verbose=yes"

echo ""
echo "Importacion ejecutada."
echo "Comprueba DHCP y firewall en WinBox antes de cambiar cables."
