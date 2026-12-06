variable "aws_region" {
  description = "Misma region que AWS/01-redes"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefijo de nombres y etiquetas"
  type        = string
  default     = "examen-tofu"
}

variable "instance_type" {
  description = "Tipo EC2 permitido en AWS Academy"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Nombre de un par de claves existente en AWS (no es la ruta del .pem)"
  type        = string
  default     = "vockey"
}



variable "root_volume_gib" {
  description = "Tamano del volumen raiz de cada Ubuntu en GiB"
  type        = number
  default     = 12
}

variable "ami_id" {
  description = "AMI oficial Ubuntu 24.04 opcional; vacio para encontrar la mas reciente"
  type        = string
  default     = ""
}

variable "frontend_name" {
  description = "Nombre del servidor frontend"
  type        = string
  default     = "examen-tofu-frontend"
}

variable "backend_name" {
  description = "Nombre del servidor backend"
  type        = string
  default     = "examen-tofu-backend"
}

variable "frontend_private_ip" {
  type = string
}

variable "backend_private_ip" {
  type = string
}
