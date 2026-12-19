/*
   Ejecutar por separado en cada base:
   - Origen afectado: USE AquaCallao;          SET @Etapa = 4;
   - Destino FULL:    USE AquaCallao_EF_Restaurada; SET @Etapa = 1;
   - Destino DIFF:    USE AquaCallao_EF_Restaurada; SET @Etapa = 2;
   - Destino LOG:     USE AquaCallao_EF_Restaurada; SET @Etapa = 3;

   Las etapas 2 y 3 solo aplican si Farid realiza esas restauraciones opcionales.
*/

SET NOCOUNT ON;
GO

-- Elegir la etapa correspondiente a la base seleccionada.
DECLARE @Etapa int = 1;
DECLARE @Placa varchar(10) = 'ABC-123';
DECLARE @CisternaID int;

IF DB_NAME() NOT IN (N'AquaCallao', N'AquaCallao_EF_Restaurada')
    THROW 51000, N'Seleccione AquaCallao o AquaCallao_EF_Restaurada.', 1;

IF @Etapa NOT BETWEEN 0 AND 4
    THROW 51001, N'La etapa debe estar entre 0 y 4.', 1;

IF OBJECT_ID(N'dbo.Cisterna', N'U') IS NULL
   OR OBJECT_ID(N'dbo.CargaAgua', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Entrega', N'U') IS NULL
   OR OBJECT_ID(N'dbo.AuditoriaEntrega', N'U') IS NULL
    THROW 51002, N'Falta una o mas tablas requeridas para validar.', 1;

SELECT @CisternaID = CisternaID
FROM dbo.Cisterna
WHERE Placa = @Placa;

IF @CisternaID IS NULL
    THROW 51003, N'No existe la cisterna ABC-123 en esta base.', 1;

DECLARE
    @Cargas int,
    @Entregas int,
    @LitrosCargados bigint,
    @LitrosEntregados bigint,
    @SaldoRegistrado int,
    @SaldoCalculado bigint,
    @Diferencia bigint,
    @EntregaPrincipal int,
    @Entregas50 int,
    @Entregas25 int;

SELECT
    @Cargas = COUNT(*),
    @LitrosCargados = COALESCE(SUM(CONVERT(bigint, Litros)), 0)
FROM dbo.CargaAgua
WHERE CisternaID = @CisternaID;

SELECT
    @Entregas = COUNT(*),
    @LitrosEntregados = COALESCE(SUM(CONVERT(bigint, Litros)), 0),
    @EntregaPrincipal = COUNT(CASE
        WHEN Litros = CASE WHEN @Etapa = 4 THEN 350 ELSE 300 END THEN 1 END),
    @Entregas50 = COUNT(CASE WHEN Litros = 50 THEN 1 END),
    @Entregas25 = COUNT(CASE WHEN Litros = 25 THEN 1 END)
FROM dbo.Entrega
WHERE CisternaID = @CisternaID;

SELECT @SaldoRegistrado = SaldoLitros
FROM dbo.Cisterna
WHERE CisternaID = @CisternaID;

SET @SaldoCalculado = @LitrosCargados - @LitrosEntregados;
SET @Diferencia = @SaldoRegistrado - @SaldoCalculado;

DECLARE @CargasEsperadas int =
    CASE WHEN @Etapa = 0 THEN 0 ELSE 1 END;

DECLARE @EntregasEsperadas int =
    CASE WHEN @Etapa IN (0, 1) THEN @Etapa
         WHEN @Etapa IN (2, 3) THEN @Etapa
         ELSE 3 END;

DECLARE @LitrosCargadosEsperados bigint =
    CASE WHEN @Etapa = 0 THEN 0 ELSE 1000 END;

DECLARE @LitrosEntregadosEsperados bigint =
    CASE @Etapa
        WHEN 0 THEN 0
        WHEN 1 THEN 300
        WHEN 2 THEN 350
        WHEN 3 THEN 375
        ELSE 425
    END;

DECLARE @SaldoEsperado int =
    CASE @Etapa
        WHEN 0 THEN 0
        WHEN 1 THEN 700
        WHEN 2 THEN 650
        ELSE 625
    END;

DECLARE @DiferenciaEsperada bigint =
    CASE WHEN @Etapa = 4 THEN 50 ELSE 0 END;

SELECT
    DB_NAME() AS BaseDatos,
    SYSDATETIME() AS FechaValidacion,
    @Etapa AS Etapa,
    @CisternaID AS CisternaID,
    @Cargas AS Cargas,
    @LitrosCargados AS LitrosCargados,
    @Entregas AS Entregas,
    @LitrosEntregados AS LitrosEntregados,
    @SaldoRegistrado AS SaldoRegistrado,
    @SaldoCalculado AS SaldoCalculado,
    @Diferencia AS Diferencia,
    CASE
        WHEN @Cargas = @CargasEsperadas
         AND @Entregas = @EntregasEsperadas
         AND @LitrosCargados = @LitrosCargadosEsperados
         AND @LitrosEntregados = @LitrosEntregadosEsperados
         AND @SaldoRegistrado = @SaldoEsperado
         AND @Diferencia = @DiferenciaEsperada
         AND @EntregaPrincipal = CASE WHEN @Etapa >= 1 THEN 1 ELSE 0 END
         AND @Entregas50 = CASE WHEN @Etapa >= 2 THEN 1 ELSE 0 END
         AND @Entregas25 = CASE WHEN @Etapa >= 3 THEN 1 ELSE 0 END
        THEN N'OK' ELSE N'REVISAR'
    END AS ValidacionDatos;

-- Detalle de movimientos para relacionar los resultados con sus IDs.
SELECT
    DB_NAME() AS BaseDatos,
    CargaID, CisternaID, ProductoID, Litros, FechaCarga
FROM dbo.CargaAgua
WHERE CisternaID = @CisternaID
ORDER BY CargaID;

SELECT
    DB_NAME() AS BaseDatos,
    EntregaID, ClienteID, CisternaID, ProductoID, Litros, FechaEntrega
FROM dbo.Entrega
WHERE CisternaID = @CisternaID
ORDER BY EntregaID;

SELECT
    DB_NAME() AS BaseDatos,
    AuditoriaID, EntregaID, Operacion,
    LitrosAnterior, LitrosNuevo, FechaAuditoria, UsuarioSistema
FROM dbo.AuditoriaEntrega
WHERE CisternaID = @CisternaID
ORDER BY AuditoriaID;

-- Comprobar la auditoria esperada para la etapa seleccionada.
DECLARE @Inserts int, @Updates int, @Eventos int, @Incidente int;

SELECT
    @Inserts = COUNT(CASE WHEN Operacion = N'INSERT' THEN 1 END),
    @Updates = COUNT(CASE WHEN Operacion = N'UPDATE' THEN 1 END),
    @Eventos = COUNT(*)
FROM dbo.AuditoriaEntrega
WHERE CisternaID = @CisternaID;

SELECT @Incidente = COUNT(*)
FROM dbo.AuditoriaEntrega AS a
INNER JOIN dbo.Entrega AS e
    ON e.EntregaID = a.EntregaID
WHERE a.CisternaID = @CisternaID
  AND e.CisternaID = @CisternaID
  AND a.Operacion = N'UPDATE'
  AND a.LitrosAnterior = 300
  AND a.LitrosNuevo = 350
  AND e.Litros = 350
  AND EXISTS
  (
      SELECT 1
      FROM dbo.AuditoriaEntrega AS i
      WHERE i.EntregaID = a.EntregaID
        AND i.CisternaID = a.CisternaID
        AND i.Operacion = N'INSERT'
        AND i.LitrosAnterior IS NULL
        AND i.LitrosNuevo = 300
        AND i.AuditoriaID < a.AuditoriaID
  );

SELECT
    DB_NAME() AS BaseDatos,
    @Inserts AS RegistrosInsert,
    @Updates AS RegistrosUpdate,
    @Eventos AS TotalEventos,
    @Incidente AS Incidente300a350,
    CASE
        WHEN @Inserts = @EntregasEsperadas
         AND @Updates = CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
         AND @Eventos = @EntregasEsperadas + CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
         AND @Incidente = CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
        THEN N'OK' ELSE N'REVISAR'
    END AS ValidacionAuditoria;

-- Inventario explicito de objetos requeridos: tambien muestra los ausentes.
SELECT
    v.NombreObjeto,
    v.TipoEsperado,
    CASE WHEN OBJECT_ID(v.NombreObjeto, v.TipoSQL) IS NULL
         THEN N'FALTA' ELSE N'PRESENTE' END AS EstadoObjeto,
    CASE WHEN v.TipoSQL = N'TR'
         THEN (SELECT CASE WHEN is_disabled = 1 THEN N'DESHABILITADO'
                           ELSE N'HABILITADO' END
               FROM sys.triggers
               WHERE object_id = OBJECT_ID(v.NombreObjeto, v.TipoSQL))
         ELSE NULL END AS EstadoTrigger
FROM (VALUES
    (N'dbo.Cliente', N'Tabla', N'U'),
    (N'dbo.Producto', N'Tabla', N'U'),
    (N'dbo.Cisterna', N'Tabla', N'U'),
    (N'dbo.CargaAgua', N'Tabla', N'U'),
    (N'dbo.Entrega', N'Tabla', N'U'),
    (N'dbo.AuditoriaEntrega', N'Tabla', N'U'),
    (N'dbo.usp_RegistrarCarga', N'Procedimiento', N'P'),
    (N'dbo.Sp_RegistrarEntrega', N'Procedimiento', N'P'),
    (N'dbo.trg_Entrega_Auditoria', N'Trigger', N'TR'),
    (N'dbo.fn_PorcentajeDisponibleCisterna', N'Funcion', N'FN'),
    (N'dbo.fn_EntregasPorSector', N'Funcion', N'IF')
) AS v(NombreObjeto, TipoEsperado, TipoSQL)
ORDER BY v.TipoEsperado, v.NombreObjeto;

-- Mostrar membresias de los roles de PA4 cuando existan en la base restaurada.
SELECT
    r.name AS Rol,
    u.name AS Usuario
FROM sys.database_role_members AS rm
INNER JOIN sys.database_principals AS r
    ON r.principal_id = rm.role_principal_id
INNER JOIN sys.database_principals AS u
    ON u.principal_id = rm.member_principal_id
WHERE r.name IN
    (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
ORDER BY r.name, u.name;

SELECT
    name AS PrincipalBase,
    type_desc AS TipoPrincipal,
    authentication_type_desc AS TipoAutenticacion
FROM sys.database_principals
WHERE name IN
    (N'usr_operador', N'usr_gestor', N'usr_auditor',
     N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
ORDER BY type_desc, name;
GO
