# Reparación localizada, sin modificar EC2 ni archivos de la interfaz.
resource "local_sensitive_file" "login_repair_script" {
  filename        = "${path.module}/.paiporta-login-repair.php"
  file_permission = "0600"
  content = templatefile("${path.module}/scripts/login-repair.php.tftpl", {
  password_b64 = base64encode(var.initial_admin_password)
  username_b64 = base64encode(var.web_username)
  web_path_b64 = base64encode(var.web_path)
}) 

}

resource "terraform_data" "login_repair" {
  depends_on = [terraform_data.frontend]
  triggers_replace = [
    local.frontend_instance_id,
    sha256(local_sensitive_file.login_repair_script.content)
  ]

  connection {
    type        = "ssh"
    host        = local.frontend_public_ip
    user        = var.ssh_user
    private_key = file(local.ssh_key_path)
    timeout     = "5m"
  }

  provisioner "file" {
    source      = local_sensitive_file.login_repair_script.filename
    destination = "/tmp/paiporta-login-repair.php"
  }

  provisioner "remote-exec" {
    inline = [
      "set -eu; sudo php /tmp/paiporta-login-repair.php; rm -f /tmp/paiporta-login-repair.php"
    ]
  }
}
