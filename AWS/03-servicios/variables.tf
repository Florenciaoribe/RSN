variable "aws_region" {
  description = "Misma region utilizada en AWS/01-redes y AWS/02-ec2"
  type        = string
  default     = "us-east-1"
}

variable "ssh_private_key_path" {
  description = "Ruta ABSOLUTA a la clave privada correspondiente a vockey. En tfvars escribir parentesis normales. No subir la clave."
  type        = string
}

variable "ssh_user" {
  description = "Usuario SSH de Ubuntu oficial"
  type        = string
  default     = "ubuntu"
}
