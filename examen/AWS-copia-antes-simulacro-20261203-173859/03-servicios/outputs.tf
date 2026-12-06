output "frontend_public_ip" {
  value = local.frontend_public_ip
}

output "backend_private_ip" {
  value = local.backend_private_ip
}

output "frontend_web_url" {
  value = "http://${local.frontend_public_ip}"
}
