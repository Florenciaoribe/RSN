# PaiportArbolado para Proxmox (base adaptada a AWS)

**Estado: preparado para configurar; NO validado contra tu Proxmox real.**

Este proyecto parte del ejemplo que enviaste (Telmate/proxmox) y reutiliza los archivos
PHP/CSS/JS de tu aplicación AWS, con login, crear, editar, eliminar, subir imágenes y estadísticas.
No se copian las IP, credenciales, claves SSH, ni SQL incompatible de la otra persona.

## Qué crea

- Dos LXC nuevos, en los CTID que indiques (`frontend` y `backend`), con puentes ya existentes.
- Usa la plantilla, nodo y almacenamiento **ya disponibles** en tu Proxmox.
- La red DMZ del frontend y LAN del backend se configuran con IP estática.
- Después del `apply`, **por SSH directo a los LXC**, instala MariaDB, Apache, PHP y la web.
- Crea una BD nueva con las mismas columnas del CRUD AWS, y un nuevo usuario admin con `password_hash`.
- No crea bridges ni configura MikroTik o DHCP. HTTPS sí se crea automáticamente con certificado autofirmado y nombre/IP elegidos en el configurador.

## Prerrequisitos

- OpenTofu, Python 3, PHP CLI, SSH, SCP, tar en Ubuntu (estación de trabajo).
- Acceso a API Proxmox con token de permisos suficientes para crear dos CT.
- Una clave pública y su clave privada SSH que permita entrar a root **por SSH en ambos LXC**.
- Bridges para DMZ/LAN ya creados y conectados al MikroTik, rutas y salida a Internet.
- Los CTID que indiques **no deben existir**. No reutilices IDs de prácticas antiguas.
- Plantilla LXC Ubuntu con servidor SSH activo y DNS funcional; si falta, el aprovisionamiento por SSH no arrancará.
- Espacio suficiente en el storage para dos discos de 10G.

## Orden de trabajo

1. `./configurar.sh` pide tus datos de Proxmox, bridges, IPs, SSH y API. No cambia nada remoto.
2. Revisa `examen.auto.tfvars.json`. El script valida que DMZ y LAN sean distintas.
3. `./desplegar.sh --plan` para comprobar los cambios propuestos. **No aplica.**
4. `./desplegar.sh` para confirmar la creación de los dos LXC. Ejecuta a continuación `aprovisionar.sh`.
5. Si la instalación de servicios falla por red o arranque, arregla el acceso y ejecuta `./aprovisionar.sh` (no destruyas los LXC).
6. **Solo para los LXC creados con este proyecto:** `./destruir.sh` muestra el plan y exige confirmación.

## Precauciones

- Este proyecto utiliza `PM_API_URL`, `PM_API_TOKEN_ID` y `PM_API_TOKEN_SECRET` por entorno, sin colocarlos en HCL.
- Los secretos de trabajo se guardan en `.local.env` y `.db-secret.env` con permisos 600. **Nunca subas esos archivos a GitHub**.
- No importes aquí ningún estado de Terraform/OpenTofu anterior. Evita mezclar estados.
- `configurar.sh` no modifica `vmbr0`, puentes, red física ni los LXC preexistentes.
- `./desplegar.sh` se detiene si el plan contiene una eliminación o sustitución.
- La BD del código AWS original tenía collation `utf8mb4_0900_ai_ci` (MySQL 8) y un usuario con hash inválido. Por eso se usa esquema MariaDB nuevo y se crea un login válido. Las 3 imágenes de ejemplo NO venían adjuntas, así que no se importan registros con rutas rotas.
- Certificado HTTPS autofirmado y Apache `:443` automáticos. En tu Ubuntu configura el nombre en `/etc/hosts` y permite TCP 443. El navegador mostrará un aviso hasta que confíes en el certificado. También sirve HTTP.
- La primera prueba requiere comprobar conectividad entre Ubuntu, MikroTik y ambos LXC, y permisos de token, antes de `apply`.
- El proveedor Telmate versión `3.0.2-rc10` es una versión *release candidate*; su compatibilidad con tu Proxmox habrá que verificarla.

## HTTPS automático (añadido)

`./configurar.sh` pregunta por el nombre HTTPS (ej. `arboles.examen.test`).
Durante `./aprovisionar.sh`, el frontend genera su propia clave privada y un certificado autofirmado de 365 días con SAN para ese nombre y la IP del LXC, habilita `mod_ssl` y un VirtualHost 443, valida Apache y comprueba HTTPS desde el contenedor. No necesitas firmar CSR ni copiar archivos manualmente.

Desde Ubuntu, después de desplegar y autorizar la red, comprueba: `curl -kI --resolve arboles.examen.test:443:IP_FRONTEND https://arboles.examen.test/` (sustituye ambos valores).

Este certificado cifra HTTPS pero NO aporta confianza automática del navegador. Si el examen exigiera certificado de una CA pública, necesitaríamos un dominio público y validación ACME apropiada, no solo `/etc/hosts`.
