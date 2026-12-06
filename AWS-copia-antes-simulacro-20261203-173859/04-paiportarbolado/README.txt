PATCH EXCLUSIVO DEL LOGIN DEL PUNTO 04

1) No modifica index.php, CSS, JS, formularios, tablas de arboles, ni EC2.
2) Añade login-repair.tf y scripts/login-repair.php.tftpl al proyecto 04 existente.
3) En tofu apply crea/actualiza 'flor' con clave de laboratorio '1234' en la tabla 'users', usando password_hash().
4) Verifica en PHP que password_verify('1234', valor almacenado) es TRUE.
5) Espera: OK: usuario flor corregido. Longitud hash: 60 y contraseña verificada.
6) El archivo temporal .paiporta-login-repair.php contiene el secreto codificado, por tanto nunca subas state ni estos archivos temporales a GitHub.
7) Como la web usa HTTP, esta contraseña solo sirve para laboratorio.

INSTALAR: Extraer sobre ~/Baixades/examen/AWS/04-paiportarbolado/
         Ejecutar tofu init, tofu validate, tofu plan.
         El plan debe mostrar SOLO dos añadidos: local_sensitive_file.login_repair_script y terraform_data.login_repair.
         Confirmado eso, tofu apply.
