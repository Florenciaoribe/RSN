<?php
// Mismo acceso protegido que en la Prueba 0.
require_once __DIR__ . '/auth.php';
require_login();
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <title>Dashboard - PaiportArbolado</title>
    <link rel="stylesheet" href="css/style.css">
</head>
<body>
    <h1>Dashboard de estadísticas</h1>
    <a href="index.php">Volver al listado</a>
    <h2>Árboles por estado</h2>
    <div style="width: 850px; max-width: 95%; height: 500px; margin: 30px auto;">
        <canvas id="graficoEstados"></canvas>
    </div>
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <script src="js/dashboard.js"></script>
</body>
</html>
