output "url_aplicacion" {
  value = "http://${local.frontend_public_ip}/paiportarbolado/"
}
output "mysql_privada" {
  value = local.backend_private_ip
}
output "estado" {
  value = "Se han ejecutado los provisioners; abre la URL y comprueba la aplicacion."
}
