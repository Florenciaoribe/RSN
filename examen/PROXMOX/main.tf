locals {
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
}

# Solo crea DOS contenedores nuevos. No modifica bridges ni contenedores existentes.
resource "proxmox_lxc" "backend" {
  target_node  = var.pve_node
  vmid         = var.backend_ctid
  hostname     = var.backend_hostname
  ostemplate   = var.container_template
  unprivileged = true
  features {
    nesting = true
  }
  start    = true
  onboot   = false
  cores    = var.backend_cores
  memory   = var.backend_memory
  swap     = var.backend_swap
  password = var.lxc_root_password

  ssh_public_keys = local.ssh_public_key
  rootfs {
    storage = var.storage
    size    = "${var.backend_disk}G"
  }
  network {
    name   = "eth0"
    bridge = var.backend_bridge
    ip     = var.backend_cidr
    gw     = var.backend_gateway
  }
}

resource "proxmox_lxc" "frontend" {
  target_node  = var.pve_node
  vmid         = var.frontend_ctid
  hostname     = var.frontend_hostname
  ostemplate   = var.container_template
  unprivileged = true
  features {
    nesting = true
  }
  start           = true
  onboot          = false
  cores           = var.frontend_cores
  memory          = var.frontend_memory
  swap            = var.frontend_swap
  password        = var.lxc_root_password
  ssh_public_keys = local.ssh_public_key
  rootfs {
    storage = var.storage
    size    = "${var.frontend_disk}G"
  }
  network {
    name   = "eth0"
    bridge = var.frontend_bridge
    ip     = var.frontend_cidr
    gw     = var.frontend_gateway
  }
}
