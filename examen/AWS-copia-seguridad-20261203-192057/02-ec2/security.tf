# Frontend: SSH y HTTP solo desde la IPv4 autorizada (CIDR /32).
resource "aws_security_group" "frontend" {
  name_prefix = "${var.project_name}-frontend-"
  description = "Acceso HTTP y SSH restringido al laboratorio"
  vpc_id      = local.vpc_id

  ingress {
    description = "SSH desde la IP autorizada"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.mi_ip_cidr]
  }

  ingress {
    description = "HTTP desde la IP autorizada"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [local.mi_ip_cidr]
  }

  egress {
    description = "Permitir salida IPv4"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-frontend-sg" })
}

# Backend: sin IP publica y solo accesible desde el grupo del frontend.
resource "aws_security_group" "backend" {
  name_prefix = "${var.project_name}-backend-"
  description = "SSH y MySQL solo desde el frontend"
  vpc_id      = local.vpc_id

  ingress {
    description     = "SSH desde frontend (salto SSH autorizado)"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.frontend.id]
  }

  ingress {
    description     = "MySQL solo desde frontend"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.frontend.id]
  }

  egress {
    description = "Permitir salida IPv4 (requiere ruta NAT para Internet)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-backend-sg" })
}
