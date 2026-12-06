output "vpc_id" {
  description = "VPC del proyecto 01-redes"
  value       = local.vpc_id
}

output "frontend_instance_id" {
  value = aws_instance.frontend.id
}

output "frontend_public_ip" {
  value = aws_instance.frontend.public_ip
}

output "frontend_private_ip" {
  value = aws_instance.frontend.private_ip
}

output "frontend_url" {
  value = "http://${aws_instance.frontend.public_ip}"
}

output "backend_instance_id" {
  value = aws_instance.backend.id
}

output "backend_private_ip" {
  value = aws_instance.backend.private_ip
}

output "backend_has_public_ip" {
  value = aws_instance.backend.public_ip != ""
}

output "frontend_sg_id" {
  value = aws_security_group.frontend.id
}

output "backend_sg_id" {
  value = aws_security_group.backend.id
}

output "ubuntu_ami_id" {
  value = var.ami_id != "" ? var.ami_id : data.aws_ami.ubuntu.id
}
