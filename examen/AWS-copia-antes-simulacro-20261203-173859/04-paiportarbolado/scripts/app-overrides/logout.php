<?php
require_once 'auth.php';
if ($_SERVER['REQUEST_METHOD'] !== 'POST') { http_response_code(405); exit; }
require_csrf();
$_SESSION = [];
session_destroy();
header('Location: index.php');
exit;
