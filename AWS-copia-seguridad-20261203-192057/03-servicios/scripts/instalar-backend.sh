#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y mysql-server
systemctl enable --now mysql
# La base escucha solo en loopback en esta primera fase.
# Ajustaremos el bind-address a la IP PRIVADA y crearemos el usuario
# minimo permitido cuando integremos PaiportaArbolado.
mysqladmin ping
printf 'Backend preparado: MySQL en funcionamiento (solo local)\n'
