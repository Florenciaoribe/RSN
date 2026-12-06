<?php
// Proteccion de operaciones y formulario, manteniendo el estilo original.
if (session_status() !== PHP_SESSION_ACTIVE) {
    ini_set('session.use_strict_mode', '1');
    ini_set('session.cookie_httponly', '1');
    ini_set('session.cookie_samesite', 'Lax');
    session_start();
}
function logged_in(): bool { return isset($_SESSION['usuario_id']); }
function require_login(): void {
    if (!logged_in()) { header('Location: login.php'); exit; }
}
function csrf_token(): string {
    if (empty($_SESSION['csrf'])) { $_SESSION['csrf'] = bin2hex(random_bytes(32)); }
    return $_SESSION['csrf'];
}
function require_csrf(): void {
    if (!hash_equals(csrf_token(), (string)($_POST['csrf'] ?? ''))) {
        http_response_code(403); exit('Formulario no valido. Vuelve a cargar la pagina.');
    }
}
// Almacenar solo imagenes verificadas; ruta relativa dentro del sitio.
function guardar_imagen(?array $archivo): ?string {
    if (!$archivo || ($archivo['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) { return null; }
    if (($archivo['error'] ?? -1) !== UPLOAD_ERR_OK) { throw new RuntimeException('Error al subir imagen'); }
    if (($archivo['size'] ?? 0) > 5 * 1024 * 1024 || ($archivo['size'] ?? 0) === 0) {
        throw new RuntimeException('Imagen demasiado grande (maximo 5 MB)');
    }
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($archivo['tmp_name']);
    $ext = ['image/jpeg'=>'jpg', 'image/png'=>'png', 'image/webp'=>'webp'][$mime] ?? null;
    if (!$ext || @getimagesize($archivo['tmp_name']) === false) { throw new RuntimeException('Imagen no valida'); }
    $nombre = bin2hex(random_bytes(16)) . '.' . $ext;
    $destino = __DIR__ . '/uploads/' . $nombre;
    if (!move_uploaded_file($archivo['tmp_name'], $destino)) { throw new RuntimeException('No se pudo guardar la imagen'); }
    return 'uploads/' . $nombre;
}
function borrar_imagen_local(?string $ruta): void {
    if ($ruta && preg_match('~^uploads/[a-f0-9]{32}\\.(jpg|png|webp)$~', $ruta)) {
        @unlink(__DIR__ . '/' . $ruta);
    }
}
