variable "pve_tls_insecure" {
  type    = bool
  default = false
}
variable "pve_node" { type = string }
variable "container_template" { type = string }
variable "storage" { type = string }
variable "ssh_public_key_path" { type = string }
variable "frontend_ctid" { type = number }
variable "backend_ctid" { type = number }
variable "frontend_hostname" { type = string }
variable "backend_hostname" { type = string }
variable "frontend_bridge" { type = string }
variable "backend_bridge" { type = string }
variable "frontend_cidr" { type = string }
variable "backend_cidr" { type = string }
variable "frontend_gateway" { type = string }
variable "backend_gateway" { type = string }
variable "web_dir" { type = string }
variable "ssl_name" {
  description = "Nombre DNS para el certificado HTTPS"
  type        = string
}




# Recursos del frontend
variable "frontend_cores" {
  type = number
}

variable "frontend_memory" {
  type = number
}

variable "frontend_swap" {
  type = number
}

variable "frontend_disk" {
  type = number
}

# Recursos del backend
variable "backend_cores" {
  type = number
}

variable "backend_memory" {
  type = number
}

variable "backend_swap" {
  type = number
}

variable "backend_disk" {
  type = number
}

# Contraseña root de los LXC
variable "lxc_root_password" {
  type      = string
  sensitive = true
}
