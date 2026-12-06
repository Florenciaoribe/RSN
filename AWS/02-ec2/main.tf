# Ubuntu Server 24.04 LTS oficial de Canonical, misma AMI para ambas EC2.
# Puede fijarse un ID concreto con var.ami_id para evitar actualizaciones inesperadas.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "frontend" {
  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = local.public_subnet_id
  associate_public_ip_address = true
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.frontend.id]
  user_data                   = file("${path.module}/scripts/frontend-userdata.sh")
  private_ip                  = var.frontend_private_ip
  root_block_device {
    volume_size = var.root_volume_gib
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, { Name = var.frontend_name })
}

resource "aws_instance" "backend" {
  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = local.private_subnet_id
  associate_public_ip_address = false
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.backend.id]
  private_ip                  = var.backend_private_ip
  # Todavia no instalamos MySQL: la subred privada no tiene salida NAT.
  # Lo automatizaremos cuando preparemos la fase de servicios/NAT.

  root_block_device {
    volume_size = var.root_volume_gib
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, { Name = var.backend_name })
}
