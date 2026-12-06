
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

variable "aws_region" {
  description = "Region de AWS Academy"
  type        = string
  default     = "us-east-1"
}

variable "ssh_key_path" {
  description = "Clave privada de las EC2, relativa a 06-efs"
  type        = string
  default     = "../labsuser(1).pem"
}

# Estados de nuestros proyectos anteriores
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

data "aws_subnet" "privada" {
  id = data.terraform_remote_state.redes.outputs.private_subnet_id
}

locals {
  # Un unico mount target por zona de disponibilidad.
  subredes_efs = merge(
    { privada = data.aws_subnet.privada.id },
    data.aws_subnet.publica.availability_zone != data.aws_subnet.privada.availability_zone ? {
      publica = data.aws_subnet.publica.id
    } : {}
  )

  # El frontend utiliza el target de su zona si es distinta.
  # Si ambas subredes estan en la misma AZ, usa el privado.
  clave_efs_frontend = (
    data.aws_subnet.publica.availability_zone ==
    data.aws_subnet.privada.availability_zone
  ) ? "privada" : "publica"

  efs_dns = "${aws_efs_file_system.compartido.id}.efs.${var.aws_region}.amazonaws.com"
}

# Crear EFS
resource "aws_efs_file_system" "compartido" {
  creation_token   = "examen-tofu-efs-compartido"
  encrypted        = true
  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  tags = {
    Name    = "examen-tofu-efs-compartido"
    Project = "examen-tofu-efs"
  }
}

# Grupo de seguridad del EFS
resource "aws_security_group" "efs" {
  name_prefix = "examen-tofu-efs-"
  description = "EFS: acceso NFS solo desde el frontend y el backend"
  vpc_id      = data.terraform_remote_state.redes.outputs.vpc_id

  tags = {
    Name    = "examen-tofu-efs-sg"
    Project = "examen-tofu-efs"
  }
}

# Permitir NFS desde frontend
resource "aws_vpc_security_group_ingress_rule" "nfs_frontend" {
  security_group_id            = aws_security_group.efs.id
  referenced_security_group_id = data.terraform_remote_state.ec2.outputs.frontend_sg_id

  description = "NFS desde frontend"
  ip_protocol = "tcp"
  from_port   = 2049
  to_port     = 2049
}

# Permitir NFS desde backend
resource "aws_vpc_security_group_ingress_rule" "nfs_backend" {
  security_group_id            = aws_security_group.efs.id
  referenced_security_group_id = data.terraform_remote_state.ec2.outputs.backend_sg_id

  description = "NFS desde backend"
  ip_protocol = "tcp"
  from_port   = 2049
  to_port     = 2049
}

# Crear puntos de montaje segun las zonas
resource "aws_efs_mount_target" "por_az" {
  for_each = local.subredes_efs

  file_system_id  = aws_efs_file_system.compartido.id
  subnet_id       = each.value
  security_groups = [aws_security_group.efs.id]

  depends_on = [
    aws_vpc_security_group_ingress_rule.nfs_frontend,
    aws_vpc_security_group_ingress_rule.nfs_backend
  ]
}

# Montar EFS automaticamente en frontend
resource "terraform_data" "montaje_frontend" {
  triggers_replace = [
    aws_efs_file_system.compartido.id,
    data.terraform_remote_state.ec2.outputs.frontend_instance_id,
    aws_efs_mount_target.por_az[local.clave_efs_frontend].ip_address,
    filesha256("${path.module}/montar-efs.sh")
  ]

  depends_on = [aws_efs_mount_target.por_az]

  connection {
    type        = "ssh"
    host        = data.terraform_remote_state.ec2.outputs.frontend_public_ip
    user        = "ubuntu"
    private_key = file("${path.module}/${var.ssh_key_path}")
    timeout     = "15m"
  }

  provisioner "file" {
    source      = "${path.module}/montar-efs.sh"
    destination = "/tmp/montar-efs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/montar-efs.sh '${aws_efs_mount_target.por_az[local.clave_efs_frontend].ip_address}' frontend",
      "sudo sh -c 'echo frontend-creo-este-archivo > /mnt/efs/prueba-efs.txt'",
      "mountpoint /mnt/efs"
    ]
  }
}

# Montar EFS automaticamente en backend
resource "terraform_data" "montaje_backend" {
  triggers_replace = [
    aws_efs_file_system.compartido.id,
    data.terraform_remote_state.ec2.outputs.backend_instance_id,
    aws_efs_mount_target.por_az["privada"].ip_address,
    filesha256("${path.module}/montar-efs.sh")
  ]

  depends_on = [terraform_data.montaje_frontend]

  connection {
    type                = "ssh"
    host                = data.terraform_remote_state.ec2.outputs.backend_private_ip
    user                = "ubuntu"
    private_key         = file("${path.module}/${var.ssh_key_path}")
    bastion_host        = data.terraform_remote_state.ec2.outputs.frontend_public_ip
    bastion_user        = "ubuntu"
    bastion_private_key = file("${path.module}/${var.ssh_key_path}")
    timeout             = "15m"
  }

  provisioner "file" {
    source      = "${path.module}/montar-efs.sh"
    destination = "/tmp/montar-efs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/montar-efs.sh '${aws_efs_mount_target.por_az["privada"].ip_address}' backend",
      "sudo cat /mnt/efs/prueba-efs.txt",
      "mountpoint /mnt/efs"
    ]
  }
}

output "efs_id" {
  value = aws_efs_file_system.compartido.id
}

output "efs_dns" {
  value = local.efs_dns
}

output "punto_montaje" {
  value = "/mnt/efs"
}

output "frontend_ip" {
  value = data.terraform_remote_state.ec2.outputs.frontend_public_ip
}

output "backend_ip_privada" {
  value = data.terraform_remote_state.ec2.outputs.backend_private_ip
}

output "zonas_efs" {
  value = keys(aws_efs_mount_target.por_az)
}
