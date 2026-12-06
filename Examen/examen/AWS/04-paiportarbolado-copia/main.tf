# No crea ni sustituye EC2, redes o grupos de seguridad.
# 02-ec2 ya permite TCP/3306 al backend desde el SG frontend.
resource "random_password" "db" {
  length  = 28
  special = false
}

# Archivos generados por OpenTofu, no por el alumno.
# Contienen el secreto y NO deben subirse a GitHub ni compartir el tfstate.
resource "local_sensitive_file" "db_bootstrap" {
  filename        = "${path.module}/.paiporta-db-bootstrap.sh"
  file_permission = "0600"
  content = templatefile("${path.module}/scripts/db-bootstrap.sh.tftpl", {
    db_password         = random_password.db.result
    frontend_private_ip = local.frontend_private_ip
    backend_private_ip  = local.backend_private_ip
  })
}

resource "local_sensitive_file" "app_config" {
  filename        = "${path.module}/.paiporta-config.php"
  file_permission = "0600"
  content = templatefile("${path.module}/scripts/config.php.tftpl", {
    db_password = random_password.db.result
    db_host     = local.backend_private_ip
  })
}

resource "local_sensitive_file" "admin_seed" {
  filename        = "${path.module}/.paiporta-seed-admin.sh"
  file_permission = "0600"
  content = templatefile("${path.module}/scripts/seed-admin.sh.tftpl", {
    initial_password_b64 = base64encode(var.initial_admin_password)
  })
}

resource "terraform_data" "backend" {
  triggers_replace = [
    local.backend_instance_id,
    local.frontend_private_ip,
    local.backend_private_ip,
    filesha256(local.sql_file),
    filesha256("${path.module}/scripts/db-bootstrap.sh.tftpl"),
    sha256(local_sensitive_file.db_bootstrap.content)
  ]

  connection {
    type                = "ssh"
    host                = local.backend_private_ip
    user                = var.ssh_user
    private_key         = file(local.ssh_key_path)
    bastion_host        = local.frontend_public_ip
    bastion_user        = var.ssh_user
    bastion_private_key = file(local.ssh_key_path)
    timeout             = "5m"
  }

  provisioner "remote-exec" {
    inline = ["mkdir -p /tmp/paiporta-bootstrap"]
  }
  provisioner "file" {
    source      = local.sql_file
    destination = "/tmp/paiporta-bootstrap/schema.sql"
  }
  provisioner "file" {
    source      = local_sensitive_file.db_bootstrap.filename
    destination = "/tmp/paiporta-bootstrap/db-bootstrap.sh"
  }
  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/paiporta-bootstrap/db-bootstrap.sh",
      "rm -rf /tmp/paiporta-bootstrap"
    ]
  }
}

resource "terraform_data" "frontend" {
  depends_on = [terraform_data.backend]
  triggers_replace = [
    local.frontend_instance_id,
    local.backend_private_ip,
    local.app_fingerprint,
    filesha256("${path.module}/scripts/deploy-frontend.sh"),
    sha256(join("", [for f in sort(tolist(fileset("${path.module}/scripts/app-overrides", "**"))) : "${f}:${filesha256("${path.module}/scripts/app-overrides/${f}")}"])),
    sha256(local_sensitive_file.admin_seed.content),
    filesha256("${path.module}/scripts/create-admin.php")
  ]
  connection {
    type        = "ssh"
    host        = local.frontend_public_ip
    user        = var.ssh_user
    private_key = file(local.ssh_key_path)
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["mkdir -p /tmp/paiporta-app /tmp/paiporta-bootstrap /tmp/paiporta-overrides"]
  }
  provisioner "file" {
    source      = "${local.app_dir}/"
    destination = "/tmp/paiporta-app"
  }
  provisioner "file" {
    source      = "${path.module}/scripts/app-overrides/"
    destination = "/tmp/paiporta-overrides"
  }
  provisioner "file" {
    source      = "${path.module}/scripts/create-admin.php"
    destination = "/tmp/paiporta-bootstrap/create-admin.php"
  }
  provisioner "file" {
    source      = local_sensitive_file.admin_seed.filename
    destination = "/tmp/paiporta-bootstrap/seed-admin.sh"
  }
  provisioner "file" {
    source      = local_sensitive_file.app_config.filename
    destination = "/tmp/paiporta-bootstrap/config.php"
  }
  provisioner "file" {
    source      = "${path.module}/scripts/deploy-frontend.sh"
    destination = "/tmp/paiporta-bootstrap/deploy-frontend.sh"
  }
  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/paiporta-bootstrap/deploy-frontend.sh",
      "rm -rf /tmp/paiporta-app /tmp/paiporta-bootstrap /tmp/paiporta-overrides"
    ]
  }
}
