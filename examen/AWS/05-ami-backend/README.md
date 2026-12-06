# AWS: AMI y clon del backend de PaiportaArbolado

## Objetivo
Crear una AMI de la EC2 backend que contiene MySQL y una instancia clonada privada, sin sustituir el backend original.

## Requisitos
- 01-redes, 02-ec2, 03-servicios y 04-paiportarbolado aplicados completamente.
- Datos cargados en MySQL antes de crear la AMI.
- Credenciales de AWS Academy vigentes y AWS_PROFILE=laboratorio.
- Conservar los estados locales de los proyectos anteriores.

## Uso
```bash
cd ~/Baixades/examen/AWS/05-ami-backend
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1
tofu init
tofu fmt
tofu validate
tofu plan -out=ami-backend.tfplan
# Revisar que solo se añada una AMI y una EC2 clonada.
tofu apply ami-backend.tfplan
tofu output
```

La AMI usa snapshot_without_reboot=false, por lo que AWS puede reiniciar brevemente el backend original.

## Verificacion
Comprobar ambas instancias y la AMI en la consola. Conectarse al clon a traves del frontend (bastion) mediante la clave del laboratorio y comparar bases de datos MySQL. No modificar la base de datos original. El clon tendra su propia copia de los discos EBS. Si MySQL guarda datos fuera de los discos de la EC2 (p.ej. en EFS), esos datos NO quedan independizados con esta AMI.

## Desplegar todo
Agregar 05-ami-backend despues de 04-paiportarbolado en desplegar.sh. No incluir 05-wordpress ni 05-ami-wordpress. El proyecto 06-efs puede ejecutarse despues, y 07-aws-backup cuando este implementado. No ejecutar destroy sin respaldo y revision del plan.

## Advertencias
Los IDs son obtenidos del estado local de 02-ec2, sin codificarlos manualmente. El nombre fijo de la AMI debe ser unico por region/cuenta; si una imagen con ese nombre persiste fuera del estado, cambiar el nombre o gestionarla explicitamente antes de aplicar. AWS Academy puede restringir CreateImage o RunInstances.
