# AWS/02-ec2: frontend y backend con OpenTofu

## Objetivo

Crear **dos EC2 Ubuntu Server 24.04** en las redes gestionadas por `AWS/01-redes`:

- **Frontend** en la subred publica, con IP publica y Apache instalado mediante User Data.
- **Backend** en la subred privada, sin IP publica y **sin MySQL todavia** (la subred privada no tiene NAT).
- Grupos de seguridad independientes: SSH/HTTP al frontend desde una IP autorizada; SSH y MySQL al backend solo desde el grupo del frontend.

Este es el bloque de **instancias y seguridad inicial**, no la instalacion completa de PaiportaArbolado ni WordPress.

## Requisitos

1. Tener **`AWS/01-redes` desplegado** correctamente, con su archivo `terraform.tfstate` **local**.
2. Extraer `02-ec2` al lado de `01-redes` (no dentro), por ejemplo:

   ```text
   AWS/
   ├── 01-redes/
   │   ├── main.tf
   │   └── terraform.tfstate  # existe SOLO en tu equipo
   └── 02-ec2/
       ├── main.tf
       ├── security.tf
       └── ...
   ```

3. Usar el perfil AWS Academy `laboratorio` con credenciales temporales vigentes.
4. Confirmar que `vockey` existe en el laboratorio, o indicar otro `key_name` existente. La clave privada `.pem` no se guarda en el proyecto.
5. Confirmar que el tipo de EC2 seleccionado esta permitido. **Crear dos instancias, sus discos y dos IPv4 pueden generar costes.**

## Preparacion

```bash
cd ~/Baixades/examen/AWS/02-ec2    # Ajusta la ruta a tu equipo
cp terraform.tfvars.example terraform.tfvars
```

Edita `terraform.tfvars`: sustituye `198.51.100.10/32` por tu IP publica actual con `/32` en **admin_cidr** y **web_cidr**. Actualiza `key_name` o `instance_type` si corresponde. No copies secretos en archivos `.tf`/`.tfvars`.

```bash
export AWS_PROFILE=laboratorio
export AWS_DEFAULT_REGION=us-east-1
aws sts get-caller-identity
aws ec2 describe-key-pairs --key-names vockey --region us-east-1
```

## Comandos de OpenTofu

```bash
tofu fmt -recursive
tofu init
tofu validate
tofu plan
```

**Revisa el plan antes de continuar**: se esperan **4 recursos nuevos** (2 grupos de seguridad y 2 instancias); las VPC y subredes son datos leidos del estado anterior y no deben aparecer como recursos a crear/modificar/eliminar. El numero exacto puede variar si cambias la configuracion.

Cuando el plan sea correcto:

```bash
tofu apply
```

## Comprobaciones

```bash
tofu output
curl -I "$(tofu output -raw frontend_url)"
```

El navegador debe mostrar **Frontend creado con OpenTofu** en la IP del frontend. Si no responde de inmediato, espera a que termine el User Data; en Ubuntu:

```bash
sudo cloud-init status --wait
sudo systemctl status apache2 --no-pager
sudo tail -n 50 /var/log/cloud-init-output.log
```

En **AWS > EC2 > Instancias** verifica:

- Frontend: en la subred publica, con IPv4 publica.
- Backend: en la subred privada, sin IPv4 publica.
- Ambas instancias en la VPC `examen-tofu-vpc`.
- Los grupos permiten solo los puertos y origenes previstos.

Se puede consultar la conectividad interna mas adelante con SSH de salto/Session Manager segun los permisos del laboratorio. **Abrir TCP 3306 en el security group no instala MySQL**; la base de datos se preparara en un bloque posterior.

## Notas de red importantes

- **No hay NAT Gateway** en `01-redes`. El backend puede comunicarse con otros recursos de la VPC, pero **no puede descargar paquetes desde Internet**. No hemos incluido instalacion de MySQL por User Data en el backend precisamente para evitar un fallo silencioso.
- El acceso HTTP se restringe a `web_cidr` para las pruebas. No es un despliegue publico de produccion.
- Si faltan permisos de EC2/IAM, no cambies roles ni recursos compartidos del laboratorio: revisa el error con el docente.
- Este proyecto lee el `terraform.tfstate` local del bloque de redes: no lo subas a GitHub ni lo compartas, puede contener datos sensibles. No destruyas `01-redes` mientras estas instancias dependan de su VPC/subredes.
- Si cambias la AMI al ejecutar nuevamente `tofu apply`, OpenTofu podria proponer reemplazar instancias. Para fijar la imagen, guarda el ID de la primera ejecucion (`tofu output ubuntu_ami_id`) en `ami_id` del archivo de variables.

## Limpieza (solo recursos de este bloque)

```bash
# En AWS/02-ec2
tofu plan -destroy
tofu destroy
```

**No destruye `01-redes`.** Si tambien quieres limpiar la red, destruye despues el proyecto `01-redes` desde su carpeta y solo si no existe ninguna otra dependencia.
