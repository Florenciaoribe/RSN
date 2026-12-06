variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "examen-compra-paiporta"
}

variable "clone_instance_type" {
  type    = string
  default = "t3.small"
}

variable "key_name" {
  type    = string
  default = "vockey"
}

variable "crear_clon" {
  description = "Crear la segunda EC2 desde la AMI (ademas de la propia AMI)."
  type        = bool
  default     = true
}
