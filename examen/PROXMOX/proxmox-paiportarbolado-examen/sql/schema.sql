-- Esquema compatible con MariaDB. No importa contraseñas ni datos antiguos de AWS.
CREATE TABLE IF NOT EXISTS arboles (
 id INT AUTO_INCREMENT PRIMARY KEY,
 especie VARCHAR(50) NOT NULL,
 ubicacion VARCHAR(100) NOT NULL,
 fecha_plantacion DATE DEFAULT NULL,
 estado ENUM('sano','enfermo','talado') DEFAULT 'sano',
 usuario_registro VARCHAR(50) DEFAULT NULL,
 imagenes VARCHAR(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
CREATE TABLE IF NOT EXISTS users (
 id INT AUTO_INCREMENT PRIMARY KEY,
 username VARCHAR(50) NOT NULL UNIQUE,
 password VARCHAR(255) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
