# AWS 05-AMI: clon de Compra Paiporta

Equivalente AWS de la plantilla + clon de Proxmox `FSN/PROXMOX/WORDPRESS/tarea.md`.

Se ejecuta en una **carpeta independiente**, al mismo nivel que `05-wordpress`. Lee el ID de la EC2 original desde `../05-wordpress/terraform.tfstate`. Crea una AMI EBS consistente y, por defecto, una segunda EC2 desde la imagen con SG propio. No cambia la configuración de recursos del proyecto original.

**IMPORTANTE: el proceso de creación de AMI reinicia brevemente la EC2 original** para proteger la consistencia del disco. No la elimina ni la sustituye, pero durante el reinicio Compra Paiporta original puede dejar de responder. Esta operación genera costes por snapshots, almacenamiento y la nueva EC2. **No borres la AMI ni la EC2 sin guardar una copia si necesitas esos contenidos.**

La AMI copia el disco (WordPress, base de datos local, contenidos y usuarios). La nueva EC2 necesita una URL diferente. `configurar-clon.sh` se ejecuta con cloud-init en el primer arranque, obtiene su IP por IMDSv2 y actualiza la base de datos WordPress usando WP-CLI. Solo opera sobre el clon, no sobre el original.

## Uso
1. Copiar el contenido de este ZIP en `~/Baixades/examen/AWS/05-ami-wordpress` (proyecto nuevo, sin estado compartido).
2. Configurar `AWS_PROFILE=laboratorio` y `AWS_DEFAULT_REGION=us-east-1`; comprobar `aws sts get-caller-identity`.
3. `tofu init && tofu validate && tofu plan -out=ami.tfplan`.
4. Revisar **AMI, security group y nueva EC2** como únicos recursos y ejecutar `tofu apply ami.tfplan`.
5. `tofu output` muestra el ID de la AMI y la URL del clon.
6. Esperar que cloud-init del clon termine. Comprobar `http://IP_CLON`, entrada `Prueba`/`Novedades`, páginas Comercio, Cupones y Ayuda.

Si la instancia tiene IP nueva después de pararse/arrancar, las URL de WordPress pueden requerir una nueva actualización. No se automatizan todas las futuras variaciones de IP con cloud-init (solo primer arranque). Para persistencia pública, valorar Elastic IP.

La imagen contiene las credenciales WordPress y la base de datos. No publiques la AMI, ni reutilices credenciales débiles.

Si cambió tu IP pública: `tofu plan`/`tofu apply` actualizan el SG del clon. NO ejecutar `tofu destroy` sin revisar el borrado de la AMI, snapshot y clon.

**Separación de tareas:** `05-wordpress` original no se modifica; `05-ami-wordpress` crea imagen/clon; `06-efs` será posterior, según el enunciado.
