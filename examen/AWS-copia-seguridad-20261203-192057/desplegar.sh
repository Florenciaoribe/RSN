
#!/usr/bin/env bash
set -euo pipefail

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

# Comprobar datos obligatorios
for dato in EMPRESA BASE_DATOS VPC SUBRED_PUBLICA \
            SUBRED_PRIVADA FRONTEND BACKEND TIPO \
            USUARIO_WEB PASSWORD_WEB \
            USUARIO_MYSQL PASSWORD_MYSQL \
            USUARIO_APP PASSWORD_APP AMI EFS
do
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

# Nombre para recursos AWS
PREFIJO=$(printf '%s' "$EMPRESA" |
    tr '[:upper:]' '[:lower:]' |
    sed 's/[^a-z0-9-]/-/g; s/--*/-/g; s/^-//; s/-$//')

[[ -n "$PREFIJO" ]] || {
    echo "ERROR: nombre de empresa no valido"
    exit 1
}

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

# SSH
export TF_VAR_ssh_private_key_path="$CLAVE"

# Base de datos
export TF_VAR_db_name="$BASE_DATOS"
export TF_VAR_db_user="$USUARIO_APP"
export TF_VAR_db_password="$PASSWORD_APP"
export TF_VAR_mysql_admin_user="$USUARIO_MYSQL"
export TF_VAR_mysql_admin_password="$PASSWORD_MYSQL"

# Usuario de la web
export TF_VAR_web_username="$USUARIO_WEB"
export TF_VAR_initial_admin_password="$PASSWORD_WEB"

# ==========================================
# 4. PROYECTOS QUE UTILIZAREMOS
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

# AWS Backup NO se incluye.

# ==========================================
# 5. COMPROBAR LA CONFIGURACION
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
echo "Tipo EC2: $TIPO"
echo "AMI: $AMI"
echo "EFS: $EFS"
echo "==================================="

# Antes de permitir el despliegue, verificamos
# que los modulos acepten las nuevas variables.

comprobar_variables() {
    local modulo="$1"
    shift
    local variable

    for variable in "$@"; do
        if ! grep -rqE \
          "^[[:space:]]*variable[[:space:]]+\"${variable}\"" \
          "$BASE_DIR/$modulo" --include="*.tf"; then

            echo "PENDIENTE: $modulo no declara $variable"
            return 1
        fi
    done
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
# 6. DESPLIEGUE
# ==========================================

if [[ "${1:-}" == "--preparar" ]]; then
    echo "Comprobacion terminada. No se ha desplegado nada."
    exit 0
fi

for comando in aws tofu python3; do
    command -v "$comando" >/dev/null || {
        echo "ERROR: falta $comando"
        exit 1
    }
done

aws sts get-caller-identity --query Arn --output text

for proyecto in "${PROYECTOS[@]}"; do

    echo
    echo "================================="
    echo " DESPLEGANDO $proyecto"
    echo "================================="

    cd "$BASE_DIR/$proyecto"

    tofu init -input=false
    tofu validate

    PLAN="despliegue.tfplan"

    tofu plan -input=false -out="$PLAN"

    # Bloquear eliminaciones y sustituciones
    if ! tofu show -json "$PLAN" | python3 -c '
import json
import sys

plan = json.load(sys.stdin)

for recurso in plan.get("resource_changes", []):
    acciones = recurso.get("change", {}).get("actions", [])

    if "delete" in acciones:
        print("ERROR: sustitucion o eliminacion detectada:")
        print(recurso["address"])
        sys.exit(1)
'; then
        echo "Despliegue detenido por seguridad."
        exit 1
    fi

    tofu apply -input=false "$PLAN"
    rm -f "$PLAN"

    echo "OK: $proyecto"
done

echo
echo "================================="
echo " DESPLIEGUE FINALIZADO"
echo "================================="

cd "$BASE_DIR/02-ec2"

echo "IP publica frontend:"
tofu output -raw frontend_public_ip

echo
echo "IP privada backend:"
tofu output -raw backend_private_ip
echo
