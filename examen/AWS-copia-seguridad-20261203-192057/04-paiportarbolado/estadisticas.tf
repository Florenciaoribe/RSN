# Complemento para AWS/04-paiportarbolado.
# NO modifica otros .tf, EC2, redes, la tabla ni las páginas existentes.
# Utiliza la conexión y los outputs que ya están definidos en network.tf.
resource "terraform_data" "estadisticas" {
  triggers_replace = [
    local.frontend_instance_id,
    filesha256("${path.module}/scripts/estadisticas/grafica.php"),
    filesha256("${path.module}/scripts/estadisticas/api/arboles.php"),
    filesha256("${path.module}/scripts/estadisticas/js/dashboard.js"),
  ]

  connection {
    type        = "ssh"
    host        = local.frontend_public_ip
    user        = var.ssh_user
    private_key = file(local.ssh_key_path)
    timeout     = "5m"
  }

  provisioner "remote-exec" {
    inline = [
      "mkdir -p /tmp/paiporta-estadisticas/api /tmp/paiporta-estadisticas/js",
    ]
  }

  provisioner "file" {
    source      = "${path.module}/scripts/estadisticas/grafica.php"
    destination = "/tmp/paiporta-estadisticas/grafica.php"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/estadisticas/api/arboles.php"
    destination = "/tmp/paiporta-estadisticas/api/arboles.php"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/estadisticas/js/dashboard.js"
    destination = "/tmp/paiporta-estadisticas/js/dashboard.js"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo install -d -m 0755 /var/www/html/paiportarbolado/api /var/www/html/paiportarbolado/js",
      "sudo install -m 0644 /tmp/paiporta-estadisticas/grafica.php /var/www/html/paiportarbolado/grafica.php",
      "sudo install -m 0644 /tmp/paiporta-estadisticas/api/arboles.php /var/www/html/paiportarbolado/api/arboles.php",
      "sudo install -m 0644 /tmp/paiporta-estadisticas/js/dashboard.js /var/www/html/paiportarbolado/js/dashboard.js",
      "php -l /var/www/html/paiportarbolado/grafica.php",
      "php -l /var/www/html/paiportarbolado/api/arboles.php",
      "rm -rf /tmp/paiporta-estadisticas",
      "echo 'OK: estadisticas instaladas; formulario, login y arboles conservados.'",
    ]
  }
}
