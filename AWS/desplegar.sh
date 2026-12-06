
#!/usr/bin/env bash
set -euo pipefail
umask 077

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ==========================================
# 1. LEER LOS DATOS DEL CONFIGURADOR
# ==========================================

CONFIG="$BASE_DIR/configuracion.env"

if [[ ! -f "$CONFIG" ]]; then
    echo "ERROR: primero ejecuta ./configurar.sh"
    exit 1
fi

set -a
source "$CONFIG"
set +a

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Comprobar datos obligatorios
for dato in EMPRESA BASE_DATOS VPC SUBRED_PUBLICA \
            SUBRED_PRIVADA FRONTEND BACKEND TIPO \
            WEB USUARIO_WEB PASSWORD_WEB \
            USUARIO_MYSQL PASSWORD_MYSQL \
            USUARIO_APP PASSWORD_APP AMI EFS \
            IP_FRONTEND IP_BACKEND; do

    if [[ -z "${!dato:-}" ]]; then
        echo "ERROR: falta el dato $dato"
        exit 1
    fi
done

# ==========================================
# 2. CONFIGURAR AWS
# ==========================================

export AWS_PROFILE="${AWS_PROFILE:-laboratorio}"
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
export AWS_REGION="$AWS_DEFAULT_REGION"

CLAVE="$BASE_DIR/labsuser(1).pem"

if [[ ! -f "$CLAVE" ]]; then
    echo "ERROR: no encuentro la clave SSH"
    exit 1
fi

chmod 400 "$CLAVE"

# ==========================================
# 3. PASAR LOS DATOS A OPENTOFU
# ==========================================

PREFIJO=$(printf '%s' "$EMPRESA" | \
    tr '[:upper:]' '[:lower:]' | \
    sed 's/[^a-z0-9-]/-/g; s/--*/-/g; s/^-//; s/-$//')

if [[ -z "$PREFIJO" ]]; then
    echo "ERROR: nombre de empresa no valido"
    exit 1
fi

export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_project_name="$PREFIJO"

# Redes
export TF_VAR_vpc_cidr="$VPC"
export TF_VAR_public_subnet_cidr="$SUBRED_PUBLICA"
export TF_VAR_private_subnet_cidr="$SUBRED_PRIVADA"

# Servidores
export TF_VAR_instance_type="$TIPO"
export TF_VAR_frontend_name="$FRONTEND"
export TF_VAR_backend_name="$BACKEND"
export TF_VAR_frontend_private_ip="$IP_FRONTEND"
export TF_VAR_backend_private_ip="$IP_BACKEND"

# SSH
export TF_VAR_ssh_private_key_path="$CLAVE"

# Base de datos
export TF_VAR_db_name="$BASE_DATOS"
export TF_VAR_db_user="$USUARIO_APP"
export TF_VAR_db_password="$PASSWORD_APP"
export TF_VAR_mysql_admin_user="$USUARIO_MYSQL"
export TF_VAR_mysql_admin_password="$PASSWORD_MYSQL"

# Usuario web
export TF_VAR_web_username="$USUARIO_WEB"
export TF_VAR_initial_admin_password="$PASSWORD_WEB"
export TF_VAR_web_path="$WEB"

# ==========================================
# 4. MODULOS QUE UTILIZAREMOS
# ==========================================

PROYECTOS=(
    "01-redes"
    "02-ec2"
    "03-servicios"
    "04-paiportarbolado"
)

if [[ "${AMI,,}" == "s" ]]; then
    PROYECTOS+=("05-ami-backend")
fi

if [[ "${EFS,,}" == "s" ]]; then
    PROYECTOS+=("06-efs")
fi

# AWS Backup no se incluye

# ==========================================
# 5. COMPROBAR CONFIGURACION
# ==========================================

echo
echo "========== CONFIGURACION =========="
echo "Empresa: $EMPRESA"
echo "Base de datos: $BASE_DATOS"
echo "VPC: $VPC"
echo "Subred publica: $SUBRED_PUBLICA"
echo "Subred privada: $SUBRED_PRIVADA"
echo "Frontend: $FRONTEND"
echo "Backend: $BACKEND"
echo "IP frontend: $IP_FRONTEND"
echo "IP backend: $IP_BACKEND"
echo "Tipo EC2: $TIPO"
echo "AMI: $AMI"
echo "EFS: $EFS"
echo "==================================="

comprobar_variables() {
    local modulo="$1"
    shift
    local variable

    for variable in "$@"; do

        if ! grep -rqE \
            "^[[:space:]]*variable[[:space:]]+\"${variable}\"" \
            --include="*.tf" "$BASE_DIR/$modulo"; then

            echo "PENDIENTE: $modulo no declara $variable"
            return 1
        fi
    done

    return 0
}

echo
echo "Comprobando integracion de variables..."

PENDIENTES=0

comprobar_variables "02-ec2" \
    frontend_name backend_name || PENDIENTES=1

comprobar_variables "04-paiportarbolado" \
    db_name db_user db_password \
    mysql_admin_user mysql_admin_password \
    web_username || PENDIENTES=1

if [[ "$PENDIENTES" -ne 0 ]]; then
    echo
    echo "DESPLIEGUE BLOQUEADO."
    echo "Todavia debemos adaptar los modulos indicados."
    echo "No se ha modificado ningun recurso AWS."
    exit 1
fi

echo "Variables declaradas correctamente."

# ==========================================
# 6. MODO COMPROBACION
# ==========================================

if [[ "${1:-}" == "--preparar" ]]; then
    echo "Comprobacion terminada."
    echo "No se ha desplegado nada."
    exit 0
fi

# ==========================================
# 7. COMPROBAR HERRAMIENTAS
# ==========================================

for comando in aws tofu python3; do

    if ! command -v "$comando" >/dev/null; then
        echo "ERROR: falta $comando"
        exit 1
    fi
done

aws sts get-caller-identity --query Arn --output text

# ==========================================
# 8. GENERAR VARIABLES ACTUALIZADAS
# ==========================================

# Los valores de configuracion.env deben tener
# prioridad sobre los antiguos de terraform.tfvars.
#
# Generamos un archivo JSON temporal con las variables
# que cada modulo tiene declaradas.
#
# No modificamos ningun archivo .tf ni terraform.tfvars.

crear_archivo_variables() {
    local destino="$1"

    python3 - "$destino" <<'PY'
import glob
import json
import os
import re
import sys

variables_declaradas = set()

for ruta in glob.glob("*.tf"):
    with open(ruta, encoding="utf-8") as archivo:
        contenido = archivo.read()

        encontradas = re.findall(
            r'^\s*variable\s+"([A-Za-z_][A-Za-z0-9_]*)"',
            contenido,
            flags=re.MULTILINE
        )

        variables_declaradas.update(encontradas)

valores = {}

for nombre in sorted(variables_declaradas):
    clave = "TF_VAR_" + nombre

    if clave in os.environ:
        valores[nombre] = os.environ[clave]

with open(sys.argv[1], "w", encoding="utf-8") as archivo:
    json.dump(
        valores,
        archivo,
        ensure_ascii=False,
        indent=2
    )
PY
}

VARIABLES_TEMP=""

limpiar_temporales() {
    if [[ -n "$VARIABLES_TEMP" ]]; then
        rm -f -- "$VARIABLES_TEMP"
    fi
}

trap limpiar_temporales EXIT

# ==========================================
# 9. DESPLEGAR LOS MODULOS
# ==========================================

for proyecto in "${PROYECTOS[@]}"; do

    echo
    echo "================================="
    echo " DESPLEGANDO $proyecto"
    echo "================================="

    cd "$BASE_DIR/$proyecto"

    tofu init -input=false
    tofu validate

    PLAN="despliegue.tfplan"

    # Crear variables temporales con los datos nuevos
    VARIABLES_TEMP="$(mktemp --suffix=.tfvars.json)"
    chmod 600 "$VARIABLES_TEMP"

    crear_archivo_variables "$VARIABLES_TEMP"

    # Usar las variables nuevas con prioridad
    tofu plan \
        -input=false \
        -var-file="$VARIABLES_TEMP" \
        -out="$PLAN"

    chmod 600 "$PLAN"

    # ======================================
    # PROTECCION CONTRA BORRADOS
    # ======================================

    # Permitimos regenerar archivos locales,
    # pero bloqueamos sustituciones o eliminaciones
    # de infraestructura de AWS.

    if ! tofu show -json "$PLAN" | python3 -c '
import json
import sys

plan = json.load(sys.stdin)

for recurso in plan.get("resource_changes", []):

    acciones = recurso.get("change", {}).get("actions", [])
    tipo = recurso.get("type", "")

    reemplazo = (
        len(acciones) == 2
        and set(acciones) == {"delete", "create"}
    )

    permitido = (
        reemplazo
        and tipo in (
            "terraform_data",
            "local_sensitive_file",
            "local_file"
        )
    )

    if "delete" in acciones and not permitido:
        print("ERROR: sustitucion o eliminacion peligrosa:")
        print(recurso["address"])
        sys.exit(1)
'; then

        echo
        echo "Despliegue detenido por seguridad."
        echo "No se ha aplicado el plan."
        exit 1
    fi

    # ======================================
    # APLICAR EL PLAN
    # ======================================

tofu apply -input=false -var-file="$VARIABLES_TEMP" "$PLAN"
    rm -f "$PLAN"

    limpiar_temporales
    VARIABLES_TEMP=""

    echo "OK: $proyecto"

done

# ==========================================
# 10. RESULTADO FINAL
# ==========================================

echo
echo "================================="
echo " DESPLIEGUE FINALIZADO"
echo "================================="

cd "$BASE_DIR/02-ec2"

echo
echo "IP publica frontend:"
tofu output -raw frontend_public_ip

echo
echo "IP privada backend:"
tofu output -raw backend_private_ip

echo
