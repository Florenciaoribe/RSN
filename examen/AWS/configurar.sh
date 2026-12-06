
#!/bin/bash
set -e

echo "===== CONFIGURACION EXAMEN AWS ====="

read -rp "Nombre de la empresa: " EMPRESA
read -rp "Nombre de la base de datos: " BASE_DATOS
read -rp "Nombre de la web: " WEB

echo ""
echo "===== REDES ====="

read -rp "CIDR de la VPC: " VPC
read -rp "CIDR subred publica: " SUBRED_PUBLICA
read -rp "CIDR subred privada: " SUBRED_PRIVADA

echo ""
echo "===== SERVIDORES ====="

read -rp "Nombre EC2 frontend: " FRONTEND
read -rp "Nombre EC2 backend: " BACKEND
read -rp "Tipo de instancia [t3.micro]: " TIPO
TIPO=${TIPO:-t3.micro}
read -rp "IP privada frontend: " IP_FRONTEND
read -rp "IP privada backend: " IP_BACKEND


echo ""
echo "===== USUARIOS ====="

read -rp "Usuario web: " USUARIO_WEB
read -rsp "Contrasena web: " PASSWORD_WEB
echo ""

read -rp "Usuario administrador MySQL: " USUARIO_MYSQL
read -rsp "Contrasena MySQL: " PASSWORD_MYSQL
echo ""

read -rp "Usuario MySQL para PHP: " USUARIO_APP
read -rsp "Contrasena MySQL para PHP: " PASSWORD_APP
echo ""

echo ""
echo "===== SERVICIOS ====="

read -rp "Crear AMI (s/n): " AMI
read -rp "Configurar EFS (s/n): " EFS

# Guardamos las variables de forma segura para Bash.
umask 077

{
  printf 'EMPRESA=%q\n' "$EMPRESA"
  printf 'BASE_DATOS=%q\n' "$BASE_DATOS"
  printf 'WEB=%q\n' "$WEB"
  printf 'VPC=%q\n' "$VPC"
  printf 'SUBRED_PUBLICA=%q\n' "$SUBRED_PUBLICA"
  printf 'SUBRED_PRIVADA=%q\n' "$SUBRED_PRIVADA"
  printf 'FRONTEND=%q\n' "$FRONTEND"
  printf 'BACKEND=%q\n' "$BACKEND"
  printf 'TIPO=%q\n' "$TIPO"
  printf 'IP_FRONTEND=%q\n' "$IP_FRONTEND"
  printf 'IP_BACKEND=%q\n' "$IP_BACKEND"
  printf 'USUARIO_WEB=%q\n' "$USUARIO_WEB"
  printf 'PASSWORD_WEB=%q\n' "$PASSWORD_WEB"
  printf 'USUARIO_MYSQL=%q\n' "$USUARIO_MYSQL"
  printf 'PASSWORD_MYSQL=%q\n' "$PASSWORD_MYSQL"
  printf 'USUARIO_APP=%q\n' "$USUARIO_APP"
  printf 'PASSWORD_APP=%q\n' "$PASSWORD_APP"
  printf 'AMI=%q\n' "$AMI"
  printf 'EFS=%q\n' "$EFS"
} > configuracion.env

echo ""
echo "Configuracion guardada en configuracion.env"
echo "Ya puedes preparar el despliegue."
