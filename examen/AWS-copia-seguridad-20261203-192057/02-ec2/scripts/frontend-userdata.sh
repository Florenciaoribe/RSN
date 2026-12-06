#!/bin/bash
set -euxo pipefail

# Ubuntu 24.04, subred publica con acceso a los repositorios.
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y apache2
systemctl enable --now apache2

cat > /var/www/html/index.html <<'HTML'
<!doctype html>
<html lang="es">
<head><meta charset="utf-8"><title>AWS EC2 con OpenTofu</title></head>
<body>
  <h1>Frontend creado con OpenTofu</h1>
  <p>Apache instalado automaticamente mediante User Data.</p>
  <p>Proyecto AWS/02-ec2: conectado a AWS/01-redes.</p>
</body>
</html>
HTML
