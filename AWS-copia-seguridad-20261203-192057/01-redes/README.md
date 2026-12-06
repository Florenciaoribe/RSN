# AWS 01: Redes con OpenTofu

Crea una VPC con una subred pública y otra privada, ambas en una misma zona de disponibilidad, un Internet Gateway, una ruta pública por defecto y tablas de rutas separadas. La subred privada **no tiene NAT ni salida directa a Internet**. No crea ni modifica la VPC predeterminada.

## Requisitos

- Laboratorio AWS con permisos para VPC, subredes, gateways, rutas y tablas de rutas.
- OpenTofu y AWS CLI instalados.
- Credenciales temporales de AWS Academy configuradas con `aws_session_token`.

## Uso

```bash
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1
aws sts get-caller-identity
cp terraform.tfvars.example terraform.tfvars
# Edita terraform.tfvars para tu laboratorio

tofu fmt -check
tofu init
tofu validate
tofu plan -out=redes.tfplan
# Revisa los cambios antes de ejecutar
tofu apply redes.tfplan
tofu output
```

Para eliminar únicamente los recursos gestionados por este proyecto, si ninguna EC2 u otro servicio depende de ellos:

```bash
tofu plan -destroy
tofu destroy
```

**Advertencia:** `tofu destroy` no debe ejecutarse mientras los siguientes proyectos usen esta VPC. No pongas credenciales en archivos `.tf`, `.tfvars` ni en Git.
