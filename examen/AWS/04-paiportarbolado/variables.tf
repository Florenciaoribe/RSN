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

# ==========================================
# DATOS RECIBIDOS DESDE configurar.sh
# ==========================================

variable "db_name" {
  description = "Nombre de la base de datos"
  type        = string
  default     = "PaiportArbolado"
}

variable "db_user" {
  description = "Usuario MySQL de la aplicacion PHP"
  type        = string
  default     = "paiporta_app"
}

variable "db_password" {
  description = "Contrasena MySQL de la aplicacion"
  type        = string
  sensitive   = true
  default     = ""
}

variable "mysql_admin_user" {
  description = "Usuario administrador de la base de datos"
  type        = string
  default     = "adminbd"
}

variable "mysql_admin_password" {
  description = "Contrasena del administrador MySQL"
  type        = string
  sensitive   = true
  default     = ""
}

variable "web_username" {
  description = "Usuario para iniciar sesion en la web"
  type        = string
  default     = "flor"
}

variable "web_path" {
  description = "Carpeta de la web dentro de /var/www/html"
  type        = string
  default     = "paiportarbolado"
}
