# Instalacion sobre EC2 ya existentes, sin crear ni sustituir instancias.
# Los scripts se vuelven a ejecutar si cambia su hash o el ID de la instancia.
resource "terraform_data" "frontend_services" {
  triggers_replace = [
    local.frontend_instance_id,
    filesha256("${path.module}/scripts/instalar-frontend.sh")
  ]

  connection {
    type        = "ssh"
    host        = local.frontend_public_ip
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    timeout     = "5m"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/instalar-frontend.sh"
    destination = "/tmp/instalar-frontend.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/instalar-frontend.sh",
      "rm -f /tmp/instalar-frontend.sh"
    ]
  }
}

resource "terraform_data" "backend_services" {
  triggers_replace = [
    local.backend_instance_id,
    filesha256("${path.module}/scripts/instalar-backend.sh")
  ]

  connection {
    type                = "ssh"
    host                = local.backend_private_ip
    user                = var.ssh_user
    private_key         = file(var.ssh_private_key_path)
    bastion_host        = local.frontend_public_ip
    bastion_user        = var.ssh_user
    bastion_private_key = file(var.ssh_private_key_path)
    timeout             = "5m"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/instalar-backend.sh"
    destination = "/tmp/instalar-backend.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/instalar-backend.sh",
      "rm -f /tmp/instalar-backend.sh"
    ]
  }
}
