output "vpc_id" {
  description = "ID de la VPC creada"
  value       = aws_vpc.lab.id
}

output "public_subnet_id" {
  description = "ID de la subred publica"
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID de la subred privada"
  value       = aws_subnet.private.id
}

output "internet_gateway_id" {
  value = aws_internet_gateway.lab.id
}

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "private_route_table_id" {
  value = aws_route_table.private.id
}
