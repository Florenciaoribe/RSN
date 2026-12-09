output "frontend_ip" { value = split("/", var.frontend_cidr)[0] }
output "backend_ip" { value = split("/", var.backend_cidr)[0] }
output "frontend_ctid" { value = proxmox_lxc.frontend.vmid }
output "backend_ctid" { value = proxmox_lxc.backend.vmid }
