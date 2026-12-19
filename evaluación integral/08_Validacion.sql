USE AquaCallao_EF_Restaurada;
GO
SET NOCOUNT ON;

DECLARE @CisternaID int = 1;
DECLARE @Etapa int = 1;

IF DB_NAME() NOT IN (N'AquaCallao', N'AquaCallao_EF_Restaurada')
    THROW 51000, N'Seleccione la base de datos del laboratorio.', 1;

IF @Etapa NOT BETWEEN 0 AND 4
    THROW 51001, N'La etapa debe estar entre 0 y 4.', 1;

IF NOT EXISTS (SELECT 1 FROM dbo.Cisterna WHERE CisternaID = @CisternaID)
    THROW 51002, N'No existe la cisterna de prueba.', 1;

DECLARE @Cargas int, @Entregas int, @LitrosCargados int, @LitrosEntregados int;
DECLARE @SaldoRegistrado int, @SaldoCalculado int, @Diferencia int;
DECLARE @EntregaPrincipal int, @Entregas50 int, @Entregas25 int;

SELECT @Cargas = COUNT(*), @LitrosCargados = ISNULL(SUM(Litros), 0)
FROM dbo.CargaAgua
WHERE CisternaID = @CisternaID;

SELECT @Entregas = COUNT(*), @LitrosEntregados = ISNULL(SUM(Litros), 0),
       @EntregaPrincipal = COUNT(CASE WHEN Litros = CASE WHEN @Etapa = 4 THEN 350 ELSE 300 END THEN 1 END),
       @Entregas50 = COUNT(CASE WHEN Litros = 50 THEN 1 END),
       @Entregas25 = COUNT(CASE WHEN Litros = 25 THEN 1 END)
FROM dbo.Entrega
WHERE CisternaID = @CisternaID;

SELECT @SaldoRegistrado = SaldoLitros
FROM dbo.Cisterna
WHERE CisternaID = @CisternaID;

SET @SaldoCalculado = @LitrosCargados - @LitrosEntregados;
SET @Diferencia = @SaldoRegistrado - @SaldoCalculado;

DECLARE @CargasEsperadas int = CASE WHEN @Etapa = 0 THEN 0 ELSE 1 END;
DECLARE @EntregasEsperadas int = CASE WHEN @Etapa = 4 THEN 3 ELSE @Etapa END;
DECLARE @LitrosCargadosEsperados int = CASE WHEN @Etapa = 0 THEN 0 ELSE 1000 END;
DECLARE @LitrosEntregadosEsperados int = CASE @Etapa
    WHEN 0 THEN 0 WHEN 1 THEN 300 WHEN 2 THEN 350 WHEN 3 THEN 375 ELSE 425 END;
DECLARE @SaldoEsperado int = CASE @Etapa
    WHEN 0 THEN 0 WHEN 1 THEN 700 WHEN 2 THEN 650 ELSE 625 END;
DECLARE @DiferenciaEsperada int = CASE WHEN @Etapa = 4 THEN 50 ELSE 0 END;

SELECT DB_NAME() AS Base, SYSDATETIME() AS FechaValidacion,
       @Etapa AS Etapa, @CisternaID AS CisternaID,
       @Cargas AS Cargas, @LitrosCargados AS LitrosCargados,
       @Entregas AS Entregas, @LitrosEntregados AS LitrosEntregados,
       @SaldoRegistrado AS SaldoRegistrado,
       @SaldoCalculado AS SaldoCalculado,
       @Diferencia AS Diferencia,
       CASE WHEN @Cargas = @CargasEsperadas
             AND @Entregas = @EntregasEsperadas
             AND @LitrosCargados = @LitrosCargadosEsperados
             AND @LitrosEntregados = @LitrosEntregadosEsperados
             AND @SaldoRegistrado = @SaldoEsperado
             AND @Diferencia = @DiferenciaEsperada
             AND @EntregaPrincipal = CASE WHEN @Etapa >= 1 THEN 1 ELSE 0 END
             AND @Entregas50 = CASE WHEN @Etapa >= 2 THEN 1 ELSE 0 END
             AND @Entregas25 = CASE WHEN @Etapa >= 3 THEN 1 ELSE 0 END
            THEN 'OK' ELSE 'REVISAR' END AS ValidacionDatos;

SELECT DB_NAME() AS Base, CargaID, CisternaID, ProductoID, Litros, FechaCarga
FROM dbo.CargaAgua
WHERE CisternaID = @CisternaID
ORDER BY CargaID;

SELECT DB_NAME() AS Base, EntregaID, ClienteID, CisternaID, ProductoID,
       Litros, FechaEntrega
FROM dbo.Entrega
WHERE CisternaID = @CisternaID
ORDER BY EntregaID;

SELECT DB_NAME() AS Base, AuditoriaID, EntregaID, Operacion,
       LitrosAnterior, LitrosNuevo, FechaAuditoria, UsuarioSistema
FROM dbo.AuditoriaEntrega
WHERE CisternaID = @CisternaID
ORDER BY AuditoriaID;

DECLARE @Inserts int, @Updates int, @Eventos int, @Incidente int;

SELECT @Inserts = COUNT(CASE WHEN Operacion = 'INSERT' THEN 1 END),
       @Updates = COUNT(CASE WHEN Operacion = 'UPDATE' THEN 1 END),
       @Eventos = COUNT(*)
FROM dbo.AuditoriaEntrega
WHERE CisternaID = @CisternaID;

SELECT @Incidente = COUNT(*)
FROM dbo.AuditoriaEntrega AS a
JOIN dbo.Entrega AS e ON e.EntregaID = a.EntregaID
WHERE a.CisternaID = @CisternaID AND e.CisternaID = @CisternaID
  AND a.Operacion = 'UPDATE' AND a.LitrosAnterior = 300 AND a.LitrosNuevo = 350
  AND e.Litros = 350
  AND EXISTS (
       SELECT 1 FROM dbo.AuditoriaEntrega AS i
       WHERE i.EntregaID = a.EntregaID AND i.CisternaID = a.CisternaID
         AND i.Operacion = 'INSERT' AND i.LitrosAnterior IS NULL
         AND i.LitrosNuevo = 300 AND i.AuditoriaID < a.AuditoriaID
  );

SELECT DB_NAME() AS Base, @Inserts AS RegistrosInsert,
       @Updates AS RegistrosUpdate, @Incidente AS Incidente300a350,
       CASE WHEN @Inserts = @EntregasEsperadas
             AND @Updates = CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
             AND @Eventos = @EntregasEsperadas + CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
             AND @Incidente = CASE WHEN @Etapa = 4 THEN 1 ELSE 0 END
            THEN 'OK' ELSE 'REVISAR' END AS ValidacionAuditoria;

SELECT DB_NAME() AS Base, o.name AS Objeto, o.type_desc AS Tipo,
       t.is_disabled AS TriggerDeshabilitado
FROM sys.objects AS o
LEFT JOIN sys.triggers AS t ON t.object_id = o.object_id
WHERE SCHEMA_NAME(o.schema_id) = 'dbo'
  AND o.name IN ('Cliente', 'Producto', 'Cisterna', 'CargaAgua', 'Entrega',
                 'AuditoriaEntrega', 'usp_RegistrarCliente', 'usp_RegistrarCarga',
                 'Sp_RegistrarEntrega', 'trg_Entrega_Auditoria',
                 'fn_PorcentajeDisponibleCisterna', 'fn_EntregasPorSector')
ORDER BY o.type_desc, o.name;

SELECT r.name AS Rol, u.name AS Usuario
FROM sys.database_role_members AS rm
JOIN sys.database_principals AS r ON r.principal_id = rm.role_principal_id
JOIN sys.database_principals AS u ON u.principal_id = rm.member_principal_id
WHERE r.name IN ('rol_operador_agua', 'rol_gestor_catalogo', 'rol_auditor_reportes')
ORDER BY r.name, u.name;
GO
