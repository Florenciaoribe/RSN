<?php
require_once 'config.php';
require_once 'auth.php';

// Consultar árboles
$sql = "SELECT * FROM arboles";
$result = $conn->query($sql);
?>

<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <title> PaiportaPájaros : Pájaros de Paiporta</title>
    <link rel="stylesheet" href="css/style.css">
</head>
<body>
    <h1>Gestión de Pájaros de Paiporta</h1>
    <a href="crear.php">Añadir nuevo Pájaro</a>
    <?php if (logged_in()): ?>
    <form method="post" action="logout.php" style="display:inline">
      <input type="hidden" name="csrf" value="<?= htmlspecialchars(csrf_token()) ?>">
      <button type="submit">Cerrar sesión</button>
    </form>
    <?php endif; ?>
    <a href="grafica.php">Ver estadísticas</a>
    <input type="text" id="buscar" placeholder="Buscar por especie o ubicación..." onkeyup="buscarArboles()">

    <table border="1">
        <tr>
            <th>ID</th>
            <th>Especie</th>
            <th>Ubicación</th>
            <th>Fecha Nacimiento</th>
            <th>Estado</th>
            <th>Imágenes</th>
            <th>Acciones</th>
        </tr>
            <?php while ($row = $result->fetch_assoc()): ?>
            <tr>
            <td><?= $row['id'] ?></td>
            <td><?= htmlspecialchars($row['especie']) ?></td>
            <td><?= htmlspecialchars($row['ubicacion']) ?></td>
            <td><?= $row['fecha_plantacion'] ?></td>
            <td><?= htmlspecialchars($row['estado']) ?></td>
            <td><?php if (!empty($row['imagenes']) && is_file(__DIR__ . '/' . $row['imagenes'])): ?>
              <img src="<?= htmlspecialchars($row['imagenes']) ?>" alt="Imagen del árbol" style="max-width:100px;max-height:90px;object-fit:cover">
              <?php else: ?>Sin imagen<?php endif; ?></td>
            <td>
            <a href="editar.php?id=<?= (int)$row['id'] ?>">Editar</a>
            <?php if (logged_in()): ?>
            <form method="post" action="eliminar.php" style="display:inline" onsubmit="return confirm('¿Eliminar este árbol?')">
              <input type="hidden" name="id" value="<?= (int)$row['id'] ?>">
              <input type="hidden" name="csrf" value="<?= htmlspecialchars(csrf_token()) ?>">
              <button type="submit" style="background:none;border:0;padding:0;color:#2196f3;cursor:pointer;font:inherit;text-decoration:underline">Eliminar</button>
            </form>
            <?php else: ?>
            <a href="login.php">Eliminar</a>
            <?php endif; ?>
            </td>
            </tr>
            <?php endwhile; ?>
    </table>

    <script src="js/script.js"></script>
    </body>
</html>
<?php $conn->close(); ?>
