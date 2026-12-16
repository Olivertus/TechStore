# TechStore · Base de datos relacional en MySQL

> Taller práctico de diseño de bases de datos: estructura (DDL), datos (DML), consultas con JOINs y subconsultas (DQL), índices y vistas.

![MySQL](https://img.shields.io/badge/MySQL-8.0%2B-4479A1?logo=mysql&logoColor=white)
![SQL](https://img.shields.io/badge/SQL-DDL%20%7C%20DML%20%7C%20DQL-336791)

---

## Descripción

**TechStore** es una tienda que vende portátiles, celulares y accesorios en varias ciudades de Colombia. Este proyecto construye su base de datos relacional para responder preguntas de negocio como qué productos se venden más, qué clientes compran y cuáles no tienen movimiento, y cuál es el valor promedio de un pedido.

El archivo `Script_TechStore.sql` crea la base de datos completa, carga los datos, ejecuta las consultas del negocio y deja definidas las vistas de reporte.

---

## Modelo entidad-relación

```mermaid
erDiagram
    CATEGORIA ||--o{ PRODUCTO : clasifica
    CLIENTE ||--o{ PEDIDO : realiza
    PEDIDO ||--|{ DETALLE_PEDIDO : incluye
    PRODUCTO ||--o{ DETALLE_PEDIDO : aparece_en

    CATEGORIA {
        int id PK
        varchar nombre UK
    }
    CLIENTE {
        int id PK
        varchar nombre
        varchar email UK
        varchar telefono
        varchar ciudad
        date fecha_registro
    }
    PRODUCTO {
        int id PK
        varchar nombre
        text descripcion
        decimal precio
        int stock
        int id_categoria FK
    }
    PEDIDO {
        int id PK
        int id_cliente FK
        date fecha
        enum estado
    }
    DETALLE_PEDIDO {
        int id_pedido PK,FK
        int id_producto PK,FK
        int cantidad
        decimal precio_unitario
    }
```

`DETALLE_PEDIDO` resuelve la relación muchos a muchos entre pedidos y productos: un pedido tiene varios productos y un producto aparece en varios pedidos.

---

## Contenido del repositorio

```
techstore/
├── Script_TechStore.sql   # Script completo: DDL, DML, DQL, índices y vistas
└── README.md                    # Este documento
```

---

## Requisitos

| Componente | Versión |
|------------|---------|
| MySQL Server | 8.0.16 o superior |
| MySQL Workbench | 8.0 o superior (opcional) |

La versión 8.0.16 es necesaria porque desde ella MySQL aplica las restricciones `CHECK`. El valor por defecto `DEFAULT (CURRENT_DATE)` requiere 8.0.13 o superior.

---

## Ejecución

**Con MySQL Workbench:** abre el archivo con *File → Open SQL Script*, conéctate a tu servidor y ejecuta el script completo con `Ctrl + Shift + Enter`.

**Desde la línea de comandos:**

```bash
mysql -u root -p < Script_TechStore_final.sql
```

El script puede ejecutarse varias veces sin errores, porque al inicio elimina la base `techstore` si existe y la vuelve a crear.

> **Atención:** `DROP DATABASE IF EXISTS techstore` borra todos los datos de esa base. Úsalo solo en un entorno de práctica.

---

## Estructura del script

| Parte | Bloque | Descripción |
|-------|--------|-------------|
| **A. DDL** | A1 | Creación de la base de datos con `utf8mb4` |
| | A2 | Cinco tablas con claves, restricciones y valores por defecto |
| | A3 | `ALTER TABLE` para añadir `telefono` a `cliente` |
| | A4 | Índices simple, único, compuesto y de texto completo |
| | A5 | Justificación del diseño de índices sobre `estado` |
| **B. DML** | B1 | Inserción de categorías, clientes, productos, pedidos y detalles |
| | B2 | `UPDATE` del estado de un pedido |
| | B3 | `UPDATE` con subconsulta para descontar el stock |
| | B4 | `INSERT` y `DELETE` seguro de un cliente de prueba |
| **C. DQL** | C1–C6 | JOINs: `INNER`, `LEFT`, `LEFT` con `IS NULL`, `RIGHT`, `FULL OUTER` simulado con `UNION` y combinación de cuatro tablas |
| | C7–C13 | Subconsultas en `WHERE`, `IN`, `FROM`, `SELECT`, correlacionada, `HAVING` y combinada con `JOIN` |
| | C14–C16 | `EXPLAIN` sobre índices y búsqueda con `MATCH ... AGAINST` |
| | C17–C21 | Vistas: creación, consulta, combinación, `ALTER VIEW` y eliminación |

---

## Resultados esperados

| Consulta | Descripción | Resultado |
|----------|-------------|-----------|
| C1 | INNER JOIN producto–categoría | 6 filas (sin Cable HDMI) |
| C2 | LEFT JOIN clientes–pedidos | 7 filas |
| C3 | Clientes sin pedidos | Sofía Torres |
| C4 | RIGHT JOIN categorías | 7 filas (Drones con `NULL`) |
| C5 | FULL OUTER JOIN simulado | 8 filas |
| C7 | Productos sobre el precio promedio | Laptop Lenovo IdeaPad, MacBook Air M3, iPhone 15 |
| C8 | Clientes que compraron Celulares | Ana Gómez, Luis Pérez |
| C9 | Promedio por pedido | 3.023.333,33 |
| C11 | Productos sobre el promedio de su categoría | MacBook Air M3, iPhone 15, Teclado mecánico |
| C12 | Clientes sobre el promedio de compra | Ana Gómez, Luis Pérez, Carlos Díaz |
| C13 | Compradores del producto más barato | Luis Pérez, María Rojas (Cable HDMI 2m) |
| C19 | Ventas por categoría (sin cancelados) | Celulares 9.000.000 · Portátiles 2.800.000 · Accesorios 340.000 · Sin categoría 100.000 |

---

## Índices

| Nombre | Tabla (columnas) | Tipo | Uso |
|--------|------------------|------|-----|
| `idxclienteciudad` | `cliente (ciudad)` | Simple | Búsqueda de clientes por ciudad |
| `idxclienteemail` | `cliente (email)` | Único | Correos sin repetir |
| `idxpedidofecha_estado` | `pedido (fecha, estado)` | Compuesto | Reportes por rango de fechas y estado |
| `idxproductodescripcion` | `producto (descripcion)` | Texto completo | Búsqueda por palabras con `MATCH ... AGAINST` |

El índice `idxclienteciudad` se elimina al final del script, como lo pide el enunciado. Para ver su efecto con `EXPLAIN`, vuelve a crearlo antes de ejecutar las consultas de C14.

---

## Vistas

| Vista | Propósito |
|-------|-----------|
| `vista_detalle_ventas` | Une pedido, cliente, producto, categoría, cantidad y subtotal |
| `vista_ventas_por_categoria` | Unidades y total vendido por categoría, sin pedidos cancelados |

La vista `vista_clientes_publicos` se crea, se consulta, se modifica con `ALTER VIEW` y se elimina dentro del script, como parte del ejercicio.

---

## Notas de diseño

- **Pedidos cancelados.** En C12 cuentan como compra, porque así lo exige el resultado esperado. En C19 y C20 se excluyen, porque se trata de ventas válidas.
- **Modo de actualizaciones seguras.** Los `UPDATE` y `DELETE` incluyen condiciones sobre la clave primaria o un índice único, para funcionar en MySQL Workbench con ese modo activado.

---

## Autor

**Oliver Estivemsom Moreno Patiño** · [Campuslands] · 2026
