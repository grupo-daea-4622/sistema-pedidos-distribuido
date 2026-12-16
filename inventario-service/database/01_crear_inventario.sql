/*
  Instalación limpia de InventarioDB.
  Ejecutar con una cuenta administradora en SQL Server Management Studio (SSMS).
  La clave de inventario_app no está en este archivo. Con sqlcmd se toma de la variable
  de entorno INVENTARIO_DB_PASSWORD. En SSMS: activar Consulta > Modo SQLCMD y agregar
  antes de la primera línea  :setvar INVENTARIO_DB_PASSWORD "su-clave"
*/

-- Sin el modo SQLCMD la variable no se reemplaza: se detiene antes de crear el usuario
-- con una clave equivocada.
IF N'$(INVENTARIO_DB_PASSWORD)' = N'$' + N'(INVENTARIO_DB_PASSWORD)'
BEGIN
    RAISERROR(N'Falta INVENTARIO_DB_PASSWORD. Active el modo SQLCMD y agregue :setvar al inicio.', 16, 1);
    SET NOEXEC ON;
END;
GO

IF DB_ID(N'InventarioDB') IS NULL
BEGIN
    CREATE DATABASE InventarioDB;
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.server_principals
    WHERE name = N'inventario_app'
)
BEGIN
    CREATE LOGIN inventario_app
        WITH PASSWORD = N'$(INVENTARIO_DB_PASSWORD)',
             CHECK_POLICY = ON;
END;
-- Si el usuario ya existía, por ejemplo de la base S15, recibe la clave actual.
ELSE IF PWDCOMPARE(N'$(INVENTARIO_DB_PASSWORD)',
                   CAST(LOGINPROPERTY(N'inventario_app', 'PasswordHash') AS VARBINARY(256))) = 0
BEGIN
    ALTER LOGIN inventario_app WITH PASSWORD = N'$(INVENTARIO_DB_PASSWORD)';
END;
GO

USE InventarioDB;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.database_principals
    WHERE name = N'inventario_app'
)
BEGIN
    CREATE USER inventario_app FOR LOGIN inventario_app WITH DEFAULT_SCHEMA = dbo;
END;
GO

IF OBJECT_ID(N'dbo.producto_inventario', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.producto_inventario (
        id       BIGINT IDENTITY(1,1) NOT NULL,
        codigo   VARCHAR(30)          NOT NULL,
        nombre   VARCHAR(120)         NOT NULL,
        precio   DECIMAL(12,2)        NOT NULL,
        stock    INT                  NOT NULL,
        version  BIGINT               NOT NULL CONSTRAINT DF_producto_version DEFAULT (0),
        CONSTRAINT PK_producto_inventario PRIMARY KEY (id),
        CONSTRAINT UQ_producto_inventario_codigo UNIQUE (codigo),
        CONSTRAINT CK_producto_inventario_precio CHECK (precio >= 0),
        CONSTRAINT CK_producto_inventario_stock CHECK (stock >= 0)
    );
END;
GO

GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.producto_inventario TO inventario_app;
GO

MERGE dbo.producto_inventario AS target
USING (
    VALUES
        ('LAP-001', 'Laptop',  CAST(2500.00 AS DECIMAL(12,2)), 10),
        ('MON-001', 'Monitor', CAST(850.00  AS DECIMAL(12,2)), 20),
        ('TEC-001', 'Teclado', CAST(120.00  AS DECIMAL(12,2)), 30)
) AS source(codigo, nombre, precio, stock)
ON target.codigo = source.codigo
WHEN MATCHED THEN
    UPDATE SET
        target.nombre = source.nombre,
        target.precio = source.precio
WHEN NOT MATCHED THEN
    INSERT (codigo, nombre, precio, stock, version)
    VALUES (source.codigo, source.nombre, source.precio, source.stock, 0);
GO

SELECT id, codigo, nombre, precio, stock, version
FROM dbo.producto_inventario
ORDER BY id;
GO

SET NOEXEC OFF;
GO
