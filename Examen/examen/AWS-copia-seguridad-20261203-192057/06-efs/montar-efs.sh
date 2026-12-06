#!/usr/bin/env bash
set -euo pipefail

EFS_DNS="${1:?Indica DNS del EFS}"
ROL="${2:-servidor}"

export DEBIAN_FRONTEND=noninteractive
if ! dpkg -s nfs-common >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq nfs-common
fi

mkdir -p /mnt/efs
# Eliminar entradas anteriores de /mnt/efs
# para evitar que se siga utilizando el DNS antiguo.
sed -i '\|[[:space:]]/mnt/efs[[:space:]]|d' /etc/fstab
# Se anade una sola vez; sera util si las EC2 se reinician.
FSTAB_LINE="${EFS_DNS}:/ /mnt/efs nfs4 nfsvers=4.1,rsize=1048576,wsize=1048576,hard,timeo=600,retrans=2,noresvport,_netdev,nofail 0 0"
if ! grep -Fq "${EFS_DNS}:/ /mnt/efs " /etc/fstab; then
  printf '%s\n' "$FSTAB_LINE" >> /etc/fstab
fi

# Intentos por si el punto de montaje o DNS aun se esta propagando.
if ! mountpoint -q /mnt/efs; then
  for intento in $(seq 1 18); do
    if timeout 25 mount /mnt/efs; then
      break
    fi
    echo "${ROL}: EFS aun no disponible (intento ${intento}/18)."
    sleep 10
  done
fi

if ! mountpoint -q /mnt/efs; then
  echo "ERROR: no ha sido posible montar EFS en ${ROL}." >&2
  exit 1
fi

echo "OK: EFS montado en /mnt/efs (${ROL})"
df -hT /mnt/efs
