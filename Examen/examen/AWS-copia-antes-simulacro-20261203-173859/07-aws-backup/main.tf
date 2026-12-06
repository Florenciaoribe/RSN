
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ==========================================
# VARIABLES GENERALES
# ==========================================

variable "aws_region" {
  description = "Region del laboratorio"
  type        = string
  default     = "us-east-1"
}

variable "ssh_key_path" {
  description = "Clave privada relativa a 07-aws-backup"
  type        = string
  default     = "../labsuser(1).pem"
}

variable "backup_role_name" {
  description = "Rol existente de AWS Academy"
  type        = string
  default     = "LabRole"
}

# ==========================================
# VARIABLES CONFIGURABLES PARA EL EXAMEN
# ==========================================

variable "nombre_vault" {
  description = "Nombre del Backup Vault"
  type        = string
  default     = "examen-tofu-backup-vault"
}

variable "nombre_plan" {
  description = "Nombre del plan de AWS Backup"
  type        = string
  default     = "examen-tofu-ebs-prueba"
}

variable "ebs_size_gib" {
  description = "Tamano del volumen EBS adicional en GiB"
  type        = number
  default     = 2

  validation {
    condition     = var.ebs_size_gib >= 1 && var.ebs_size_gib <= 10
    error_message = "Usa un volumen entre 1 y 10 GiB para esta practica."
  }
}

variable "frecuencia_backup" {
  description = "Expresion cron de AWS Backup"
  type        = string
  default     = "cron(0 3 * * ? *)"
}

variable "retencion_dias" {
  description = "Dias de retencion de los backups"
  type        = number
  default     = 7

  validation {
    condition     = var.retencion_dias >= 1
    error_message = "La retencion debe ser de al menos 1 dia."
  }
}

# ==========================================
# SELECCION DE RECURSOS PARA AWS BACKUP
# ==========================================

variable "tipo_backup" {
  description = "Recurso que queremos proteger"
  type        = string
  default     = "ebs"

  validation {
    condition = contains([
      "ebs",
      "frontend",
      "backend",
      "ambas_ec2",
      "efs",
      "arn"
    ], var.tipo_backup)

    error_message = "Selecciona un tipo de backup valido."
  }
}

variable "efs_id" {
  description = "ID del EFS, solo necesario si elegimos EFS"
  type        = string
  default     = ""
}

variable "arn_manual" {
  description = "ARN del recurso elegido manualmente"
  type        = string
  default     = ""
}

# ==========================================
# ESTADOS DE LOS PROYECTOS ANTERIORES
# ==========================================

data "terraform_remote_state" "redes" {
  backend = "local"

  config = {
    path = "../01-redes/terraform.tfstate"
  }
}

data "terraform_remote_state" "ec2" {
  backend = "local"

  config = {
    path = "../02-ec2/terraform.tfstate"
  }
}

data "aws_subnet" "publica" {
  id = data.terraform_remote_state.redes.outputs.public_subnet_id
}

data "aws_caller_identity" "actual" {}

# ==========================================
# VARIABLES INTERNAS Y ARNS AUTOMATICOS
# ==========================================

locals {
  # Usamos el rol existente de AWS Academy.
  # No creamos ni modificamos roles IAM.
  backup_role_arn = "arn:aws:iam::${data.aws_caller_identity.actual.account_id}:role/${var.backup_role_name}"

  # ARN de la EC2 frontend
  frontend_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.actual.account_id}:instance/${data.terraform_remote_state.ec2.outputs.frontend_instance_id}"

  # ARN de la EC2 backend
  backend_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.actual.account_id}:instance/${data.terraform_remote_state.ec2.outputs.backend_instance_id}"

  # ARN del EFS, cuando se selecciona
  efs_arn = var.efs_id != "" ? "arn:aws:elasticfilesystem:${var.aws_region}:${data.aws_caller_identity.actual.account_id}:file-system/${var.efs_id}" : ""

  # Recursos disponibles para las copias
  recursos_backup = {
    ebs       = [aws_ebs_volume.prueba.arn]
    frontend  = [local.frontend_arn]
    backend   = [local.backend_arn]
    ambas_ec2 = [local.frontend_arn, local.backend_arn]
    efs       = [local.efs_arn]
    arn       = [var.arn_manual]
  }
}

# ==========================================
# VOLUMEN EBS ADICIONAL
# ==========================================

resource "aws_ebs_volume" "prueba" {
  availability_zone = data.aws_subnet.publica.availability_zone
  size              = var.ebs_size_gib
  type              = "gp3"
  encrypted         = true

  tags = {
    Name       = "examen-backup-ebs-prueba"
    Project    = "examen-tofu-aws-backup"
    Proteccion = "solo-volumen-temporal"
  }
}

# ==========================================
# CONEXION DEL VOLUMEN AL FRONTEND
# ==========================================

resource "aws_volume_attachment" "prueba_frontend" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.prueba.id
  instance_id = data.terraform_remote_state.ec2.outputs.frontend_instance_id

  stop_instance_before_detaching = false
}

# ==========================================
# PREPARACION DEL VOLUMEN EBS
# ==========================================

resource "terraform_data" "preparar_ebs" {
  triggers_replace = [
    aws_ebs_volume.prueba.id,
    data.terraform_remote_state.ec2.outputs.frontend_instance_id,
    filesha256("${path.module}/preparar-ebs.sh")
  ]

  depends_on = [
    aws_volume_attachment.prueba_frontend
  ]

  connection {
    type        = "ssh"
    host        = data.terraform_remote_state.ec2.outputs.frontend_public_ip
    user        = "ubuntu"
    private_key = file("${path.module}/${var.ssh_key_path}")
    timeout     = "15m"
  }

  provisioner "file" {
    source      = "${path.module}/preparar-ebs.sh"
    destination = "/tmp/preparar-ebs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/preparar-ebs.sh '${aws_ebs_volume.prueba.id}'",
      "sudo cat /mnt/datos/prueba-aws-backup.txt",
      "findmnt /mnt/datos"
    ]
  }
}

# ==========================================
# AWS BACKUP VAULT
# ==========================================

resource "aws_backup_vault" "laboratorio" {
  name = var.nombre_vault

  tags = {
    Project = "examen-tofu-aws-backup"
  }
}

# ==========================================
# PLAN DE BACKUP
# ==========================================

resource "aws_backup_plan" "ebs_prueba" {
  name = var.nombre_plan

  rule {
    rule_name         = "copia-diaria-ebs-prueba"
    target_vault_name = aws_backup_vault.laboratorio.name
    schedule          = var.frecuencia_backup

    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = var.retencion_dias
    }
  }

  tags = {
    Project = "examen-tofu-aws-backup"
  }
}

# ==========================================
# SELECCION DEL RECURSO QUE SE COPIARA
# ==========================================

resource "aws_backup_selection" "solo_ebs_prueba" {
  # Mantenemos el mismo nombre que el proyecto actual
  # para no cambiar innecesariamente la configuracion.
  name         = "solo-volumen-ebs-temporal"
  plan_id      = aws_backup_plan.ebs_prueba.id
  iam_role_arn = local.backup_role_arn

  # Elige el recurso segun tipo_backup
  resources = local.recursos_backup[var.tipo_backup]

  lifecycle {
    precondition {
      condition = (
        var.tipo_backup != "efs" ||
        can(regex("^fs-[0-9a-f]+$", var.efs_id))
      )
      error_message = "Para copiar EFS indica un ID valido (fs-...)."
    }

    precondition {
      condition = (
        var.tipo_backup != "arn" ||
        startswith(var.arn_manual, "arn:")
      )
      error_message = "Debes indicar un ARN valido."
    }
  }
}

# ==========================================
# OUTPUTS
# ==========================================

output "volumen_ebs_id" {
  value = aws_ebs_volume.prueba.id
}

output "volumen_ebs_arn" {
  value = aws_ebs_volume.prueba.arn
}

output "vault_name" {
  value = aws_backup_vault.laboratorio.name
}

output "backup_plan_id" {
  value = aws_backup_plan.ebs_prueba.id
}

output "backup_role_arn" {
  value = local.backup_role_arn
}

output "frontend_public_ip" {
  value = data.terraform_remote_state.ec2.outputs.frontend_public_ip
}

output "frontend_instance_id" {
  value = data.terraform_remote_state.ec2.outputs.frontend_instance_id
}

output "availability_zone" {
  value = aws_ebs_volume.prueba.availability_zone
}

output "tipo_backup" {
  value = var.tipo_backup
}

output "recursos_seleccionados_backup" {
  value = local.recursos_backup[var.tipo_backup]
}
