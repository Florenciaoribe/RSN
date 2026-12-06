# AWS 06: EFS compartido con OpenTofu

## Objetivo
Crear Amazon EFS en la VPC del examen y montarlo automaticamente en `/mnt/efs` en las EC2 frontend y backend existentes, sin reemplazarlas. Una prueba automatica crea `prueba-efs.txt` en el frontend y lo lee desde el backend.

## Requisitos
- Laboratorio AWS Academy activo; perfil `laboratorio` actualizado (`aws sts get-caller-identity`).
- Infraestructura existente en `01-redes` y `02-ec2`, estados locales intactos.
- Clave SSH en `../labsuser(1).pem` (desde `06-efs`).
- **Ambas EC2 deben estar Running** y accesibles por SSH desde el ordenador; el backend debe permitir SSH desde el frontend. Si estan detenidas, arrancarlas antes.
- Acceso a repositorios de Ubuntu para instalar `nfs-common` en ambas EC2 (NAT para el backend).
- Permisos AWS Academy para EFS, EC2 DescribeSubnets y grupos de seguridad.

## Uso
```bash
cd ~/Baixades/examen/AWS/06-efs
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1
tofu init
tofu fmt
tofu validate
tofu plan -out=efs.tfplan
# Comprobar plan: EFS, grupo de seguridad, reglas, mount targets y terraform_data.
# NO debe recrear ninguna EC2, VPC ni subred.
tofu apply efs.tfplan
tofu output
```

## Prueba
En la salida de `tofu apply`, `montaje_frontend` crea `/mnt/efs/prueba-efs.txt` y `montaje_backend` lee su contenido. Debe mostrar `frontend-creo-este-archivo`.

## Diseño
- Los IDs de VPC, EC2, subredes y SG provienen de `terraform_remote_state` local: **sin IPs de EC2 fijadas a mano**.
- Por cada zona de disponibilidad distinta crea un mount target; si ambas subredes comparten AZ, crea solo uno (en subred privada). AWS permite solo uno por AZ.
- NFS 2049 permitido solo desde los grupos SG frontend y backend, sin apertura a Internet.
- Usa `nfs-common` y NFSv4.1 con fstab persistente.
- El backend se configura desde OpenTofu con salto SSH por el frontend, sin copiar claves al frontend.
- `triggers_replace` NO incluye las IPs públicas: cambios de IP no provocan reinstalaciones de montaje.
- Si cambian las IP o SG por una nueva sesion, actualizar el proyecto `02-ec2` primero. Las referencias de estado se refrescan con `tofu plan` de `06-efs`.

## Notas
- **Amazon EFS es de pago**, incluso sin guardar datos importantes, y las EC2/NAT tambien pueden generar costes. Destruir o cerrar recursos cuando corresponda al final del laboratorio.
- El uso de `terraform_data` y SSH funciona bien como ejercicio, pero no es el mecanismo ideal de aprovisionamiento para produccion.
- La solucion presupone el funcionamiento de la conectividad SSH frontend->backend ya existente en `03-servicios`.
- Si `tofu plan` marca reemplazos inesperados de recursos existentes, no aplicar.
