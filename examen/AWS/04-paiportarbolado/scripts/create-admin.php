
<?php

// Solo permite ejecutarlo desde terminal.
if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

// Datos recibidos desde el configurador.
$usuario = getenv('PAIPORTA_ADMIN_USERNAME');
$password = getenv('PAIPORTA_INITIAL_PASSWORD');
$rutaWeb = getenv('PAIPORTA_WEB_PATH');

if (!$usuario || !$password || !$rutaWeb) {
    fwrite(STDERR, "ERROR: faltan datos del usuario web.\n");
    exit(1);
}

// Validamos usuario y ruta.
if (
    !preg_match('/^[a-zA-Z][a-zA-Z0-9_]*$/', $usuario) ||
    !preg_match('/^[a-zA-Z0-9_-]+$/', $rutaWeb)
) {
    fwrite(STDERR, "ERROR: usuario o ruta no validos.\n");
    exit(1);
}

// Conectar a MySQL usando el config.php generado.
require "/var/www/html/$rutaWeb/config.php";

// Guardamos la contrasena cifrada mediante hash.
$hash = password_hash($password, PASSWORD_DEFAULT);

$stmt = $conn->prepare(
    'INSERT INTO users (username, password)
     VALUES (?, ?)
     ON DUPLICATE KEY UPDATE password = VALUES(password)'
);

$stmt->bind_param('ss', $usuario, $hash);

if (!$stmt->execute()) {
    fwrite(STDERR, "ERROR: no se pudo crear el usuario.\n");
    exit(1);
}

// Comprobar que la contrasena funciona.
$check = $conn->prepare(
    'SELECT password FROM users WHERE username = ? LIMIT 1'
);

$check->bind_param('s', $usuario);
$check->execute();

$registro = $check->get_result()->fetch_assoc();

if (!$registro || !password_verify($password, $registro['password'])) {
    fwrite(STDERR, "ERROR: verificacion del usuario fallida.\n");
    exit(1);
}

echo "OK: usuario web $usuario creado y verificado.\n";
