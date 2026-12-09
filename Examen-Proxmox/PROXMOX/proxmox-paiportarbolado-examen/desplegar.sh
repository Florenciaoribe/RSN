#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ -f .local.env && -f examen.auto.tfvars.json && -f .db-secret.env ]] || { echo 'Antes ejecuta ./configurar.sh' >&2; exit 1; }
set -a; source .local.env; set +a
: "${PM_API_URL:?}" "${PM_API_TOKEN_ID:?}" "${PM_API_TOKEN_SECRET:?}"
command -v tofu >/dev/null || { echo 'Falta OpenTofu' >&2; exit 1; }
tofu init
tofu validate
tofu plan -out=.examen.tfplan
if tofu show -json .examen.tfplan | python3 -c 'import json,sys; p=json.load(sys.stdin); d=[x for x in p.get("resource_changes",[]) if "delete" in x["change"]["actions"]]; print("CAMBIOS DESTRUCTIVOS BLOQUEADOS:", [x["address"] for x in d]) if d else None; sys.exit(bool(d))'; then
  :
else
  echo 'No se aplicara un plan que elimine/reemplace recursos. Revisa antes.' >&2
  exit 1
fi
if [[ ${1:-} == '--plan' ]]; then
 echo 'Solo plan, no se ha creado ni instalado nada.'
 exit 0
fi
read -r -p 'Escribe DESPLEGAR para crear los DOS LXC del examen: ' ok
[[ "$ok" == 'DESPLEGAR' ]] || { echo 'Cancelado'; exit 1; }
tofu apply .examen.tfplan
rm -f .examen.tfplan
./aprovisionar.sh
