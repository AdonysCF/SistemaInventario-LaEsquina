-- La Esquina | Catálogo inicial de demostración para Microsoft SQL Server.
-- Cada ejecución reemplaza las siete tablas del sistema y elimina sus datos anteriores.
-- Ejecutar el archivo completo en SSMS. La cuenta inicial local es gerente / gerente123.

SET NOCOUNT ON;
GO

IF DB_ID(N'bd_la_esquina') IS NULL
BEGIN
    EXEC(N'CREATE DATABASE bd_la_esquina');
END;
GO

USE bd_la_esquina;
GO

IF DB_NAME() <> N'bd_la_esquina'
    THROW 50000, N'Ejecuta este script en bd_la_esquina.', 1;

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- El borrado y la creación se ejecutan en lotes separados dentro de la transacción.
    EXEC sys.sp_executesql N'
    IF OBJECT_ID(''dbo.detalle_movimiento'', ''U'') IS NOT NULL DROP TABLE dbo.detalle_movimiento;
    IF OBJECT_ID(''dbo.movimiento_inventario'', ''U'') IS NOT NULL DROP TABLE dbo.movimiento_inventario;
    IF OBJECT_ID(''dbo.detalle_venta'', ''U'') IS NOT NULL DROP TABLE dbo.detalle_venta;
    IF OBJECT_ID(''dbo.venta'', ''U'') IS NOT NULL DROP TABLE dbo.venta;
    IF OBJECT_ID(''dbo.producto'', ''U'') IS NOT NULL DROP TABLE dbo.producto;
    IF OBJECT_ID(''dbo.categoria'', ''U'') IS NOT NULL DROP TABLE dbo.categoria;
    IF OBJECT_ID(''dbo.usuario'', ''U'') IS NOT NULL DROP TABLE dbo.usuario;
    ';

    EXEC sys.sp_executesql N'
    -- TABLA 1: usuario 

    CREATE TABLE dbo.usuario (
        id_usuario INT IDENTITY(1,1) NOT NULL,
        username VARCHAR(50) NOT NULL,
        password_hash VARCHAR(255) NOT NULL,
        nombre_completo VARCHAR(120) NOT NULL,
        rol VARCHAR(20) NOT NULL,
        activo BIT NOT NULL CONSTRAINT df_usuario_activo DEFAULT (1),
        fecha_creacion DATETIME NOT NULL CONSTRAINT df_usuario_fecha DEFAULT (GETDATE()),
        CONSTRAINT pk_usuario PRIMARY KEY CLUSTERED (id_usuario),
        CONSTRAINT uq_usuario_username UNIQUE (username),
        CONSTRAINT chk_usuario_rol CHECK (rol IN (''CAJERO'', ''GERENTE''))
    );

    -- TABLA 2: categoria 

    CREATE TABLE dbo.categoria (
        id_categoria INT IDENTITY(1,1) NOT NULL,
        nombre VARCHAR(80) NOT NULL,
        descripcion VARCHAR(200) NULL,
        activo BIT NOT NULL CONSTRAINT df_categoria_activo DEFAULT (1),
        CONSTRAINT pk_categoria PRIMARY KEY CLUSTERED (id_categoria),
        CONSTRAINT uq_categoria_nombre UNIQUE (nombre)
    );

    -- TABLA 3: producto 

    CREATE TABLE dbo.producto (
        id_producto INT IDENTITY(1,1) NOT NULL,
        codigo_sku VARCHAR(30) NOT NULL,
        nombre VARCHAR(150) NOT NULL,
        id_categoria INT NOT NULL,
        precio_unitario DECIMAL(10, 2) NOT NULL,
        stock_actual INT NOT NULL CONSTRAINT df_producto_stock DEFAULT (0),
        stock_minimo INT NOT NULL CONSTRAINT df_producto_minimo DEFAULT (5),
        estado_alerta VARCHAR(30) NOT NULL CONSTRAINT df_producto_alerta DEFAULT (''DISPONIBLE''),
        ruta_imagen VARCHAR(255) NULL,
        activo BIT NOT NULL CONSTRAINT df_producto_activo DEFAULT (1),
        fecha_actualizacion DATETIME NOT NULL CONSTRAINT df_producto_fecha DEFAULT (GETDATE()),
        CONSTRAINT pk_producto PRIMARY KEY CLUSTERED (id_producto),
        CONSTRAINT uq_producto_sku UNIQUE (codigo_sku),
        CONSTRAINT fk_producto_categoria FOREIGN KEY (id_categoria)
            REFERENCES dbo.categoria (id_categoria) ON UPDATE CASCADE ON DELETE NO ACTION,
        CONSTRAINT chk_producto_precio CHECK (precio_unitario > 0),
        CONSTRAINT chk_producto_stock_no_negativo CHECK (stock_actual >= 0),
        CONSTRAINT chk_producto_stock_minimo CHECK (stock_minimo >= 0),
        CONSTRAINT chk_producto_estado_alerta CHECK (estado_alerta IN (''DISPONIBLE'', ''PROXIMO_A_AGOTARSE'', ''AGOTADO''))
    );

    CREATE NONCLUSTERED INDEX idx_producto_nombre ON dbo.producto (nombre);
    CREATE NONCLUSTERED INDEX idx_producto_categoria ON dbo.producto (id_categoria);
    CREATE NONCLUSTERED INDEX idx_producto_alerta ON dbo.producto (estado_alerta);

    -- TABLA 4: venta 

    CREATE TABLE dbo.venta (
        id_venta INT IDENTITY(1,1) NOT NULL,
        numero_ticket VARCHAR(25) NOT NULL,
        fecha_hora DATETIME NOT NULL CONSTRAINT df_venta_fecha DEFAULT (GETDATE()),
        total_venta DECIMAL(10, 2) NOT NULL,
        estado VARCHAR(20) NOT NULL CONSTRAINT df_venta_estado DEFAULT (''CONFIRMADA''),
        id_usuario INT NOT NULL,
        CONSTRAINT pk_venta PRIMARY KEY CLUSTERED (id_venta),
        CONSTRAINT uq_venta_ticket UNIQUE (numero_ticket),
        CONSTRAINT fk_venta_usuario FOREIGN KEY (id_usuario)
            REFERENCES dbo.usuario (id_usuario) ON UPDATE CASCADE ON DELETE NO ACTION,
        CONSTRAINT chk_venta_total CHECK (total_venta >= 0),
        CONSTRAINT chk_venta_estado CHECK (estado IN (''CONFIRMADA'', ''ANULADA''))
    );

    CREATE NONCLUSTERED INDEX idx_venta_fecha ON dbo.venta (fecha_hora);

    -- TABLA 5: detalle_venta

    CREATE TABLE dbo.detalle_venta (
        id_detalle_venta INT IDENTITY(1,1) NOT NULL,
        id_venta INT NOT NULL,
        id_producto INT NOT NULL,
        cantidad INT NOT NULL,
        precio_unitario DECIMAL(10, 2) NOT NULL,
        subtotal DECIMAL(10, 2) NOT NULL,
        CONSTRAINT pk_detalle_venta PRIMARY KEY CLUSTERED (id_detalle_venta),
        CONSTRAINT fk_detalle_venta_cabecera FOREIGN KEY (id_venta)
            REFERENCES dbo.venta (id_venta) ON UPDATE CASCADE ON DELETE CASCADE,
        CONSTRAINT fk_detalle_venta_producto FOREIGN KEY (id_producto)
            REFERENCES dbo.producto (id_producto) ON UPDATE CASCADE ON DELETE NO ACTION,
        CONSTRAINT chk_detalle_venta_cantidad CHECK (cantidad > 0),
        CONSTRAINT chk_detalle_venta_subtotal CHECK (subtotal >= 0)
    );

    -- TABLA 6: movimiento_inventario

    CREATE TABLE dbo.movimiento_inventario (
        id_movimiento INT IDENTITY(1,1) NOT NULL,
        codigo_movimiento VARCHAR(25) NOT NULL,
        tipo_movimiento VARCHAR(30) NOT NULL,
        documento_referencia VARCHAR(60) NOT NULL,
        fecha_hora DATETIME NOT NULL CONSTRAINT df_movimiento_fecha DEFAULT (GETDATE()),
        observacion VARCHAR(250) NULL,
        id_usuario INT NOT NULL,
        id_venta_origen INT NULL,
        CONSTRAINT pk_movimiento_inventario PRIMARY KEY CLUSTERED (id_movimiento),
        CONSTRAINT uq_movimiento_codigo UNIQUE (codigo_movimiento),
        CONSTRAINT fk_movimiento_usuario FOREIGN KEY (id_usuario)
            REFERENCES dbo.usuario (id_usuario) ON UPDATE NO ACTION ON DELETE NO ACTION,
        CONSTRAINT fk_movimiento_venta FOREIGN KEY (id_venta_origen)
            REFERENCES dbo.venta (id_venta) ON UPDATE NO ACTION ON DELETE SET NULL,
        CONSTRAINT chk_movimiento_tipo CHECK (tipo_movimiento IN (''ENTRADA_REPOSICION'', ''SALIDA_VENTA'', ''AJUSTE_POSITIVO'', ''AJUSTE_NEGATIVO'', ''ANULACION''))
    );

    CREATE NONCLUSTERED INDEX idx_movimiento_fecha ON dbo.movimiento_inventario (fecha_hora);
    CREATE NONCLUSTERED INDEX idx_movimiento_tipo ON dbo.movimiento_inventario (tipo_movimiento);

    -- TABLA 7: detalle_movimiento 

    CREATE TABLE dbo.detalle_movimiento (
        id_detalle_mov INT IDENTITY(1,1) NOT NULL,
        id_movimiento INT NOT NULL,
        id_producto INT NOT NULL,
        cantidad INT NOT NULL,
        stock_anterior INT NOT NULL,
        stock_resultante INT NOT NULL,
        CONSTRAINT pk_detalle_movimiento PRIMARY KEY CLUSTERED (id_detalle_mov),
        CONSTRAINT fk_det_mov_cabecera FOREIGN KEY (id_movimiento)
            REFERENCES dbo.movimiento_inventario (id_movimiento) ON UPDATE CASCADE ON DELETE CASCADE,
        CONSTRAINT fk_det_mov_producto FOREIGN KEY (id_producto)
            REFERENCES dbo.producto (id_producto) ON UPDATE NO ACTION ON DELETE NO ACTION,
        CONSTRAINT chk_det_mov_cantidad CHECK (cantidad > 0),
        CONSTRAINT chk_det_mov_stock_resultante CHECK (stock_resultante >= 0)
    );
    ';

    INSERT INTO dbo.usuario (username, password_hash, nombre_completo, rol, activo)
    VALUES ('gerente', '$2a$12$C4ufLCi8P4qqE9V/WH0S4O9beSnHNBp9pKpK1Tv2G67WrxoEy91le', 'Gerente', 'GERENTE', 1);

    INSERT INTO dbo.categoria (nombre, descripcion)
    VALUES
        (N'Abarrotes', N'Productos básicos de despensa'),
        (N'Lácteos', N'Leche, yogures y derivados lácteos'),
        (N'Bebidas', N'Agua, gaseosas y otras bebidas');

    INSERT INTO dbo.producto (
        codigo_sku, nombre, id_categoria, precio_unitario, stock_actual,
        stock_minimo, estado_alerta, ruta_imagen
    )
    SELECT
        d.codigo_sku, d.nombre, c.id_categoria, d.precio_unitario,
        d.stock_actual, d.stock_minimo,
        CASE
            WHEN d.stock_actual = 0 THEN 'AGOTADO'
            WHEN d.stock_actual <= d.stock_minimo THEN 'PROXIMO_A_AGOTARSE'
            ELSE 'DISPONIBLE'
        END,
        d.ruta_imagen
    FROM (VALUES
        ('ABA-0001', N'Arroz extra Costeño 750 g', N'Abarrotes', 4.20, 45, 10, 'img/productos/arrozCosteño750g.png'),
        ('ABA-0002', N'Azúcar rubia 1 kg', N'Abarrotes', 4.80, 28, 10, 'img/productos/azucar-rubia-1kg.png'),
        ('ABA-0003', N'Fideos espagueti 500 g', N'Abarrotes', 3.60, 18, 8, 'img/productos/fideos-espagueti-500g.png'),
        ('ABA-0004', N'Aceite vegetal 900 ml', N'Abarrotes', 9.90, 7, 7, 'img/productos/aceite-vegetal-900ml.png'),
        ('ABA-0005', N'Harina sin preparar 1 kg', N'Abarrotes', 5.30, 20, 8, 'img/productos/harina-sin-preparar-1kg.png'),
        ('ABA-0006', N'Avena en hojuelas 500 g', N'Abarrotes', 5.80, 14, 6, 'img/productos/avena-hojuelas-500g.png'),
        ('ABA-0007', N'Lentejas 500 g', N'Abarrotes', 5.50, 12, 6, 'img/productos/lentejas-500g.png'),
        ('ABA-0008', N'Atún en trozos 170 g', N'Abarrotes', 6.90, 4, 8, 'img/productos/atun-en-trozos-170g.png'),
        ('ABA-0009', N'Sal de mesa 1 kg', N'Abarrotes', 2.30, 25, 8, 'img/productos/sal-de-mesa-1kg.png'),
        ('ABA-0010', N'Galletas de soda 6 unidades', N'Abarrotes', 4.20, 0, 6, 'img/productos/galletas-de-soda-6und.png'),
        ('LAC-0001', N'Leche evaporada Gloria azul 390 g', N'Lácteos', 4.50, 8, 10, 'img/productos/gloriaLeche390g.png'),
        ('LAC-0002', N'Leche entera UHT 1 L', N'Lácteos', 5.50, 20, 8, 'img/productos/leche-entera-uht-1l.png'),
        ('LAC-0003', N'Leche descremada UHT 1 L', N'Lácteos', 5.70, 11, 6, 'img/productos/leche-descremada-uht-1l.png'),
        ('LAC-0004', N'Leche sin lactosa UHT 1 L', N'Lácteos', 6.20, 12, 6, 'img/productos/leche-sin-lactosa-uht-1l.png'),
        ('LAC-0005', N'Yogur de fresa 1 kg', N'Lácteos', 8.50, 9, 5, 'img/productos/yogur-fresa-1kg.png'),
        ('LAC-0006', N'Yogur de vainilla 1 kg', N'Lácteos', 8.50, 6, 6, 'img/productos/yogur-vainilla-1kg.png'),
        ('LAC-0007', N'Yogur natural 200 g', N'Lácteos', 3.00, 0, 4, 'img/productos/yogur-natural-200g.png'),
        ('LAC-0008', N'Queso fresco 250 g', N'Lácteos', 9.50, 10, 5, 'img/productos/queso-fresco-250g.png'),
        ('LAC-0009', N'Mantequilla con sal 200 g', N'Lácteos', 10.20, 7, 4, 'img/productos/mantequilla-con-sal-200g.png'),
        ('LAC-0010', N'Queso mozzarella 200 g', N'Lácteos', 12.50, 3, 5, 'img/productos/queso-mozzarella-200g.png'),
        ('BEB-0001', N'Agua mineral San Mateo sin gas 600 ml', N'Bebidas', 2.00, 0, 12, 'img/productos/aguaSanMateo600ml.png'),
        ('BEB-0002', N'Agua mineral con gas 600 ml', N'Bebidas', 2.20, 30, 10, 'img/productos/agua-mineral-con-gas-600ml.png'),
        ('BEB-0003', N'Inca Kola 500 ml', N'Bebidas', 3.20, 32, 10, 'img/productos/inca-kola-500ml.png'),
        ('BEB-0004', N'Coca-Cola 500 ml', N'Bebidas', 3.20, 24, 10, 'img/productos/coca-cola-500ml.png'),
        ('BEB-0005', N'Sprite 500 ml', N'Bebidas', 3.20, 9, 10, 'img/productos/sprite-500ml.png'),
        ('BEB-0006', N'Néctar de durazno 1 L', N'Bebidas', 5.80, 16, 8, 'img/productos/nectar-de-durazno-1l.png'),
        ('BEB-0007', N'Néctar de mango 1 L', N'Bebidas', 5.80, 8, 8, 'img/productos/nectar-de-mango-1l.png'),
        ('BEB-0008', N'Bebida isotónica de uva 500 ml', N'Bebidas', 4.20, 17, 6, 'img/productos/bebida-isotonica-uva-500ml.png'),
        ('BEB-0009', N'Té helado de limón 500 ml', N'Bebidas', 4.00, 13, 6, 'img/productos/te-helado-limon-500ml.png'),
        ('BEB-0010', N'Bebida de maracuyá 500 ml', N'Bebidas', 3.50, 5, 6, 'img/productos/bebida-de-maracuya-500ml.png')
    ) AS d (codigo_sku, nombre, categoria, precio_unitario, stock_actual, stock_minimo, ruta_imagen)
    INNER JOIN dbo.categoria AS c ON c.nombre = d.categoria;

    IF @@ROWCOUNT <> 30
        THROW 50001, N'El catálogo inicial debe contener 30 productos.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- Comprobación del usuario, el catálogo y los historiales vacíos.
SELECT username, nombre_completo, rol, activo FROM dbo.usuario;

SELECT c.nombre AS categoria, COUNT(p.id_producto) AS cantidad_productos
FROM dbo.categoria AS c
LEFT JOIN dbo.producto AS p ON p.id_categoria = c.id_categoria
GROUP BY c.nombre
ORDER BY c.nombre;

SELECT c.nombre AS categoria, p.codigo_sku, p.nombre AS producto,
       p.precio_unitario, p.stock_actual, p.stock_minimo, p.estado_alerta, p.ruta_imagen
FROM dbo.producto AS p
INNER JOIN dbo.categoria AS c ON c.id_categoria = p.id_categoria
ORDER BY c.nombre, p.codigo_sku;

SELECT
    (SELECT COUNT(*) FROM dbo.venta) AS ventas,
    (SELECT COUNT(*) FROM dbo.movimiento_inventario) AS movimientos;
GO
