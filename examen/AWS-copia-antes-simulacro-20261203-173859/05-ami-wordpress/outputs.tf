output "id_ami" {
  value = aws_ami_from_instance.compra_paiporta.id
}

output "instancia_original" {
  value = data.aws_instance.wordpress_original.id
}

output "id_instancia_clon" {
  value = var.crear_clon ? aws_instance.clon[0].id : null
}

output "ip_publica_clon" {
  value = var.crear_clon ? aws_instance.clon[0].public_ip : null
}

output "url_compra_paiporta_clon" {
  value = var.crear_clon ? "http://${aws_instance.clon[0].public_ip}" : null
}

output "ip_autorizada" {
  value = local.mi_ip_cidr
}
