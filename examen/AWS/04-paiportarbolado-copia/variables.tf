variable "ssh_private_key_path" {
  description = "Ruta a la clave privada SSH. Por defecto, AWS/labsuser(1).pem"
  type        = string
  default     = ""
}
variable "ssh_user" {
  type    = string
  default = "ubuntu"
}
variable "app_source_dir" {
  description = "Ruta ORIGINAL de los PHP, CSS y JS en tu ordenador"
  type        = string
  default     = "~/Baixades/arbolespaiporta"
}
variable "sql_source_file" {
  description = "Ruta ORIGINAL del volcado SQL"
  type        = string
  default     = "~/Baixades/PaiportArbolado.sql"
}

variable "initial_admin_password" {
  description = "Contraseña inicial de flor (solo laboratorio). Cambiar fuera del laboratorio."
  type        = string
  sensitive   = true
  default     = "1234"
}
