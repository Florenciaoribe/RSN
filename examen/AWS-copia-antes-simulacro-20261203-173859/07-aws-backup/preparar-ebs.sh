#!/usr/bin/env bash
set -euo pipefail

VOLUME_ID="${1:?Indica el ID exacto del volumen EBS adicional}"
SERIAL="${VOLUME_ID//-/}"

# En instancias Nitro el volumen EBS aparece como NVMe; su nombre puede variar.
# Identificarlo por el numero de serie, NO por /dev/nvme1n1 fijo.
DISK=""
for intento in $(seq 1 30); do
  NAME="$(lsblk -dn -o NAME,SERIAL | awk -v s="$SERIAL" '$2 == s {print $1; exit}')"
  if [[ -n "$NAME" ]]; then
    DISK="/dev/$NAME"
    break
  fi
  sleep 2
done

if [[ -z "$DISK" || ! -b "$DISK" ]]; then
  echo "ERROR: no localizo el EBS $VOLUME_ID por numero de serie. No formateo nada." >&2
  exit 1
fi

echo "EBS adicional verificado: $VOLUME_ID -> $DISK"

# Abortamos si el dispositivo es el disco que contiene / o tiene particiones.
ROOT_SOURCE="$(findmnt -n -o SOURCE /)"
ROOT_DISK="$(lsblk -n -o PKNAME "$ROOT_SOURCE" 2>/dev/null | head -n1 || true)"
if [[ "$ROOT_SOURCE" == "$DISK" || ( -n "$ROOT_DISK" && "/dev/$ROOT_DISK" == "$DISK" ) ]]; then
  echo "ERROR: se ha detectado el disco raiz. No se toca." >&2
  exit 1
fi
if [[ "$(lsblk -n -o TYPE "$DISK" | tail -n +2 | wc -l)" -ne 0 ]]; then
  echo "ERROR: el disco contiene particiones. Revision manual necesaria." >&2
  exit 1
fi

FS_TYPE="$(blkid -o value -s TYPE "$DISK" 2>/dev/null || true)"
if [[ -z "$FS_TYPE" ]]; then
  echo "Volumen nuevo y vacio; creando sistema ext4."
  mkfs.ext4 -F "$DISK"
elif [[ "$FS_TYPE" != "ext4" ]]; then
  echo "ERROR: el volumen tiene un sistema de archivos $FS_TYPE; no se formatea." >&2
  exit 1
else
  echo "El volumen ya tiene ext4. Conservamos todos sus datos."
fi

UUID="$(blkid -o value -s UUID "$DISK")"
mkdir -p /mnt/datos
if ! grep -Eq "^UUID=${UUID}[[:space:]]" /etc/fstab; then
  printf 'UUID=%s /mnt/datos ext4 defaults,nofail 0 2\n' "$UUID" >> /etc/fstab
fi

mountpoint -q /mnt/datos || mount /mnt/datos

if [[ ! -e /mnt/datos/prueba-aws-backup.txt ]]; then
  echo 'Version al crear el backup' > /mnt/datos/prueba-aws-backup.txt
  sync
fi

echo "OK: volumen $VOLUME_ID preparado en /mnt/datos"
lsblk -f "$DISK"
