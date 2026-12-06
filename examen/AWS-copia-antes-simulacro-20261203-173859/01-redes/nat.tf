# IP pública para el NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "examen-tofu-nat-eip"
  }
}

# NAT Gateway en la subred pública
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name = "examen-tofu-nat"
  }
depends_on = [aws_internet_gateway.lab]
}

# Salida a Internet de la subred privada
resource "aws_route" "private_internet" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat.id
}
