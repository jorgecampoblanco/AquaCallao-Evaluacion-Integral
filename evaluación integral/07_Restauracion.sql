/*
   EVALUACION INTEGRAL - AQUACALLAO
   Archivo: 07_Restauracion.sql
   Responsable: Farid Alessandro Mori Barrientos
   Objetivo: restaurar el respaldo completo en un destino independiente,
             comprobar que quede ONLINE y revisar objetos y permisos.

   Alcance minimo del plan: restauracion del completo (300 L entregados,
   saldo de 700 L). La restauracion diferencial y del log son alternativas
   tecnicas que solo se deben ejecutar si se acuerda una prueba adicional.
*/

USE master;
GO
SET NOCOUNT ON;

-- Configuracion confirmada manualmente con HEADERONLY y FILELISTONLY:
-- ajustar FILE, LogicalName y rutas si los resultados de la instancia difieren.
IF DB_ID(N'AquaCallao') IS NULL
    THROW 51001, N'No existe la base de origen AquaCallao en esta instancia.', 1;

IF DB_ID(N'AquaCallao_EF_Restaurada') IS NOT NULL
    THROW 51002, N'El destino AquaCallao_EF_Restaurada ya existe. No se sobrescribira; revisar o eliminarlo manualmente si corresponde.', 1;

-- Comprobar el conjunto y revisar LogicalName con FILELISTONLY.
RESTORE HEADERONLY
FROM DISK = N'C:\Backups\AquaCallao_Full.bak';

RESTORE FILELISTONLY
FROM DISK = N'C:\Backups\AquaCallao_Full.bak'
WITH FILE = 1;

RESTORE VERIFYONLY
FROM DISK = N'C:\Backups\AquaCallao_Full.bak'
WITH FILE = 1, CHECKSUM;
GO

/*
   Antes de ejecutar RESTORE DATABASE:
   1. Confirmar que Position sea 1 (o ajustar FILE).
   2. Confirmar LogicalName de datos y log en FILELISTONLY.
   3. Confirmar que C:\SQLData exista y que el servicio SQL Server pueda escribir.
   4. Si LogicalName difiere de AquaCallao / AquaCallao_log, reemplazarlo abajo.
*/

RESTORE DATABASE [AquaCallao_EF_Restaurada]
FROM DISK = N'C:\Backups\AquaCallao_Full.bak'
WITH
    FILE = 1,
    MOVE N'AquaCallao'     TO N'C:\SQLData\AquaCallao_EF_Restaurada.mdf',
    MOVE N'AquaCallao_log' TO N'C:\SQLData\AquaCallao_EF_Restaurada_log.ldf',
    RECOVERY,
    STATS = 10;
GO

-- Confirmar que el destino se encuentre disponible.
SELECT
    name AS BaseDatos,
    state_desc AS Estado,
    recovery_model_desc AS ModeloRecuperacion
FROM sys.databases
WHERE name = N'AquaCallao_EF_Restaurada';
GO

USE AquaCallao_EF_Restaurada;
GO

-- Estado recuperado del respaldo completo: 1 entrega de 300 L y saldo 700 L.
SELECT
    DB_NAME() AS BaseDatos,
    c.CisternaID,
    c.Placa,
    c.SaldoLitros AS SaldoRegistrado,
    COUNT(e.EntregaID) AS CantidadEntregas,
    COALESCE(SUM(e.Litros), 0) AS LitrosEntregados,
    (SELECT COALESCE(SUM(ca.Litros), 0)
     FROM dbo.CargaAgua AS ca
     WHERE ca.CisternaID = c.CisternaID) AS LitrosCargados
FROM dbo.Cisterna AS c
LEFT JOIN dbo.Entrega AS e
    ON e.CisternaID = c.CisternaID
WHERE c.Placa = 'ABC-123'
GROUP BY c.CisternaID, c.Placa, c.SaldoLitros;

SELECT
    DB_NAME() AS BaseDatos,
    EntregaID,
    ClienteID,
    CisternaID,
    ProductoID,
    Litros,
    FechaEntrega
FROM dbo.Entrega
WHERE CisternaID = (SELECT CisternaID FROM dbo.Cisterna WHERE Placa = 'ABC-123')
ORDER BY EntregaID;
GO

-- Consultar los usuarios y roles que ya venian dentro del respaldo.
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
    u.name AS UsuarioBase,
    s.name AS LoginAsociado,
    CASE WHEN s.sid IS NULL THEN N'Sin login asociado en esta instancia'
         ELSE N'Login asociado' END AS EstadoLogin
FROM sys.database_principals AS u
LEFT JOIN master.sys.server_principals AS s
    ON s.sid = u.sid
WHERE u.name IN (N'usr_operador', N'usr_gestor', N'usr_auditor');
GO

/*
   Prueba controlada de permisos:
   - Se crea un usuario SIN LOGIN para no guardar credenciales.
   - Puede leer dbo.Entrega.
   - No puede modificar dbo.Cisterna.
   Esta prueba verifica permisos en la copia restaurada; no sustituye
   la consulta anterior que identifica usuarios/roles recuperados.
*/
IF NOT EXISTS
(
    SELECT 1
    FROM sys.database_principals
    WHERE name = N'usr_prueba_lectura'
)
    CREATE USER usr_prueba_lectura WITHOUT LOGIN;
GO

-- Se aplican siempre, incluso si el usuario ya existia.
GRANT SELECT ON OBJECT::dbo.Entrega TO usr_prueba_lectura;
DENY UPDATE ON OBJECT::dbo.Cisterna TO usr_prueba_lectura;
GO

EXECUTE AS USER = N'usr_prueba_lectura';

SELECT
    USER_NAME() AS UsuarioEvaluado,
    DB_NAME() AS BaseDatos,
    HAS_PERMS_BY_NAME(N'dbo.Entrega', N'OBJECT', N'SELECT') AS PuedeLeerEntrega,
    HAS_PERMS_BY_NAME(N'dbo.Cisterna', N'OBJECT', N'UPDATE') AS PuedeActualizarCisterna;

-- Lectura permitida.
SELECT TOP (5)
    EntregaID, CisternaID, Litros, FechaEntrega
FROM dbo.Entrega
ORDER BY EntregaID;

REVERT;
GO
