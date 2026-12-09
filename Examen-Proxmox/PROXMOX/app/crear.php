<?php
require_once 'config.php';
require_once 'auth.php';
require_login();

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_csrf();
    $especie = $conn->real_escape_string($_POST['especie']);
    $ubicacion = $conn->real_escape_string($_POST['ubicacion']);
    $fecha = $_POST['fecha_plantacion'];
    $usuario = $conn->real_escape_string($_POST['usuario']);

    try { $imagen = guardar_imagen($_FILES['imagen'] ?? null); }
    catch (RuntimeException $e) { http_response_code(400); exit(htmlspecialchars($e->getMessage())); }
    $stmt = $conn->prepare('INSERT INTO arboles (especie, ubicacion, fecha_plantacion, usuario_registro, imagenes) VALUES (?, ?, ?, ?, ?)');
    $stmt->bind_param('sssss', $_POST['especie'], $_POST['ubicacion'], $fecha, $_POST['usuario'], $imagen);

    if ($stmt->execute()) {
        registerAction("Tree added $especie in $ubicacion", $usuario);
        header("Location: index.php");
        exit();
    } else {
        borrar_imagen_local($imagen);
        http_response_code(500); echo "Error guardando el árbol";
    }
}
?>

<!DOCTYPE html>
<html lang="es">
	<head>
		<meta charset="UTF-8">
		<title>PaiportaPájaros: Añadir Pájaro</title>
		<link rel="stylesheet" href="css/style.css">
	</head>
<body>
	<h1>Añadir Nuevo Pájaro</h1>
	<form method="POST" enctype="multipart/form-data">
        <input type="hidden" name="csrf" value="<?= htmlspecialchars(csrf_token()) ?>">
		<label>Especie:</label>
		<input type="text" name="especie" required><br>

		<label>Ubicación:</label>
		<input type="text" name="ubicacion" required><br>

		<label>Fecha de nacimiento:</label>
		<input type="date" name="fecha_plantacion" required><br>

		<label>Usuario:</label>
		<input type="text" name="usuario" required><br>

		<label>Imágenes:</label>
		<input type="file" name="imagen" accept="image/jpeg,image/png,image/webp"><br>

		<button type="submit">Guardar</button>
	</form>
	<a href="index.php">Volver a la lista</a>
</body>
</html>
