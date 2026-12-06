data "http" "mi_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  mi_ip_cidr = "${trimspace(data.http.mi_ip.response_body)}/32"
}
