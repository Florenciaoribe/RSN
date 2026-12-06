<?php
require_once 'auth.php';
require_once 'config.php';
if (logged_in()) { header('Location: index.php'); exit; }
$error = '';
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_csrf();
    $usuario = trim((string)($_POST['usuario'] ?? ''));
    $clave = (string)($_POST['password'] ?? '');
    $stmt = $conn->prepare('SELECT id, username, password FROM users WHERE username = ? LIMIT 1');
    $stmt->bind_param('s', $usuario);
    $stmt->execute();
    $fila = $stmt->get_result()->fetch_assoc();
    if ($fila && password_verify($clave, $fila['password'])) {
        session_regenerate_id(true);
        $_SESSION['usuario_id'] = (int)$fila['id'];
        $_SESSION['usuario_nombre'] = $fila['username'];
        header('Location: index.php'); exit;
    }
    $error = 'Usuario o contrasena incorrectos';
}
?>
<!DOCTYPE html><html lang="es"><head><meta charset="UTF-8"><title>Iniciar sesión</title><link rel="stylesheet" href="css/style.css"></head>
<body><h1>Iniciar sesión</h1>
<?php if ($error): ?><p><?= htmlspecialchars($error) ?></p><?php endif; ?>
<form method="POST">
<input type="hidden" name="csrf" value="<?= htmlspecialchars(csrf_token()) ?>">
<label>Usuario:</label><input type="text" name="usuario" required autocomplete="username"><br>
<label>Contraseña:</label><input type="password" name="password" required autocomplete="current-password"><br>
<button type="submit">Entrar</button>
</form><a href="index.php">Volver a la lista</a></body></html>
