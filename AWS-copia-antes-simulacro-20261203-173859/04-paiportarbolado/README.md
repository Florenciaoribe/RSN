# Estadísticas para AWS/04-PaiportaArbolado

Parche **aditivo** para el proyecto 04 que ya funciona. No sustituir el proyecto completo.

El botón `Ver estadísticas` ya está en `index.php`; añadimos lo necesario para que funcione igual que en la práctica 0 de GitHub: página `grafica.php`, gráfico de barras con Chart.js, `js/dashboard.js` y API `api/arboles.php`. El gráfico muestra cantidad de árboles sanos, enfermos y talados usando los datos actuales de MySQL.

**Autenticación:** la práctica original exige iniciar sesión antes de acceder al dashboard. El parche mantiene esa protección también en el endpoint JSON.

## Instalación

1. Descomprimir el ZIP **dentro de `~/Baixades/examen/AWS/04-paiportarbolado`**, conservando los archivos y el estado de OpenTofu.
2. `tofu fmt && tofu validate && tofu plan`
3. Verificar que aparece únicamente `terraform_data.estadisticas` para crear, sin destruir ni reemplazar recursos existentes.
4. `tofu apply`
5. Abrir la URL de la aplicación y seleccionar **Ver estadísticas** tras iniciar sesión.

## Seguridad y alcance

- No altera `main.tf`, `index.php`, `crear.php`, `editar.php`, `eliminar.php`, `login.php`, `auth.php`, `config.php`, CSS, contraseñas ni datos MySQL.
- La API devuelve únicamente estados; los nombres de árboles e imágenes no se exponen desde el endpoint de estadísticas.
- El archivo JavaScript carga Chart.js mediante CDN: el navegador necesita acceso a Internet.
- Las rutas y nombres de las instancias se toman de `network.tf`, sin fijar direcciones IP.
- Si vuelves a aprovisionar `terraform_data.frontend`, esta instalación se conserva, ya que el script principal copia la aplicación sin borrar los archivos adicionales; si se sustituye la EC2, ejecuta `tofu apply` del proyecto 04 para reinstalar el dashboard.
