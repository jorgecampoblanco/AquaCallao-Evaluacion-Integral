USE master;
SET NOCOUNT ON;

DECLARE @Placa varchar(10) = 'ABC-123';
DECLARE @EtapaOrigen int = 4;
DECLARE @EtapaRecuperada int = 3;
DECLARE @FullID int = 1003, @DiffID int = 1004, @LogID int = 1005;
DECLARE @Cantidad int;

IF @EtapaOrigen IS NULL OR @EtapaOrigen NOT BETWEEN 0 AND 4
BEGIN
    RAISERROR(N'Etapa de origen no valida.', 16, 1);
    RETURN;
END;

IF @EtapaRecuperada IS NULL OR @EtapaRecuperada NOT BETWEEN 0 AND 3
BEGIN
    RAISERROR(N'Etapa de recuperacion no valida.', 16, 1);
    RETURN;
END;

SELECT @Cantidad = COUNT(*) FROM sys.databases
WHERE name IN (N'AquaCallao', N'AquaCallao_Recuperada') AND state_desc = N'ONLINE';
IF @Cantidad <> 2
BEGIN
    RAISERROR(N'Las dos bases deben existir y estar ONLINE.', 16, 1);
    RETURN;
END;

SELECT name AS BaseDatos, state_desc AS Estado, recovery_model_desc AS Modelo
FROM sys.databases
WHERE name IN (N'AquaCallao', N'AquaCallao_Recuperada')
ORDER BY name;

-- Estados y movimientos de la cisterna.
DROP TABLE IF EXISTS #AC08Cisterna;
DROP TABLE IF EXISTS #AC08Carga;
DROP TABLE IF EXISTS #AC08Entrega;
DROP TABLE IF EXISTS #AC08Auditoria;
DROP TABLE IF EXISTS #AC08Esperado;

SELECT CONVERT(nvarchar(128), N'AquaCallao') AS BaseDatos, @EtapaOrigen AS Etapa,
       CisternaID, Placa, CapacidadLitros, SaldoLitros
INTO #AC08Cisterna
FROM AquaCallao.dbo.Cisterna WHERE Placa = @Placa
UNION ALL
SELECT N'AquaCallao_Recuperada', @EtapaRecuperada,
       CisternaID, Placa, CapacidadLitros, SaldoLitros
FROM AquaCallao_Recuperada.dbo.Cisterna WHERE Placa = @Placa;

SELECT @Cantidad = COUNT(*) FROM #AC08Cisterna WHERE BaseDatos = N'AquaCallao';
IF @Cantidad <> 1
BEGIN
    RAISERROR(N'No se identifico una cisterna unica en AquaCallao.', 16, 1);
    RETURN;
END;

SELECT @Cantidad = COUNT(*) FROM #AC08Cisterna WHERE BaseDatos = N'AquaCallao_Recuperada';
IF @Cantidad <> 1
BEGIN
    RAISERROR(N'No se identifico una cisterna unica en AquaCallao_Recuperada.', 16, 1);
    RETURN;
END;

SELECT C.BaseDatos, A.CargaID, A.CisternaID, A.ProductoID, A.Litros, A.FechaCarga
INTO #AC08Carga
FROM AquaCallao.dbo.CargaAgua A JOIN #AC08Cisterna C ON A.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao'
UNION ALL
SELECT C.BaseDatos, A.CargaID, A.CisternaID, A.ProductoID, A.Litros, A.FechaCarga
FROM AquaCallao_Recuperada.dbo.CargaAgua A JOIN #AC08Cisterna C ON A.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao_Recuperada';

SELECT C.BaseDatos, E.EntregaID, E.ClienteID, E.CisternaID, E.ProductoID, E.Litros, E.FechaEntrega
INTO #AC08Entrega
FROM AquaCallao.dbo.Entrega E JOIN #AC08Cisterna C ON E.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao'
UNION ALL
SELECT C.BaseDatos, E.EntregaID, E.ClienteID, E.CisternaID, E.ProductoID, E.Litros, E.FechaEntrega
FROM AquaCallao_Recuperada.dbo.Entrega E JOIN #AC08Cisterna C ON E.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao_Recuperada';

SELECT C.BaseDatos, A.AuditoriaID, A.EntregaID, A.Operacion,
       A.ClienteID, A.CisternaID, A.ProductoID, A.LitrosAnterior, A.LitrosNuevo, A.FechaAuditoria
INTO #AC08Auditoria
FROM AquaCallao.dbo.AuditoriaEntrega A JOIN #AC08Cisterna C ON A.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao'
UNION ALL
SELECT C.BaseDatos, A.AuditoriaID, A.EntregaID, A.Operacion,
       A.ClienteID, A.CisternaID, A.ProductoID, A.LitrosAnterior, A.LitrosNuevo, A.FechaAuditoria
FROM AquaCallao_Recuperada.dbo.AuditoriaEntrega A JOIN #AC08Cisterna C ON A.CisternaID = C.CisternaID
WHERE C.BaseDatos = N'AquaCallao_Recuperada';

CREATE TABLE #AC08Esperado
(
    Etapa int PRIMARY KEY, Cargas int, Cargado int, Entregas int, Entregado int,
    Saldo int, Diferencia int, N300 int, N350 int, N50 int, N25 int, Incidentes int
);

INSERT #AC08Esperado VALUES
    (0, 0,    0, 0,   0,   0,  0, 0, 0, 0, 0, 0),
    (1, 1, 1000, 1, 300, 700,  0, 1, 0, 0, 0, 0),
    (2, 1, 1000, 2, 350, 650,  0, 1, 0, 1, 0, 0),
    (3, 1, 1000, 3, 375, 625,  0, 1, 0, 1, 1, 0),
    (4, 1, 1000, 3, 425, 625, 50, 0, 1, 1, 1, 1);

SELECT C.BaseDatos, C.Etapa, C.Placa, C.CapacidadLitros,
       A.Cargas, A.LitrosCargados, E.Entregas, E.LitrosEntregados,
       C.SaldoLitros AS SaldoRegistrado,
       A.LitrosCargados - E.LitrosEntregados AS SaldoCalculado,
       C.SaldoLitros - A.LitrosCargados + E.LitrosEntregados AS Diferencia,
       CASE WHEN C.CapacidadLitros = 2000
             AND A.Cargas = X.Cargas AND A.LitrosCargados = X.Cargado
             AND E.Entregas = X.Entregas AND E.LitrosEntregados = X.Entregado
             AND C.SaldoLitros = X.Saldo
             AND C.SaldoLitros - A.LitrosCargados + E.LitrosEntregados = X.Diferencia
             AND E.N300 = X.N300 AND E.N350 = X.N350 AND E.N50 = X.N50 AND E.N25 = X.N25
            THEN N'OK' ELSE N'REVISAR' END AS ValidacionDatos
FROM #AC08Cisterna C
JOIN #AC08Esperado X ON X.Etapa = C.Etapa
OUTER APPLY
(
    SELECT COUNT(*) AS Cargas, COALESCE(SUM(CONVERT(bigint,Litros)),0) AS LitrosCargados
    FROM #AC08Carga WHERE BaseDatos = C.BaseDatos
) A
OUTER APPLY
(
    SELECT COUNT(*) AS Entregas, COALESCE(SUM(CONVERT(bigint,Litros)),0) AS LitrosEntregados,
           COUNT(CASE WHEN Litros = 300 THEN 1 END) AS N300,
           COUNT(CASE WHEN Litros = 350 THEN 1 END) AS N350,
           COUNT(CASE WHEN Litros = 50 THEN 1 END) AS N50,
           COUNT(CASE WHEN Litros = 25 THEN 1 END) AS N25
    FROM #AC08Entrega WHERE BaseDatos = C.BaseDatos
) E
ORDER BY C.BaseDatos;

SELECT * FROM #AC08Carga ORDER BY BaseDatos, CargaID;
SELECT * FROM #AC08Entrega ORDER BY BaseDatos, EntregaID;

-- Auditoria de entregas.
SELECT C.BaseDatos, A.InsertsAuditoria, A.UpdatesAuditoria, A.DeletesAuditoria,
       A.Incidentes300a350, A.TotalAuditoria,
       CASE WHEN A.InsertsAuditoria = X.Entregas AND A.UpdatesAuditoria = X.Incidentes
             AND A.DeletesAuditoria = 0 AND A.Incidentes300a350 = X.Incidentes
             AND A.TotalAuditoria = X.Entregas + X.Incidentes
             AND NOT EXISTS
             (
                 SELECT 1 FROM #AC08Entrega E
                 WHERE E.BaseDatos = C.BaseDatos
                   AND NOT EXISTS
                   (
                       SELECT 1 FROM #AC08Auditoria AU
                       WHERE AU.BaseDatos = E.BaseDatos AND AU.EntregaID = E.EntregaID
                         AND AU.ClienteID = E.ClienteID AND AU.CisternaID = E.CisternaID
                         AND AU.ProductoID = E.ProductoID AND AU.Operacion = N'INSERT'
                         AND AU.LitrosAnterior IS NULL
                         AND AU.LitrosNuevo = CASE WHEN C.Etapa = 4 AND E.Litros = 350 THEN 300 ELSE E.Litros END
                   )
             )
             AND
             (
                X.Incidentes = 0 OR EXISTS
                (
                    SELECT 1 FROM #AC08Auditoria AU
                    JOIN #AC08Entrega E ON E.BaseDatos = AU.BaseDatos AND E.EntregaID = AU.EntregaID
                    WHERE AU.BaseDatos = C.BaseDatos AND AU.Operacion = N'UPDATE'
                      AND AU.LitrosAnterior = 300 AND AU.LitrosNuevo = 350 AND E.Litros = 350
                )
             )
            THEN N'OK' ELSE N'REVISAR' END AS ValidacionAuditoria
FROM #AC08Cisterna C
JOIN #AC08Esperado X ON X.Etapa = C.Etapa
OUTER APPLY
(
    SELECT COUNT(*) AS TotalAuditoria,
           COUNT(CASE WHEN Operacion = N'INSERT' THEN 1 END) AS InsertsAuditoria,
           COUNT(CASE WHEN Operacion = N'UPDATE' THEN 1 END) AS UpdatesAuditoria,
           COUNT(CASE WHEN Operacion = N'DELETE' THEN 1 END) AS DeletesAuditoria,
           COUNT(CASE WHEN Operacion = N'UPDATE' AND LitrosAnterior = 300 AND LitrosNuevo = 350 THEN 1 END) AS Incidentes300a350
    FROM #AC08Auditoria WHERE BaseDatos = C.BaseDatos
) A
ORDER BY C.BaseDatos;

SELECT BaseDatos, AuditoriaID, EntregaID, Operacion, LitrosAnterior, LitrosNuevo, FechaAuditoria
FROM #AC08Auditoria ORDER BY BaseDatos, AuditoriaID;

-- Historial de la restauracion.
DECLARE @Cadena TABLE
(
    Orden int, IdRestauracion int, FechaRestauracion datetime,
    Tipo char(1), Recuperacion bit, IdBackup int
);

INSERT @Cadena
SELECT TOP (3) ROW_NUMBER() OVER (ORDER BY restore_history_id DESC),
       restore_history_id, restore_date, restore_type, [recovery], backup_set_id
FROM msdb.dbo.restorehistory
WHERE destination_database_name = N'AquaCallao_Recuperada'
ORDER BY restore_history_id DESC;

SELECT IdRestauracion, FechaRestauracion, Tipo, Recuperacion AS [Recovery], IdBackup
FROM @Cadena ORDER BY IdRestauracion;

DECLARE @CadenaEsperada TABLE (Orden int, Tipo char(1), Recuperacion bit, IdBackup int);
INSERT @CadenaEsperada VALUES (3,'D',0,@FullID),(2,'I',0,@DiffID),(1,'L',1,@LogID);

SELECT @Cantidad = COUNT(*)
FROM @Cadena C JOIN @CadenaEsperada E ON E.Orden = C.Orden AND E.Tipo = C.Tipo
    AND E.Recuperacion = C.Recuperacion AND E.IdBackup = C.IdBackup
JOIN msdb.dbo.backupset B ON B.backup_set_id = C.IdBackup
WHERE B.database_name = N'AquaCallao';

SELECT CASE WHEN @EtapaRecuperada <> 3 THEN N'CADENA COMPLETA NO EVALUADA'
            WHEN @Cantidad = 3 THEN N'OK: FULL + DIFERENCIAL + LOG'
            ELSE N'REVISAR HISTORIAL' END AS ValidacionRestauracion;

-- Inventario de objetos PA3 y PA4.
DECLARE @Objetos TABLE (Nombre sysname, TipoEsperado nvarchar(20), TipoSQL varchar(2));
INSERT @Objetos VALUES
    (N'dbo.Cliente',N'Tabla','U'),(N'dbo.Producto',N'Tabla','U'),
    (N'dbo.Cisterna',N'Tabla','U'),(N'dbo.CargaAgua',N'Tabla','U'),
    (N'dbo.Entrega',N'Tabla','U'),(N'dbo.AuditoriaEntrega',N'Tabla','U'),
    (N'dbo.usp_RegistrarCliente',N'Procedimiento','P'),
    (N'dbo.usp_RegistrarCarga',N'Procedimiento','P'),
    (N'dbo.Sp_RegistrarEntrega',N'Procedimiento','P'),
    (N'dbo.usp_ReporteEntregasPorSector',N'Procedimiento','P'),
    (N'dbo.fn_PorcentajeDisponibleCisterna',N'Funcion','FN'),
    (N'dbo.fn_EntregasPorSector',N'Funcion','IF'),
    (N'dbo.trg_Entrega_Auditoria',N'Trigger','TR');

SELECT O.Nombre AS NombreObjeto, O.TipoEsperado,
       CASE WHEN OBJECT_ID(N'AquaCallao.' + O.Nombre, O.TipoSQL) IS NULL THEN N'FALTA'
            ELSE N'PRESENTE' END AS Origen,
       CASE WHEN OBJECT_ID(N'AquaCallao_Recuperada.' + O.Nombre, O.TipoSQL) IS NULL THEN N'FALTA'
            ELSE N'PRESENTE' END AS Recuperada,
       CASE WHEN O.TipoSQL = 'TR' THEN
           CASE WHEN T1.is_disabled = 0 THEN N'HABILITADO' WHEN T1.is_disabled = 1 THEN N'DESHABILITADO' ELSE N'FALTA' END
       END AS TriggerOrigen,
       CASE WHEN O.TipoSQL = 'TR' THEN
           CASE WHEN T2.is_disabled = 0 THEN N'HABILITADO' WHEN T2.is_disabled = 1 THEN N'DESHABILITADO' ELSE N'FALTA' END
       END AS TriggerRecuperada
FROM @Objetos O
LEFT JOIN AquaCallao.sys.triggers T1 ON T1.object_id = OBJECT_ID(N'AquaCallao.' + O.Nombre, O.TipoSQL)
LEFT JOIN AquaCallao_Recuperada.sys.triggers T2 ON T2.object_id = OBJECT_ID(N'AquaCallao_Recuperada.' + O.Nombre, O.TipoSQL)
ORDER BY O.TipoEsperado, O.Nombre;

SELECT N'AquaCallao' AS BaseDatos, R.name AS Rol, U.name AS Usuario
FROM AquaCallao.sys.database_role_members RM
JOIN AquaCallao.sys.database_principals R ON R.principal_id = RM.role_principal_id
JOIN AquaCallao.sys.database_principals U ON U.principal_id = RM.member_principal_id
WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
UNION ALL
SELECT N'AquaCallao_Recuperada', R.name, U.name
FROM AquaCallao_Recuperada.sys.database_role_members RM
JOIN AquaCallao_Recuperada.sys.database_principals R ON R.principal_id = RM.role_principal_id
JOIN AquaCallao_Recuperada.sys.database_principals U ON U.principal_id = RM.member_principal_id
WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
ORDER BY BaseDatos, Rol, Usuario;

-- Integridad de la base recuperada.
DBCC CHECKDB (N'AquaCallao_Recuperada') WITH ALL_ERRORMSGS;

DROP TABLE #AC08Cisterna, #AC08Carga, #AC08Entrega, #AC08Auditoria, #AC08Esperado;
