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

# Solo lee el estado de 02-ec2: no modifica el backend original.
data "terraform_remote_state" "ec2" {
  backend = "local"
  config = {
    path = "../02-ec2/terraform.tfstate"
  }
}

# Consulta el estado real de la instancia origen para reutilizar sus parametros.
data "aws_instance" "backend_original" {
  instance_id = data.terraform_remote_state.ec2.outputs.backend_instance_id
}

# Esta AMI se crea DESPUES de terminar 03-servicios y 04-paiportarbolado.
# AWS puede reiniciar brevemente la instancia origen para generar una imagen consistente.
resource "aws_ami_from_instance" "backend" {
  name                    = "examen-paiportarbolado-backend-ami"
  source_instance_id      = data.aws_instance.backend_original.id
  snapshot_without_reboot = false

  tags = {
    Name    = "examen-paiportarbolado-backend-ami"
    Project = "examen-tofu"
  }
}

# El clon comparte la VPC, subnet y SG con el backend original,
# pero usa su propia instancia y discos EBS.
resource "aws_instance" "backend_clon" {
  ami                         = aws_ami_from_instance.backend.id
  instance_type               = data.aws_instance.backend_original.instance_type
  subnet_id                   = data.aws_instance.backend_original.subnet_id
  vpc_security_group_ids      = [data.terraform_remote_state.ec2.outputs.backend_sg_id]
  key_name                    = data.aws_instance.backend_original.key_name
  associate_public_ip_address = false

  tags = {
    Name    = "examen-paiportarbolado-backend-clon"
    Project = "examen-tofu"
  }
}

output "ami_id" {
  value = aws_ami_from_instance.backend.id
}

output "backend_original_id" {
  value = data.aws_instance.backend_original.id
}

output "backend_original_ip_privada" {
  value = data.aws_instance.backend_original.private_ip
}

output "backend_clon_id" {
  value = aws_instance.backend_clon.id
}

output "backend_clon_ip_privada" {
  value = aws_instance.backend_clon.private_ip
}
