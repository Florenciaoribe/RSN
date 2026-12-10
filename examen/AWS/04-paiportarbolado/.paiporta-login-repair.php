<?php
// Solo se ejecuta por CLI durante tofu apply.
if (PHP_SAPI !== 'cli') { exit(1); }
mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
$webPath = base64_decode('Zmxvb3JpdGVq', true);
if ($webPath === false || !preg_match('/^[a-zA-Z0-9][a-zA-Z0-9-]*$/', $webPath)) {
    exit(1);
}
require "/var/www/html/$webPath/config.php";

$password = base64_decode('MQ==', true);
if ($password === false || $password === '') {
    fwrite(STDERR, "ERROR: falta contraseña inicial\n");
    exit(1);
}

// La tabla users ya la crea el script de backend con privilegios root.
// NO intentar CREATE desde paiporta_app: solo tiene SELECT, INSERT, UPDATE, DELETE.
$check = $conn->query("SHOW TABLES LIKE 'users'");
if ($check->num_rows !== 1) {
    fwrite(STDERR, "ERROR: no existe users; revisar aprovisionamiento backend\n");
    exit(1);
}

$hash = password_hash($password, PASSWORD_DEFAULT);
if (!$hash) { throw new RuntimeException('Fallo generando hash'); }

$username = base64_decode('Zmxvcg==', true);
if ($username === false || $username === '') {
    exit(1);
}
$stmt = $conn->prepare('INSERT INTO users (username, password) VALUES (?, ?) ON DUPLICATE KEY UPDATE password = VALUES(password)');
$stmt->bind_param('ss', $username, $hash);
$stmt->execute();
$stmt = $conn->prepare('SELECT password FROM users WHERE username = ? LIMIT 1');
$stmt->bind_param('s', $username);
$stmt->execute();
$row = $stmt->get_result()->fetch_assoc();
if (!$row || !password_verify($password, $row['password'])) {
    fwrite(STDERR, "ERROR: falló la comprobación de contraseña\n");
    exit(1);
}


fwrite(STDOUT, "OK: usuario " . $username . ", password_verify correcto, hash de " . strlen($row['password']) . " caracteres.\n");


fwrite(STDOUT, "OK: usuario flor, password_verify correcto, hash de " . strlen($row['password']) . " caracteres.\n");
fwrite(STDOUT, "OK: usuario " . $username . ", password_verify correcto, hash de " . strlen($row['password']) . " caracteres.\n");
