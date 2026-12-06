# AWS/03-servicios: Apache + PHP / MySQL

Configura **las dos EC2 ya creadas** por `AWS/02-ec2`. No crea instancias, VPC ni subredes. Lee sus identificadores e IP mediante el estado local de `02-ec2`.

## Requisitos

- Mantener `AWS/01-redes`, `AWS/02-ec2` y `AWS/03-servicios` como carpetas hermanas.
- Haber aplicado NAT Gateway en `01-redes` (backend debe poder ejecutar `sudo apt update`).
- SSH al frontend y salto SSH al backend operativos.
- Credenciales de AWS Academy vigentes y `AWS_PROFILE=laboratorio`.
- La clave de SSH debe corresponder al par de claves `vockey` usado por las EC2.

## Preparacion

```bash
cd ~/Baixades/examen/AWS/03-servicios
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```

En `terraform.tfvars`, especifica la **ruta absoluta** real de la clave. Ejemplo: `/home/foribe/Baixades/examen/AWS/labsuser(1).pem`. En `tfvars`, los parentesis no llevan barras invertidas. Cuando escribas el nombre en Bash sin comillas, utiliza `labsuser\(1\).pem`.

```bash
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1
tofu fmt
tofu init
tofu validate
tofu plan
```

Deberian aparecer `2 to add` (dos recursos `terraform_data` de aprovisionamiento). **Revisa el plan antes de ejecutar** `tofu apply`. La primera ejecucion instala paquetes en ambas EC2; no sustituye instancias.

## Verificacion

En frontend (SSH con la clave correcta):

```bash
php -v
apache2ctl configtest
systemctl is-active apache2
```

En backend (SSH a traves del frontend):

```bash
systemctl is-active mysql
sudo mysqladmin ping
sudo ss -lntp | grep 3306
```

**Nota**: MySQL queda escuchando solo en `127.0.0.1` por seguridad hasta crear la base de datos y un usuario de acceso minimo en la siguiente fase `04-paiportarbolado`. El security group ya permite el puerto 3306 desde el frontend, pero aun no es posible conectarse remotamente. No guardar contrasenas de MySQL en archivos `.tf`, `.tfvars` ni scripts subidos a Git.

## Limitaciones

Los provisioners remotos son adecuados como practica controlada, pero tienen menor trazabilidad de cambios que una configuracion declarativa o imagen preinstalada. Editar los scripts disparara un nuevo aprovisionamiento. `tofu destroy` de este directorio **no desinstala** los paquetes ya instalados; solo retira los recursos `terraform_data` del estado.

**Orden de destruccion**: primero 03-servicios (solo estado), despues 02-ec2 (EC2), por ultimo 01-redes (incluido NAT); no destruir redes mientras sigan funcionando las EC2.
