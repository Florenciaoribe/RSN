<?php
// Ejecucion exclusiva por PHP CLI durante tofu apply.
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
require '/var/www/html/paiportarbolado/config.php';
$pass = getenv('PAIPORTA_INITIAL_PASSWORD');
if ($pass === false || $pass === '') { fwrite(STDERR, "Falta clave inicial\n"); exit(1); }
$hash = password_hash($pass, PASSWORD_DEFAULT);
$user = 'flor';
// Actualizar tambien cuando ya exista el usuario.
$stmt = $conn->prepare('INSERT INTO users (username, password) VALUES (?, ?) ON DUPLICATE KEY UPDATE password = VALUES(password)');
$stmt->bind_param('ss', $user, $hash);
if (!$stmt->execute()) { fwrite(STDERR, "No se pudo guardar el usuario\n"); exit(1); }
// Validacion obligatoria para detectar errores antes de finalizar tofu apply.
$check = $conn->prepare('SELECT password FROM users WHERE username = ? LIMIT 1');
$check->bind_param('s', $user);
$check->execute();
$record = $check->get_result()->fetch_assoc();
if (!$record || !password_verify($pass, $record['password'])) {
    fwrite(STDERR, "FALLO: verificacion de usuario flor fallida.\n");
    exit(1);
}
fwrite(STDOUT, "OK: usuario flor creado y su contraseña verificada.\n");
