<?php
// La estadística requiere la misma sesión que la página original.
require_once __DIR__ . '/../auth.php';
if (!logged_in()) {
    http_response_code(401);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['error' => 'Inicia sesión para ver las estadísticas']);
    exit;
}
require_once __DIR__ . '/../config.php';
header('Content-Type: application/json; charset=utf-8');
// Solo devuelve el estado: no expone nombres, imágenes ni datos de usuarios.
$result = $conn->query('SELECT estado FROM arboles');
if (!$result) {
    http_response_code(500);
    echo json_encode(['error' => 'No se pudieron consultar los árboles']);
    exit;
}
$estados = [];
while ($row = $result->fetch_assoc()) {
    $estados[] = $row;
}
echo json_encode($estados, JSON_UNESCAPED_UNICODE);
$conn->close();
