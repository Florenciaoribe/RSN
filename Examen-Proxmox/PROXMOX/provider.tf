# Credenciales mediante variables de entorno PM_API_URL, PM_API_TOKEN_ID y PM_API_TOKEN_SECRET.
provider "proxmox" {
  pm_tls_insecure = var.pve_tls_insecure
  pm_parallel     = 1
}
