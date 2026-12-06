<?php
require_once 'config.php';
require_once 'auth.php';
require_login();
if ($_SERVER['REQUEST_METHOD'] !== 'POST') { http_response_code(405); exit; }
require_csrf();
$id = filter_input(INPUT_POST, 'id', FILTER_VALIDATE_INT);
if (!$id) { http_response_code(400); exit('ID incorrecto'); }
$stmt = $conn->prepare('SELECT imagenes FROM arboles WHERE id=?');
$stmt->bind_param('i', $id);
$stmt->execute();
$arbol = $stmt->get_result()->fetch_assoc();
if (!$arbol) { http_response_code(404); exit('Árbol no encontrado'); }
$stmt = $conn->prepare('DELETE FROM arboles WHERE id=?');
$stmt->bind_param('i', $id);
if (!$stmt->execute()) { http_response_code(500); exit('No se pudo eliminar'); }
borrar_imagen_local($arbol['imagenes']);
registerAction("Tree Deleted: ID $id", $_SESSION['usuario_nombre']);
header('Location: index.php');
exit;
