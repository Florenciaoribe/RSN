# Segunda fase de la practica EFS: carpetas, usuarios, grupos y permisos.
# Los montajes ya estan configurados en main.tf.
# Backend primero: prepara los directorios compartidos.
resource "terraform_data" "permisos_backend" {
  triggers_replace = [
    data.terraform_remote_state.ec2.outputs.backend_instance_id,
    aws_efs_file_system.compartido.id,
    filesha256("${path.module}/configurar-permisos-efs.sh")
  ]

  depends_on = [terraform_data.montaje_backend]

  connection {
    type                = "ssh"
    host                = data.terraform_remote_state.ec2.outputs.backend_private_ip
    user                = "ubuntu"
    private_key         = file("${path.module}/${var.ssh_key_path}")
    bastion_host        = data.terraform_remote_state.ec2.outputs.frontend_public_ip
    bastion_user        = "ubuntu"
    bastion_private_key = file("${path.module}/${var.ssh_key_path}")
    timeout             = "15m"
  }

  provisioner "file" {
    source      = "${path.module}/configurar-permisos-efs.sh"
    destination = "/tmp/configurar-permisos-efs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/configurar-permisos-efs.sh backend"
    ]
  }
}

resource "terraform_data" "permisos_frontend" {
  triggers_replace = [
    data.terraform_remote_state.ec2.outputs.frontend_instance_id,
    aws_efs_file_system.compartido.id,
    filesha256("${path.module}/configurar-permisos-efs.sh")
  ]

  depends_on = [terraform_data.permisos_backend]

  connection {
    type        = "ssh"
    host        = data.terraform_remote_state.ec2.outputs.frontend_public_ip
    user        = "ubuntu"
    private_key = file("${path.module}/${var.ssh_key_path}")
    timeout     = "15m"
  }

  provisioner "file" {
    source      = "${path.module}/configurar-permisos-efs.sh"
    destination = "/tmp/configurar-permisos-efs.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo bash /tmp/configurar-permisos-efs.sh frontend"
    ]
  }
}
