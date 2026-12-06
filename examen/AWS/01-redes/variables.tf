variable "aws_region" {
  description = "Region AWS del laboratorio"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefijo para etiquetar los recursos creados"
  type        = string
  default     = "examen-tofu"
}

variable "vpc_cidr" {
  description = "Rango de direcciones de la VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR de la subred publica"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR de la subred privada"
  type        = string
  default     = "10.0.2.0/24"
}

variable "availability_zone" {
  description = "Zona de disponibilidad para ambas subredes"
  type        = string
  default     = "us-east-1a"
}
