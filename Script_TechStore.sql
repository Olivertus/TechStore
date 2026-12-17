/* =====================================================================
   TALLER PRÁCTICO TECHSTORE
   JOINs, subconsultas, índices y vistas en MySQL 8.0 o superior

   Este script se ejecuta de principio a fin. Puede ejecutarse varias
   veces porque la base de datos se elimina y se vuelve a crear.
   ===================================================================== */


/* =====================================================================
   PARTE A - DDL (definición de la estructura)
   ===================================================================== */

-- A1. Crear la base de datos techstore con juego de caracteres utf8mb4.
--     DROP ... IF EXISTS permite re-ejecutar el script sin errores.
DROP DATABASE IF EXISTS techstore;
CREATE DATABASE techstore CHARACTER SET utf8mb4;
USE techstore;

-- A2. Crear las cinco tablas.
--     El orden importa: primero las tablas a las que otras apuntan
--     (categoria y cliente), luego las que dependen de ellas.

-- categoria: id autoincremental y nombre obligatorio y único.
CREATE TABLE categoria (
  id     INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(50) NOT NULL UNIQUE
);

-- cliente: fecha_registro toma la fecha actual si no se indica otra.
CREATE TABLE cliente (
  id             INT PRIMARY KEY,
  nombre         VARCHAR(100) NOT NULL,
  email          VARCHAR(100) NOT NULL,
  ciudad         VARCHAR(50)  NOT NULL,
  fecha_registro DATE DEFAULT (CURRENT_DATE)
);

-- producto: precio con CHECK mayor que cero; id_categoria admite NULL.
--   ON DELETE SET NULL: si se borra la categoría, el producto queda sin categoría.
CREATE TABLE producto (
  id           INT PRIMARY KEY,
  nombre       VARCHAR(100) NOT NULL,
  descripcion  TEXT,
  precio       DECIMAL(10,2) NOT NULL CHECK (precio > 0),
  stock        INT DEFAULT 0,
  id_categoria INT NULL,
  CONSTRAINT fk_producto_categoria
    FOREIGN KEY (id_categoria) REFERENCES categoria(id)
    ON DELETE SET NULL
);

-- pedido: estado es un ENUM con PENDIENTE por defecto.
CREATE TABLE pedido (
  id         INT PRIMARY KEY,
  id_cliente INT NOT NULL,
  fecha      DATE,
  estado     ENUM('PENDIENTE','ENVIADO','ENTREGADO','CANCELADO') DEFAULT 'PENDIENTE',
  CONSTRAINT fk_pedido_cliente
    FOREIGN KEY (id_cliente) REFERENCES cliente(id)
);

-- detalle_pedido: tabla intermedia que resuelve la relación muchos a muchos
--   entre pedido y producto. La clave primaria es compuesta.
--   ON DELETE CASCADE: si se borra un pedido, sus detalles se borran también.
CREATE TABLE detalle_pedido (
  id_pedido       INT NOT NULL,
  id_producto     INT NOT NULL,
  cantidad        INT NOT NULL CHECK (cantidad > 0),
  precio_unitario DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (id_pedido, id_producto),
  CONSTRAINT fk_detalle_pedido
    FOREIGN KEY (id_pedido) REFERENCES pedido(id) ON DELETE CASCADE,
  CONSTRAINT fk_detalle_producto
    FOREIGN KEY (id_producto) REFERENCES producto(id)
);

-- A3. Agregar la columna telefono a cliente, opcional, después de email.
ALTER TABLE cliente
  ADD COLUMN telefono VARCHAR(20) NULL AFTER email;

-- A4. Índices.
-- Simple:  Las consultas filtran clientes por ciudad (WHERE ciudad = 'Bucaramanga').
--     Sin índice, MySQL revisa todas las filas de cliente. Con el índice,
--     localiza directamente las que coinciden. Es un índice simple porque
--     usa una sola columna.
CREATE INDEX idxclienteciudad ON cliente (ciudad);

-- Único: El email identifica a cada cliente, así que no pueden repetirse dos
--     correos. UNIQUE hace que el motor rechace duplicados, sin depender de
--     que la aplicación lo valide. Además, buscar un cliente por su email
--     también se beneficia del índice.
CREATE UNIQUE INDEX idxclienteemail ON cliente (email);

-- Compuesto: Combina dos columnas en un solo índice. El orden importa: la fecha va
--     primero porque es la columna que se consulta por rangos (BETWEEN, >=, <=).
--     Por la regla del prefijo izquierdo, este índice sirve para filtrar por
--     fecha, o por fecha y estado, pero no sirve para filtrar solo por estado.
--     Por eso es útil en reportes del tipo "pedidos entre dos fechas".
CREATE INDEX idxpedidofecha_estado ON pedido (fecha, estado);

-- Texto completo: Las descripciones son texto largo, y buscar una palabra con LIKE '%portátil%'
--     obliga a revisar cada fila completa. Un índice FULLTEXT guarda las palabras
--     y permite buscarlas con MATCH ... AGAINST. Ignora palabras muy comunes y
--     exige una longitud mínima, así que sirve para buscar términos concretos,
--     no frases exactas.
CREATE FULLTEXT INDEX idxproductodescripcion ON producto (descripcion);

-- A5. ¿Por qué no conviene crear un índice solo sobre pedido.estado?
--     La columna estado solo tiene cuatro valores posibles (PENDIENTE, ENVIADO,
--     ENTREGADO, CANCELADO). Cuando un valor se repite en muchísimas filas, el
--     índice deja de ser selectivo: MySQL casi siempre prefiere leer la tabla
--     completa porque el índice apunta a una gran parte de las filas de todas
--     formas. Además, cada índice ocupa espacio y ralentiza INSERT, UPDATE y
--     DELETE. Por eso es mejor un índice compuesto (fecha, estado), donde la
--     fecha sí tiene muchos valores distintos y reduce el rango de búsqueda.


/* =====================================================================
   PARTE B - DML (manipulación de datos)
   ===================================================================== */

-- B1. Inserción de datos. Los id se indican explícitamente para que
--     coincidan con el enunciado y con los resultados esperados.

INSERT INTO categoria (id, nombre) VALUES
  (1, 'Portátiles'),
  (2, 'Celulares'),
  (3, 'Accesorios'),
  (4, 'Drones');

INSERT INTO cliente (id, nombre, email, telefono, ciudad, fecha_registro) VALUES
  (1, 'Ana Gómez',    'ana@mail.com',    '3001112233', 'Bucaramanga', '2026-01-10'),
  (2, 'Luis Pérez',   'luis@mail.com',   '3104445566', 'Bogotá',      '2026-02-05'),
  (3, 'María Rojas',  'maria@mail.com',  NULL,         'Bucaramanga', '2026-03-12'),
  (4, 'Carlos Díaz',  'carlos@mail.com', '3157778899', 'Medellín',    '2026-04-20'),
  (5, 'Sofía Torres', 'sofia@mail.com',  NULL,         'Bogotá',      '2026-05-02');

-- Los precios se escriben sin separadores de miles (2.800.000 = 2800000).
INSERT INTO producto (id, nombre, descripcion, precio, stock, id_categoria) VALUES
  (1, 'Laptop Lenovo IdeaPad', 'Portátil liviano para estudiantes con 16GB RAM', 2800000, 10,  1),
  (2, 'MacBook Air M3',        'Portátil Apple ultradelgado con gran batería',   5900000,  5,  1),
  (3, 'Samsung Galaxy A55',    'Celular gama media con cámara de 50MP',         1600000, 20,  2),
  (4, 'iPhone 15',             'Celular Apple con cámara avanzada',             4200000,  8,  2),
  (5, 'Mouse inalámbrico',     'Mouse ergonómico inalámbrico recargable',         85000, 50,  3),
  (6, 'Teclado mecánico',      'Teclado mecánico RGB para programadores',        320000, 15,  3),
  (7, 'Cable HDMI 2m',         'Cable HDMI de alta velocidad 4K',                 25000, 100, NULL);

INSERT INTO pedido (id, id_cliente, fecha, estado) VALUES
  (1, 1, '2026-06-01', 'ENTREGADO'),
  (2, 2, '2026-06-03', 'ENTREGADO'),
  (3, 1, '2026-07-15', 'ENVIADO'),
  (4, 3, '2026-08-20', 'PENDIENTE'),
  (5, 4, '2026-09-10', 'CANCELADO'),
  (6, 2, '2026-10-05', 'PENDIENTE');

-- Detalle: un pedido puede tener varios productos (una fila por producto).
INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario) VALUES
  (1, 1, 1, 2800000),
  (1, 5, 2,   85000),
  (2, 3, 1, 1600000),
  (2, 7, 3,   25000),
  (3, 4, 1, 4200000),
  (4, 5, 1,   85000),
  (4, 7, 1,   25000),
  (5, 2, 1, 5900000),
  (6, 3, 2, 1600000),
  (6, 5, 1,   85000);

-- B2. El pedido 4 ya fue despachado: cambiar su estado a ENVIADO.
UPDATE pedido
SET estado = 'ENVIADO'
WHERE id = 4;

-- B3. UPDATE con subconsulta: descontar del stock de cada producto las
--     unidades vendidas en pedidos que NO estén cancelados.
--     COALESCE(..., 0) evita que el stock quede en NULL cuando un producto
--     nunca se ha vendido (la subconsulta devolvería NULL).
--     WHERE id > 0 usa la clave primaria; es necesario si Workbench tiene
--     activado el modo de actualizaciones seguras (safe update mode).
UPDATE producto
SET stock = stock - COALESCE((
      SELECT SUM(dp.cantidad)
      FROM detalle_pedido dp
      JOIN pedido p ON p.id = dp.id_pedido
      WHERE dp.id_producto = producto.id
        AND p.estado <> 'CANCELADO'
    ), 0)
WHERE id > 0;

-- B4. Insertar un cliente de prueba y eliminarlo usando su email.
--     El DELETE lleva WHERE y LIMIT 1 para borrar exactamente una fila.
INSERT INTO cliente (id, nombre, email, ciudad)
VALUES (6, 'Cliente Prueba', 'test@mail.com', 'Cali');

DELETE FROM cliente
WHERE email = 'test@mail.com'
LIMIT 1;


/* =====================================================================
   PARTE C - DQL (consultas)
   ===================================================================== */

-- ---------------------------------------------------------------------
-- JOINs
-- ---------------------------------------------------------------------

-- C1. INNER JOIN: producto con el nombre de su categoría y su precio.
--     Se usa INNER JOIN porque solo interesan los productos que SÍ tienen
--     categoría. El Cable HDMI tiene id_categoria NULL, y NULL no coincide
--     con ningún id de categoría. INNER JOIN solo devuelve las filas donde
--     existe correspondencia en AMBAS tablas (la intersección), por eso el
--     cable no aparece. Resultado esperado: 6 filas.
SELECT p.id,
       p.nombre  AS producto,
       c.nombre  AS categoria,
       p.precio
FROM producto p
INNER JOIN categoria c ON c.id = p.id_categoria;

-- C2. LEFT JOIN: todos los clientes con sus pedidos (id y fecha).
--     Se usa LEFT JOIN porque la tabla de la izquierda (cliente) debe mostrarse
--     completa, incluso si no tiene pedidos. Quien no tiene pedidos aparece con
--     NULL en id_pedido y fecha. Resultado esperado: 7 filas.
SELECT c.id,
       c.nombre AS cliente,
       p.id     AS id_pedido,
       p.fecha
FROM cliente c
LEFT JOIN pedido p ON p.id_cliente = c.id
ORDER BY c.id, p.fecha;

-- C3. LEFT JOIN + IS NULL: solo los clientes que nunca han hecho un pedido.
--     Tras el LEFT JOIN, los clientes sin pedidos tienen NULL en la columna
--     de pedido, así que filtrar por IS NULL los aísla.
--     Resultado esperado: Sofía Torres.
SELECT c.id,
       c.nombre AS cliente
FROM cliente c
LEFT JOIN pedido p ON p.id_cliente = c.id
WHERE p.id IS NULL;

-- C4. RIGHT JOIN: todas las categorías con sus productos, incluso las que
--     no tienen productos. La categoría va en el lado derecho para que sea
--     la tabla que se conserva completa. Drones aparece con producto NULL.
--     Resultado esperado: 7 filas.
SELECT c.nombre AS categoria,
       p.nombre AS producto,
       p.precio
FROM producto p
RIGHT JOIN categoria c ON c.id = p.id_categoria
ORDER BY c.id;

-- C5. FULL OUTER JOIN simulado con UNION.
--     MySQL no tiene FULL OUTER JOIN, así que se combinan un LEFT JOIN
--     (productos, con o sin categoría) y un RIGHT JOIN (categorías, con o sin
--     productos). UNION elimina las filas repetidas.
--     Resultado esperado: 8 filas (6 productos con categoría, Cable HDMI sin
--     categoría y Drones sin productos).
SELECT p.nombre AS producto,
       c.nombre AS categoria
FROM producto p
LEFT JOIN categoria c ON c.id = p.id_categoria
UNION
SELECT p.nombre AS producto,
       c.nombre AS categoria
FROM producto p
RIGHT JOIN categoria c ON c.id = p.id_categoria;

-- C6. JOIN de 4 tablas: detalle de cada pedido con cliente, producto,
--     cantidad, precio unitario y subtotal.
--     Se usan INNER JOIN porque cada detalle debe tener pedido, cliente y
--     producto. detalle_pedido es la tabla intermedia que conecta pedido con
--     producto. Resultado esperado: 10 filas (una por cada línea de detalle).
SELECT p.id AS id_pedido,
       c.nombre AS cliente,
       pr.nombre AS producto,
       dp.cantidad,
       dp.precio_unitario,
       dp.cantidad * dp.precio_unitario AS subtotal
FROM pedido p
INNER JOIN cliente c         ON c.id = p.id_cliente
INNER JOIN detalle_pedido dp ON dp.id_pedido = p.id
INNER JOIN producto pr       ON pr.id = dp.id_producto
ORDER BY p.id, pr.id;

-- ---------------------------------------------------------------------
-- Subconsultas
-- ---------------------------------------------------------------------

-- C7. Subconsulta en WHERE: productos cuyo precio supera el precio promedio
--     de todo el catálogo. La subconsulta devuelve un único valor (escalar).
--     Se usa subconsulta en WHERE y no un JOIN porque solo hace falta comparar
--     cada precio con un número, sin unir tablas.
--     Resultado esperado: Laptop Lenovo IdeaPad, MacBook Air M3, iPhone 15.
SELECT nombre, precio
FROM producto
WHERE precio > (SELECT AVG(precio) FROM producto);

-- C8. Subconsulta con IN: clientes que han comprado al menos un producto
--     de la categoría Celulares. La subconsulta devuelve una lista de ids,
--     y IN verifica si el cliente está en esa lista. Se usa IN y no un JOIN
--     porque solo necesitamos saber si existe la compra, sin repetir filas.
--     Resultado esperado: Ana Gómez y Luis Pérez.
SELECT c.nombre AS cliente
FROM cliente c
WHERE c.id IN (
    SELECT p.id_cliente
    FROM pedido p
    JOIN detalle_pedido dp ON dp.id_pedido = p.id
    JOIN producto pr       ON pr.id = dp.id_producto
    JOIN categoria cat     ON cat.id = pr.id_categoria
    WHERE cat.nombre = 'Celulares'
);

-- C9. Subconsulta en FROM (tabla derivada): valor promedio de un pedido.
--     Primero se calcula el total de cada pedido en la tabla derivada t,
--     y luego se promedian esos totales. Se incluyen todos los pedidos.
--     Se usa tabla derivada porque hay dos niveles de agregación (suma por
--     pedido y promedio de esas sumas), y un solo AVG no puede hacerlo.
--     Resultado esperado: 3.023.333,33 (en el script: 3023333.33).
SELECT ROUND(AVG(t.total_pedido), 2) AS promedio_por_pedido
FROM (
    SELECT p.id,
           SUM(dp.cantidad * dp.precio_unitario) AS total_pedido
    FROM pedido p
    JOIN detalle_pedido dp ON dp.id_pedido = p.id
    GROUP BY p.id
) AS t;

-- C10. Subconsulta en SELECT: nombre de cada cliente y su número de pedidos.
--      La subconsulta se ejecuta para cada cliente. Si no tiene pedidos,
--      COUNT(*) devuelve 0 (no NULL), así que Sofía Torres aparece con 0.
SELECT c.nombre AS cliente,
       (SELECT COUNT(*)
        FROM pedido p
        WHERE p.id_cliente = c.id) AS num_pedidos
FROM cliente c
ORDER BY c.id;

-- C11. Subconsulta correlacionada: productos más caros que el promedio de
--      SU PROPIA categoría. La subconsulta usa p.id_categoria de la fila que
--      se está evaluando, por eso se ejecuta una vez por producto.
--      El Cable HDMI no tiene categoría, así que la comparación da NULL y
--      queda fuera.
--      Resultado esperado: MacBook Air M3, iPhone 15, Teclado mecánico.
SELECT p.nombre, p.precio
FROM producto p
WHERE p.precio > (
    SELECT AVG(p2.precio)
    FROM producto p2
    WHERE p2.id_categoria = p.id_categoria
);

-- C12. Subconsulta en HAVING: clientes cuyo total comprado supera el promedio
--      de compra por cliente. HAVING filtra después del GROUP BY, por eso
--      se usa para comparar sumas agregadas.
--      El promedio se calcula sobre los clientes que han comprado.
--      Los pedidos cancelados cuentan como compra en este ejercicio, por eso
--      Carlos aparece.
--      Resultado esperado: Ana Gómez, Luis Pérez y Carlos Díaz.
SELECT c.nombre AS cliente,
       SUM(dp.cantidad * dp.precio_unitario) AS total_comprado
FROM cliente c
JOIN pedido p         ON p.id_cliente = c.id
JOIN detalle_pedido dp ON dp.id_pedido = p.id
GROUP BY c.id, c.nombre
HAVING SUM(dp.cantidad * dp.precio_unitario) > (
    SELECT AVG(t.total)
    FROM (
        SELECT SUM(dp2.cantidad * dp2.precio_unitario) AS total
        FROM pedido p2
        JOIN detalle_pedido dp2 ON dp2.id_pedido = p2.id
        GROUP BY p2.id_cliente
    ) AS t
);

-- C13. JOIN + subconsulta: clientes que compraron el producto más barato
--      del catálogo. La subconsulta obtiene el precio mínimo y el JOIN
--      relaciona ese producto con los clientes que lo compraron.
--      Resultado esperado: Luis Pérez y María Rojas (Cable HDMI 2m).
SELECT DISTINCT c.nombre AS cliente,
                pr.nombre AS producto
FROM cliente c
JOIN pedido p          ON p.id_cliente = c.id
JOIN detalle_pedido dp ON dp.id_pedido = p.id
JOIN producto pr       ON pr.id = dp.id_producto
WHERE pr.precio = (SELECT MIN(precio) FROM producto);

-- ---------------------------------------------------------------------
-- Índices (EXPLAIN y MATCH ... AGAINST)
-- ---------------------------------------------------------------------

-- C14. EXPLAIN en una búsqueda de clientes de Bucaramanga.
--      Interpretación: Sin el índice, MySQL tendría que recorrer
--      las cinco filas de la tabla cliente para encontrar las de 
--      Bucaramanga. Con idxclienteciudad, el optimizador usa el 
--      índice (columna key) para ir directo a los registros con 
--      ciudad igual a Bucaramanga, y por eso el tipo de acceso 
--      es ref y solo examina 2 filas.
EXPLAIN SELECT id, nombre, ciudad
FROM cliente
WHERE ciudad = 'Bucaramanga';

-- Misma consulta forzando el índice, para comprobar que existe y funciona.
EXPLAIN SELECT id, nombre, ciudad
FROM cliente FORCE INDEX (idxclienteciudad)
WHERE ciudad = 'Bucaramanga';

-- C15. EXPLAIN en una consulta de pedidos entre el 2026-06-01 y el 2026-07-31.
--      ¿Se usa el índice compuesto? Sí. La columna key muestra idxpedidofecha_estado
--      y type es range, porque BETWEEN busca un rango de valores en la columna fecha.
--      MySQL puede usarlo aunque la consulta no filtre por estado, porque fecha es
--      la primera columna del índice (prefijo de la izquierda).
--      Extra dice Using index: el SELECT pide solo id, fecha y estado, todas dentro
--      del índice, así que MySQL no necesita leer las filas de la tabla.
EXPLAIN SELECT id, fecha, estado
FROM pedido
WHERE fecha BETWEEN '2026-06-01' AND '2026-07-31';

-- C16. MATCH ... AGAINST: productos cuya descripción contiene "portátil".
--      Usa el índice FULLTEXT idxproductodescripcion. La búsqueda distingue
--      tildes: 'portatil' sin tilde no devuelve resultados, por eso la palabra
--      debe escribirse igual que en la descripción.
--      Resultado esperado: Laptop Lenovo IdeaPad y MacBook Air M3.
SELECT id, nombre, descripcion
FROM producto
WHERE MATCH(descripcion) AGAINST('portátil');

-- ---------------------------------------------------------------------
-- Vistas
-- ---------------------------------------------------------------------

-- C17. Vista de detalle de ventas: une pedido, cliente, producto, categoría,
--      cantidad y subtotal. LEFT JOIN con categoria para que los productos
--      sin categoría sigan apareciendo, con el texto "Sin categoría".
CREATE VIEW vista_detalle_ventas AS
SELECT p.id                                   AS id_pedido,
       p.fecha,
       p.estado,
       c.id                                   AS id_cliente,
       c.nombre                               AS cliente,
       c.ciudad,
       pr.id                                  AS id_producto,
       pr.nombre                              AS producto,
       COALESCE(cat.nombre, 'Sin categoría')  AS categoria,
       dp.cantidad,
       dp.precio_unitario,
       dp.cantidad * dp.precio_unitario       AS subtotal
FROM pedido p
INNER JOIN cliente c         ON c.id = p.id_cliente
INNER JOIN detalle_pedido dp ON dp.id_pedido = p.id
INNER JOIN producto pr       ON pr.id = dp.id_producto
LEFT JOIN categoria cat      ON cat.id = pr.id_categoria;

-- C18. Vista pública de clientes: solo id, nombre y ciudad, sin email ni
--      teléfono. Ventaja de seguridad: quien consulte esta vista puede ver
--      quién compra y de dónde, pero no tiene acceso a los datos de contacto.
--      Se puede dar permiso sobre la vista sin dar permiso sobre la tabla cliente.
CREATE VIEW vista_clientes_publicos AS
SELECT id AS id_cliente,
       nombre,
       ciudad
FROM cliente;

-- C19. Vista de ventas por categoría, construida sobre vista_detalle_ventas.
--      Se excluyen los pedidos cancelados. La categoría "Sin categoría" también
--      aparece porque la vista C17 ya la reemplaza por ese texto.
--      Se construye sobre vista_detalle_ventas para reutilizar el JOIN ya
--      resuelto en C17 y no repetir las cuatro tablas.
CREATE VIEW vista_ventas_por_categoria AS
SELECT categoria,
       SUM(cantidad)  AS unidades_vendidas,
       SUM(subtotal)  AS total_vendido
FROM vista_detalle_ventas
WHERE estado <> 'CANCELADO'
GROUP BY categoria;

-- Consultar las tres vistas. Cada SELECT lee una vista como si fuera una tabla,
-- sin JOIN ni subconsulta, porque la lógica ya está dentro de la vista.

-- Vista pública de clientes (solo id, nombre y ciudad en este punto).
SELECT * FROM vista_clientes_publicos;

-- Vista de detalle: una fila por producto de cada pedido, con categoría y subtotal.
SELECT * FROM vista_detalle_ventas;

-- Vista de ventas agregadas por categoría (sin pedidos cancelados).
SELECT * FROM vista_ventas_por_categoria;

-- C20. Combinar vista_clientes_publicos con vista_detalle_ventas para mostrar
--      el total vendido a cada cliente.
--      LEFT JOIN desde los clientes para que aparezcan todos, incluso los que
--      no tienen ventas válidas. El filtro de cancelados va en el ON para que
--      no elimine a los clientes sin ventas válidas: se les muestra 0.
SELECT cp.id_cliente,
       cp.nombre,
       COALESCE(SUM(v.subtotal), 0) AS total_vendido
FROM vista_clientes_publicos cp
LEFT JOIN vista_detalle_ventas v
       ON v.id_cliente = cp.id_cliente
      AND v.estado <> 'CANCELADO'
GROUP BY cp.id_cliente, cp.nombre
ORDER BY total_vendido DESC;

-- C21. ALTER VIEW: añadir el teléfono a vista_clientes_publicos.
--      Si el teléfono es NULL se muestra "No registra".
--      Nota de diseño: al añadir el teléfono, la vista deja de ser totalmente
--      pública. Es lo que pide el ejercicio, pero en un caso real habría que
--      pensarlo bien antes de exponer datos de contacto.
ALTER VIEW vista_clientes_publicos AS
SELECT id AS id_cliente,
       nombre,
       ciudad,
       COALESCE(telefono, 'No registra') AS telefono
FROM cliente;

-- Comprobar que la vista ya muestra el teléfono ("No registra" si es NULL).
SELECT * FROM vista_clientes_publicos;

-- Listar las vistas existentes.
SHOW FULL TABLES WHERE Table_type = 'VIEW';

-- Eliminar la vista y el índice simple de ciudad.
DROP VIEW IF EXISTS vista_clientes_publicos;
DROP INDEX idxclienteciudad ON cliente;

-- Comprobación final: vistas que siguen existiendo.
SHOW FULL TABLES WHERE Table_type = 'VIEW';
