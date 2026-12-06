# El proyecto WordPress existente es la fuente. No se recrea ni se administra desde aqui.
data "terraform_remote_state" "wordpress" {
  backend = "local"
  config = {
    path = "${path.module}/../05-wordpress/terraform.tfstate"
  }
}

data "aws_instance" "wordpress_original" {
  instance_id = data.terraform_remote_state.wordpress.outputs.instance_id
}

data "aws_subnet" "wordpress_publica" {
  id = data.aws_instance.wordpress_original.subnet_id
}

data "http" "mi_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  mi_ip_cidr = "${trimspace(data.http.mi_ip.response_body)}/32"
}

# Imagen EBS del servidor con Compra Paiporta ya instalado y configurado.
resource "aws_ami_from_instance" "compra_paiporta" {
  name                    = "${var.project_name}-ami"
  source_instance_id      = data.aws_instance.wordpress_original.id
  snapshot_without_reboot = false # Reboot breve de la EC2 original para mayor consistencia.

  tags = {
    Name    = "${var.project_name}-ami"
    Project = var.project_name
  }
}

# SG independiente para que el clon no dependa de la gestion del SG original.
resource "aws_security_group" "clon" {
  count       = var.crear_clon ? 1 : 0
  name_prefix = "${var.project_name}-clon-"
  description = "SSH y HTTP desde la IP actual para el clon Compra Paiporta"
  vpc_id      = data.aws_subnet.wordpress_publica.vpc_id

  ingress {
    description = "SSH desde mi IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.mi_ip_cidr]
  }
  ingress {
    description = "HTTP desde mi IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [local.mi_ip_cidr]
  }
  egress {
    description = "Acceso saliente para cloud-init y WordPress"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = {
    Name    = "${var.project_name}-clon-sg"
    Project = var.project_name
  }
}

resource "aws_instance" "clon" {
  count                       = var.crear_clon ? 1 : 0
  ami                         = aws_ami_from_instance.compra_paiporta.id
  instance_type               = var.clone_instance_type
  subnet_id                   = data.aws_instance.wordpress_original.subnet_id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.clon[0].id]
  key_name                    = var.key_name

  # WordPress copiado en la AMI contiene la URL del original. Adaptarla al arrancar.
  user_data                   = file("${path.module}/configurar-clon.sh")
  user_data_replace_on_change = false

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name    = "${var.project_name}-clon"
    Project = var.project_name
  }
}
