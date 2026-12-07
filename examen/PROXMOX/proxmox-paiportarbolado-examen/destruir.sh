#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ -f .local.env && -f examen.auto.tfvars.json ]] || { echo 'Falta la configuracion local'; exit 1; }
set -a;source .local.env;set +a
# El estado de este directorio es independiente de las practicas anteriores.
tofu plan -destroy -out=.destruir.tfplan
read -r -p 'Esto elimina los LXC y sus datos del proyecto. Escribe BORRAR-EXAMEN: ' confirm
[[ "$confirm" == BORRAR-EXAMEN ]] || { echo 'Cancelado'; exit 1; }
tofu apply .destruir.tfplan
rm -f .destruir.tfplan
