#!/usr/bin/env bash
set -euo pipefail
export AWS_PROFILE="${AWS_PROFILE:-laboratorio}"
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
for cmd in tofu aws; do command -v "$cmd" >/dev/null || { echo "Falta $cmd"; exit 1; }; done
aws sts get-caller-identity >/dev/null
VOLUME_ARN="$(tofu output -raw volumen_ebs_arn)"
VAULT="$(tofu output -raw vault_name)"
ROLE="$(tofu output -raw backup_role_arn)"
echo "Recurso que se protegera: $VOLUME_ARN"
echo "Vault: $VAULT"
read -r -p '¿Iniciar copia bajo demanda del EBS de PRUEBA? [si/NO] ' RESP
[[ "$RESP" == "si" ]] || { echo 'Cancelado'; exit 0; }
JOB="$(aws backup start-backup-job --backup-vault-name "$VAULT" --resource-arn "$VOLUME_ARN" --iam-role-arn "$ROLE" --query BackupJobId --output text)"
printf 'BackupJobId=%s\n' "$JOB"
printf '%s\n' "$JOB" > .ultimo-backup-job-id
echo 'Consulta: aws backup describe-backup-job --backup-job-id '"$JOB"
echo 'Cuando finalice en COMPLETED, consulta los puntos de recuperacion del vault.'
