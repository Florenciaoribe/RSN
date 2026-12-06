# Conserva AWS/01-redes y AWS/02-ec2. Este proyecto solo configura sus EC2.
data "terraform_remote_state" "ec2" {
  backend = "local"
  config = {
    path = "${path.module}/../02-ec2/terraform.tfstate"
  }
}

locals {
  frontend_instance_id = data.terraform_remote_state.ec2.outputs.frontend_instance_id
  frontend_public_ip   = data.terraform_remote_state.ec2.outputs.frontend_public_ip
  backend_instance_id  = data.terraform_remote_state.ec2.outputs.backend_instance_id
  backend_private_ip   = data.terraform_remote_state.ec2.outputs.backend_private_ip
}
