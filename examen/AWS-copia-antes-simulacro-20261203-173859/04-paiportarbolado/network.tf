data "terraform_remote_state" "ec2" {
  backend = "local"
  config = {
    path = "${path.module}/../02-ec2/terraform.tfstate"
  }
}
locals {
  frontend_instance_id = data.terraform_remote_state.ec2.outputs.frontend_instance_id
  frontend_public_ip   = data.terraform_remote_state.ec2.outputs.frontend_public_ip
  frontend_private_ip  = data.terraform_remote_state.ec2.outputs.frontend_private_ip
  backend_instance_id  = data.terraform_remote_state.ec2.outputs.backend_instance_id
  backend_private_ip   = data.terraform_remote_state.ec2.outputs.backend_private_ip
  ssh_key_path         = var.ssh_private_key_path != "" ? pathexpand(var.ssh_private_key_path) : abspath("${path.module}/../labsuser(1).pem")
  app_dir              = pathexpand(var.app_source_dir)
  sql_file             = pathexpand(var.sql_source_file)
  app_files            = sort(tolist(fileset(local.app_dir, "**")))
  app_fingerprint      = sha256(join("", [for f in local.app_files : "${f}:${filesha256("${local.app_dir}/${f}")};"]))
}
