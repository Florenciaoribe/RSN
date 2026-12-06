
#!/usr/bin/env bash
set -euo pipefail

export AWS_PROFILE="${AWS_PROFILE:-laboratorio}"
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
export AWS_REGION="$AWS_DEFAULT_REGION"

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAVE="$BASE_DIR/labsuser(1).pem"

PROYECTOS=(
  "01-redes"
  "02-ec2"
  "03-servicios"
  "04-paiportarbolado"
  "05-ami-backend"
  "06-efs"
  "07-aws-backup"
)

echo "=================================="
echo "  DESPLIEGUE AUTOMATICO AWS"
echo "=================================="

# Comprobar requisitos
for comando in aws tofu python3 ssh; do
  if ! command -v "$comando" >/dev/null 2>&1; then
    echo "ERROR: falta el comando $comando"
    exit 1
  fi
done

if [[ ! -f "$CLAVE" ]]; then
  echo "ERROR: no existe la clave $CLAVE"
  exit 1
fi

if [[ "$(stat -c %a "$CLAVE")" != "400" ]]; then
  chmod 400 "$CLAVE"
fi

echo "Comprobando credenciales AWS..."
aws sts get-caller-identity --query Arn --output text

# Comprobar que MySQL y PaiportArbolado
# estan preparados antes de crear la AMI.
verificar_backend() {
  local front backend intento

  front=$(cd "$BASE_DIR/02-ec2" && tofu output -raw frontend_public_ip)
  backend=$(cd "$BASE_DIR/02-ec2" && tofu output -raw backend_private_ip)

  echo "Verificando MySQL en el backend..."

  for intento in 1 2 3 4 5 6; do
    if ssh \
      -i "$CLAVE" \
      -o BatchMode=yes \
      -o ConnectTimeout=10 \
      -o StrictHostKeyChecking=accept-new \
      -o "ProxyCommand=ssh -i '$CLAVE' -o BatchMode=yes -o StrictHostKeyChecking=accept-new -W %h:%p ubuntu@$front" \
      "ubuntu@$backend" \
      "sudo systemctl is-active --quiet mysql && sudo mysql -NBe \"SHOW DATABASES LIKE 'PaiportArbolado'\" | grep -Fxq PaiportArbolado"; then

      echo "OK: MySQL y PaiportArbolado disponibles."
      return 0
    fi

    echo "Backend no preparado. Comprobacion $intento/6"
    sleep 10
  done

  echo "ERROR: no se ha verificado MySQL y PaiportArbolado."
  echo "Se detiene el despliegue para evitar una AMI incompleta."
  return 1
}

# Ejecutar los proyectos en orden
for proyecto in "${PROYECTOS[@]}"; do
  echo ""
  echo "=================================="
  echo "Desplegando $proyecto"
  echo "=================================="

  if [[ "$proyecto" == "05-ami-backend" ]]; then
    verificar_backend
  fi

  cd "$BASE_DIR/$proyecto"

  tofu init -input=false
  tofu validate

  PLAN="despliegue.tfplan"

  tofu plan -input=false -out="$PLAN"

  # No permitir eliminaciones ni sustituciones
  # sin revision.
  if ! tofu show -json "$PLAN" | python3 -c '
import json
import sys

plan = json.load(sys.stdin)
peligrosos = []

for recurso in plan.get("resource_changes", []):
    acciones = recurso.get("change", {}).get("actions", [])
    if "delete" in acciones:
        peligrosos.append(recurso.get("address", "desconocido"))

if peligrosos:
    print("ERROR: el plan propone eliminar o sustituir:")
    for recurso in peligrosos:
        print(" -", recurso)
    sys.exit(1)
'; then
    echo "Despliegue detenido. Revisa el plan."
    exit 1
  fi

  tofu apply -input=false "$PLAN"
  rm -f "$PLAN"

  echo "OK: $proyecto completado."
done

cd "$BASE_DIR/02-ec2"

echo ""
echo "=================================="
echo "   DESPLIEGUE FINALIZADO"
echo "=================================="

echo "IP publica frontend:"
tofu output -raw frontend_public_ip

echo ""
echo "IP privada backend:"
tofu output -raw backend_private_ip

echo ""
echo "URL del frontend:"
tofu output -raw frontend_url
echo ""
