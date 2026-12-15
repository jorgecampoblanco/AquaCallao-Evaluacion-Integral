
USE AquaCallao;
GO
SET NOCOUNT ON;

/* ---- Identificadores de laboratorio (acordados con Jorge) ------------ */
DECLARE @ClienteID  int = 1;
DECLARE @CisternaID int = 3;
DECLARE @ProductoID int = 1;
DECLARE @EntregaID int;

DECLARE @LitrosCarga   int = 1000;
DECLARE @LitrosEntrega int = 300;

/* ---- Controles previos ------------------------------------------------ */
IF DB_NAME() <> N'AquaCallao'
    THROW 50001, 'Base incorrecta: se esperaba AquaCallao (origen de laboratorio).', 1;

IF NOT EXISTS (SELECT 1 FROM dbo.Cisterna WHERE CisternaID = @CisternaID
               AND Estado = 'Operativa' AND SaldoLitros = 0 AND CapacidadLitros >= @LitrosCarga)
    THROW 50002, 'La cisterna no es Operativa, no tiene saldo 0 o no alcanza la capacidad.', 1;

IF EXISTS (SELECT 1 FROM dbo.CargaAgua WHERE CisternaID = @CisternaID)
   OR EXISTS (SELECT 1 FROM dbo.Entrega WHERE CisternaID = @CisternaID)
    THROW 50003, 'La cisterna ya tiene movimientos: usar una instancia/cisterna limpia.', 1;

IF NOT EXISTS (SELECT 1 FROM dbo.Cliente  WHERE ClienteID  = @ClienteID  AND Activo = 1)
   OR NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE ProductoID = @ProductoID AND Activo = 1)
    THROW 50004, 'Cliente o producto inexistente o inactivo.', 1;

/* ---- Operaciones (se confirman) -------------------------------------- */


EXEC dbo.usp_RegistrarCarga  @CisternaID = @CisternaID, @ProductoID = @ProductoID, @Litros = @LitrosCarga;
EXEC dbo.Sp_RegistrarEntrega @ClienteID = @ClienteID, @CisternaID = @CisternaID,
                             @ProductoID = @ProductoID, @Litros = @LitrosEntrega,
                             @EntregaID = @EntregaID OUTPUT;

/* ---- Entrega objetivo: la que devolvió el procedimiento --------------- */

IF NOT EXISTS (SELECT 1 FROM dbo.Entrega WHERE EntregaID = @EntregaID AND Litros = @LitrosEntrega)
    THROW 50005, 'La entrega objetivo no quedó registrada con los litros esperados.', 1;

/* ---- Consultas de control (CAPTURA 01_estado_inicial.png) -------------
   Esperado: carga 1000, entrega 300 con su EntregaID, saldo 700.          */
SELECT  DB_NAME() AS Base, SYSDATETIME() AS Hora,
        @EntregaID AS EntregaID_Objetivo,
        @ClienteID AS ClienteID, @CisternaID AS CisternaID, @ProductoID AS ProductoID;

SELECT  'CargaAgua' AS Tabla, CargaID AS ID, CisternaID, ProductoID, Litros, FechaCarga AS Fecha
FROM    dbo.CargaAgua WHERE CisternaID = @CisternaID;

SELECT  'Entrega' AS Tabla, EntregaID AS ID, ClienteID, CisternaID, ProductoID, Litros, FechaEntrega AS Fecha
FROM    dbo.Entrega WHERE CisternaID = @CisternaID;

SELECT  CisternaID, Placa, CapacidadLitros, SaldoLitros,
        CASE WHEN SaldoLitros = 700 THEN 'OK (700 L)' ELSE 'REVISAR' END AS ControlSaldo
FROM    dbo.Cisterna WHERE CisternaID = @CisternaID;

SELECT  AuditoriaID, EntregaID, Operacion, LitrosAnterior, LitrosNuevo, FechaAuditoria
FROM    dbo.AuditoriaEntrega WHERE EntregaID = @EntregaID;   -- 1 fila INSERT (NULL -> 300)
GO

