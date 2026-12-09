<?php
require_once 'config.php';
require_once 'auth.php';
require_login();

$id = filter_input(INPUT_GET, 'id', FILTER_VALIDATE_INT);
if (!$id) {
    header("Location: index.php");
    exit();
}

// Obtener datos del árbol
$stmt = $conn->prepare('SELECT * FROM arboles WHERE id = ?');
$stmt->bind_param('i', $id);
$stmt->execute();
$arbol = $stmt->get_result()->fetch_assoc();
if (!$arbol) { http_response_code(404); exit('Árbol no encontrado'); }

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_csrf();
    $especie = $conn->real_escape_string($_POST['especie']);
    $ubicacion = $conn->real_escape_string($_POST['ubicacion']);
    $fecha = $_POST['fecha_plantacion'];
    $estado = $conn->real_escape_string($_POST['estado']);
    $usuario = $conn->real_escape_string($_POST['usuario']);

    try { $nuevaImagen = guardar_imagen($_FILES['imagen'] ?? null); }
    catch (RuntimeException $e) { http_response_code(400); exit(htmlspecialchars($e->getMessage())); }
    $imagen = $nuevaImagen ?? $arbol['imagenes'];
    $stmt = $conn->prepare('UPDATE arboles SET especie=?, ubicacion=?, fecha_plantacion=?, estado=?, imagenes=? WHERE id=?');
    $stmt->bind_param('sssssi', $_POST['especie'], $_POST['ubicacion'], $fecha, $estado, $imagen, $id);
    if ($stmt->execute()) {
        if ($nuevaImagen) { borrar_imagen_local($arbol['imagenes']); }
        registerAction("Tree Updated: ID $id", $_SESSION['usuario_nombre']);
        header("Location: index.php");
        exit();
    } else {
        borrar_imagen_local($nuevaImagen);
        http_response_code(500); echo "Error guardando el árbol";
    }
}
?>

<!DOCTYPE html>
<html lang="es">
    <head>
    <meta charset="UTF-8">
    <title>PaiportaPájaro : Editar Pájaro</title>
    <link rel="stylesheet" href="css/style.css">
</head>
<body>
    <h1>Editar Pájaro</h1>
    <form method="POST" enctype="multipart/form-data">
        <input type="hidden" name="csrf" value="<?= htmlspecialchars(csrf_token()) ?>">
        <input type="hidden" name="id" value="<?= $arbol['id'] ?>">

        <label>Especie:</label>
        <input type="text" name="especie" value="<?= htmlspecialchars($arbol['especie']) ?>" required><br>

        <label>Ubicación:</label>
        <input type="text" name="ubicacion" value="<?= htmlspecialchars($arbol['ubicacion']) ?>" required><br>

        <label>Fecha de nacimiento:</label>
        <input type="date" name="fecha_plantacion" value="<?= $arbol['fecha_plantacion'] ?>" required><br>

        <label>Estado:</label>
        <select name="estado" required>
        <option value="sano" <?= $arbol['estado'] === 'sano' ? 'selected' : '' ?>>Sano</option>
        <option value="enfermo" <?= $arbol['estado'] === 'enfermo' ? 'selected' : '' ?>>Enfermo</option>
        <option value="talado" <?= $arbol['estado'] === 'talado' ? 'selected' : '' ?>>Talado</option>
        </select><br>

        <label>Usuario:</label>
        <input type="text" name="usuario" value="<?= htmlspecialchars($arbol['usuario_registro']) ?>" required><br>

        <label>Imágenes:</label>
        <?php if (!empty($arbol['imagenes'])): ?>
        <img src="<?= htmlspecialchars($arbol['imagenes']) ?>" alt="Imagen del árbol" style="max-width:100px;max-height:90px;object-fit:cover"><br>
        <?php endif; ?>
        <input type="file" name="imagen" accept="image/jpeg,image/png,image/webp"><br>

        <button type="submit">Actualizar</button>
        </form>
    <a href="index.php">Volver a la lista</a>
</body>
</html>
