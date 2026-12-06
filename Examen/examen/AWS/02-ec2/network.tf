# Lee los outputs de AWS/01-redes sin crear ni modificar esa infraestructura.
# Mantener ambas carpetas al mismo nivel y conservar el terraform.tfstate de 01-redes.
data "terraform_remote_state" "redes" {
  backend = "local"
  config = {
    path = "${path.module}/../01-redes/terraform.tfstate"
  }
}

locals {
  vpc_id            = data.terraform_remote_state.redes.outputs.vpc_id
  public_subnet_id  = data.terraform_remote_state.redes.outputs.public_subnet_id
  private_subnet_id = data.terraform_remote_state.redes.outputs.private_subnet_id
  tags = {
    Project = var.project_name
    Managed = "opentofu"
  }
}
