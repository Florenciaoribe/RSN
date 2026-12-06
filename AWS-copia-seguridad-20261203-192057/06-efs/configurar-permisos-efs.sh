#!/usr/bin/env bash
set -euo pipefail

ROL="${1:?Indica frontend o backend}"
if [[ "$ROL" != "frontend" && "$ROL" != "backend" ]]; then
  echo "ERROR: rol no valido: $ROL" >&2
  exit 1
fi

# El montaje debe estar completo antes de modificar contenido o permisos.
if ! mountpoint -q /mnt/efs; then
  echo "ERROR: /mnt/efs no es un sistema de archivos montado. No se modificara el disco local." >&2
  exit 1
fi

# La practica original utiliza /efs. Se mantiene el montaje existente en /mnt/efs.
if [[ -L /efs ]]; then
  if [[ "$(readlink -f /efs)" != "/mnt/efs" ]]; then
    echo "ERROR: /efs ya es un enlace a otro destino. No se modificara." >&2
    exit 1
  fi
elif [[ -e /efs ]]; then
  echo "ERROR: /efs ya existe y no es nuestro enlace. Revisalo antes de continuar." >&2
  exit 1
else
  ln -s /mnt/efs /efs
fi

asegurar_grupo() {
  local nombre="$1" gid="$2" existente_gid existente_nombre
  if getent group "$nombre" >/dev/null; then
    existente_gid="$(getent group "$nombre" | cut -d: -f3)"
    if [[ "$existente_gid" != "$gid" ]]; then
      echo "ERROR: grupo $nombre existe con GID $existente_gid; esperado $gid" >&2
      exit 1
    fi
  else
    existente_nombre="$(getent group "$gid" | cut -d: -f1 || true)"
    if [[ -n "$existente_nombre" ]]; then
      echo "ERROR: GID $gid ya pertenece a $existente_nombre" >&2
      exit 1
    fi
    groupadd -g "$gid" "$nombre"
  fi
}

asegurar_grupo equipo-efs 2000
asegurar_grupo administracion 2001
asegurar_grupo tecnico 2002

if [[ "$ROL" == "backend" ]]; then
  USUARIO=back
  GRUPO_DEPARTAMENTO=administracion
else
  USUARIO=front
  GRUPO_DEPARTAMENTO=tecnico
fi

if ! id "$USUARIO" >/dev/null 2>&1; then
  useradd -m -s /bin/bash "$USUARIO"
fi
usermod -aG "$GRUPO_DEPARTAMENTO",equipo-efs "$USUARIO"

# NFS guarda UID/GID numericos. Los grupos comparten GID en ambas EC2.
mkdir -p /mnt/efs/administracion /mnt/efs/tecnico \
         /mnt/efs/documentacion /mnt/efs/proyectos-compartidos
chown root:administracion /mnt/efs/administracion
chmod 2770 /mnt/efs/administracion
chown root:tecnico /mnt/efs/tecnico
chmod 2770 /mnt/efs/tecnico
chown root:root /mnt/efs/documentacion
chmod 755 /mnt/efs/documentacion
chown root:equipo-efs /mnt/efs/proyectos-compartidos
chmod 2775 /mnt/efs/proyectos-compartidos

# Verificaciones no destructivas y separadas por usuario real (sin sudo root para escribir).
if [[ "$ROL" == "backend" ]]; then
  sudo -u back bash -c 'touch /efs/administracion/prueba-back.txt'
  if sudo -u back bash -c 'touch /efs/tecnico/error-back.txt' 2>/dev/null; then
    echo "ERROR: back pudo escribir en tecnico" >&2
    exit 1
  fi
  sudo -u back bash -c 'test -r /efs/documentacion'
  if sudo -u back bash -c 'touch /efs/documentacion/error-back.txt' 2>/dev/null; then
    echo "ERROR: back pudo escribir en documentacion" >&2
    exit 1
  fi
else
  sudo -u front bash -c 'touch /efs/tecnico/prueba-front.txt'
  if sudo -u front bash -c 'touch /efs/administracion/error-front.txt' 2>/dev/null; then
    echo "ERROR: front pudo escribir en administracion" >&2
    exit 1
  fi
  sudo -u front bash -c 'test -r /efs/documentacion'
  if sudo -u front bash -c 'touch /efs/documentacion/error-front.txt' 2>/dev/null; then
    echo "ERROR: front pudo escribir en documentacion" >&2
    exit 1
  fi
  # El directorio tiene SGID; umask 0002 permite escritura del grupo en el archivo.
  sudo -u front bash -c 'umask 0002; printf "Fichero creado desde Front-server\n" > /efs/proyectos-compartidos/compartido.txt'
fi

echo "OK: configurados usuario $USUARIO y directorios compartidos en $ROL"
id "$USUARIO"
ls -ld /efs/{administracion,tecnico,documentacion,proyectos-compartidos}
