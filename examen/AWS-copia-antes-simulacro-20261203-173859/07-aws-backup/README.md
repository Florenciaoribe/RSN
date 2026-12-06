# Actividad 5b - AWS Backup adaptada a PaiportaArbolado

Proyecto independiente `07-aws-backup`. Objetivo: reproducir la primera parte del PDF original sobre un **EBS de prueba** añadido al frontend existente, sin tocar su disco raiz ni borrar datos.

## Qué automatiza `tofu apply`

- EBS gp3 de 2 GiB en la **misma AZ que el frontend**.
- Adjuntarlo al frontend y preparar `/mnt/datos` por SSH, identificando el EBS por ID, no por una ruta `/dev/nvme...` fija.
- Crear el archivo `prueba-aws-backup.txt` con el contenido `Version al crear el backup` **solo si no existe**.
- Crear un Backup vault, Backup plan diario (03:00 UTC, retención 7 días) y una selección que protege **solo ese volumen EBS**.
- Utilizar el rol preexistente `LabRole`. **No crea roles ni modifica permisos IAM**.

⚠️ AWS Academy puede prohibir `iam:PassRole`, `backup:StartBackupJob`, `backup:StartRestoreJob`, KMS, u otras acciones. Si sucede, parar y consultar al docente. No intentar elevar permisos.

## Puesta en marcha

```bash
cd ~/Baixades/examen/AWS/07-aws-backup
export AWS_PROFILE=laboratorio AWS_DEFAULT_REGION=us-east-1
tofu init
tofu fmt
tofu validate
tofu plan
# Revisar que no reemplaza frontend ni backend
# Solo si el plan es correcto:
tofu apply
```

**No adjuntar, formatear ni montar a mano ningún disco existente**. La aplicación PaiportaArbolado y su MySQL permanecen intactos.

## Prueba de AWS Backup (equivalente a secciones 4 y 5 del PDF)

1. Crear copia bajo demanda, controlada y con confirmación:

   ```bash
   ./iniciar-backup.sh
   ```

2. Confirmar que termina en `COMPLETED`:

   ```bash
   aws backup describe-backup-job --backup-job-id "$(cat .ultimo-backup-job-id)" --query '[State,RecoveryPointArn,StatusMessage]' --output table
   aws backup list-recovery-points-by-backup-vault --backup-vault-name "$(tofu output -raw vault_name)" --output table
   ```

3. **Después de la copia**, modificar el archivo temporal de prueba en el frontend. Se hace expresamente para comprobar el RPO, no es un cambio de infraestructura:

   ```bash
   ssh -i '../labsuser(1).pem' "ubuntu@$(tofu output -raw frontend_public_ip)" \
     'echo "Version posterior al backup" | sudo tee /mnt/datos/prueba-aws-backup.txt && sync'
   ```

4. Restaurar el punto de recuperacion **como un volumen EBS nuevo** en la misma AZ. Se puede hacer en `AWS Backup > Backup vaults > Recovery points > Restore` utilizando `LabRole`. **No se debe sobrescribir el EBS de prueba original**. AWS Backup puede requerir metadatos especiales y permiso `iam:PassRole`.

   Alternativa por CLI, una vez conocido el recovery point y comprobados los metadatos:

   ```bash
   aws backup get-recovery-point-restore-metadata \
     --backup-vault-name "$(tofu output -raw vault_name)" \
     --recovery-point-arn 'ARN_DEL_RECOVERY_POINT'
   ```

   La restauración CLI se inicia con `aws backup start-restore-job --backup-vault-name ...` **NO**: ese comando usa `--recovery-point-arn`, `--iam-role-arn` y `--metadata`. Consulta la ayuda/documentación antes de ejecutarlo. La restauracion es un proceso separado del `tofu apply` habitual para que no cree volúmenes repetidos.

5. Conectar el **volumen restaurado** al frontend **sin desconectar el original** (AWS EC2 → Volumes → Attach volume). Identificarlo por ID/serial, montarlo **solo lectura** en `/mnt/recuperacion`, y verificar `Version al crear el backup`. No ejecutar `mkfs` sobre el volumen restaurado. Los nombres NVMe cambian entre instancias.

## Segunda parte: recuperar una EC2 de PaiportaArbolado

El PDF original utiliza WordPress con aplicación y BD en la **misma EC2**; no es equivalente a nuestro proyecto de frontend PHP + backend MySQL. Debemos adaptar esa demostración al **clon de backend** y solo simular un desastre si el docente autoriza la prueba, nunca sobre backend original. Para un respaldo coherente de MySQL conviene detener sus escrituras o hacer un backup consistente de la BD. Una AMI no equivale por sí misma a AWS Backup.

La restauración completa de instancia crea otra EC2. Mantener el recurso original y no ejecutar `DROP DATABASE` en la base de datos de trabajo.

## Limpieza

No hacer `tofu destroy` mientras haya recovery points, vaults en uso, trabajos de copia/restauración o volúmenes restaurados. Revisar y limpiar solo recursos propios. Vault con puntos de recuperación **no puede eliminarse** hasta liberar esos puntos según permisos y políticas.
