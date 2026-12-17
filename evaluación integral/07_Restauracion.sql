/* =====================================================================
   EVALUACIÓN INTEGRAL - AQUACALLAO
   Archivo: 07_Restauracion.sql
   Responsable: Farid Alessandro Mori Barrientos
   Objetivo: Restaurar el respaldo completo en un destino nuevo,
             verificar el estado de los datos y comprobar permisos.
   Evidencias: 09_restauracion.png y 10_permisos.png
   ===================================================================== */

USE master;
GO

-- 1. Verificar que el nombre de destino esté libre
SELECT name, state_desc, create_date
FROM sys.databases
WHERE name IN ('AquaCallao', 'AquaCallao_EF_Restaurada');
GO

-- 2. Restaurar en un nuevo destino (ajustar ruta, FILE y LogicalName según FILELISTONLY)
RESTORE DATABASE AquaCallao_EF_Restaurada
FROM DISK = N'C:\Backups\AquaCallao_Full.bak'
WITH
    FILE = 1, -- Posición del respaldo completo en el archivo
    MOVE N'AquaCallao'     TO N'C:\SQLData\AquaCallao_EF_Restaurada.mdf',
    MOVE N'AquaCallao_log' TO N'C:\SQLData\AquaCallao_EF_Restaurada_log.ldf',
    RECOVERY,
    STATS = 10;
GO

-- 3. Confirmar que la base restaurada está ONLINE y en el punto esperado (300 L / 700 L)
SELECT name, state_desc, recovery_model_desc
FROM sys.databases
WHERE name = 'AquaCallao_EF_Restaurada';
GO

USE AquaCallao_EF_Restaurada;
GO

SELECT 
    DB_NAME() AS BaseActual,
    e.EntregaID,
    e.CisternaID,
    e.Litros AS LitrosEntregaObjetivo,
    c.SaldoLitros AS SaldoCisterna,
    e.FechaEntrega
FROM dbo.Entrega e
INNER JOIN dbo.Cisterna c ON c.CisternaID = e.CisternaID;
GO

/* ---------------------------------------------------------------------
   4. COMPROBACIÓN DE PERMISOS (Evidencia: 10_permisos.png)
      Usamos un usuario sin login (WITHOUT LOGIN) para no incluir
      contraseñas literales en el repositorio público.
   --------------------------------------------------------------------- */
USE AquaCallao_EF_Restaurada;
GO

-- Si ya existe el rol de auditoría (rol_auditor_reportes) de PA4, se asigna;
-- de lo contrario, se prueba con permisos explícitos de lectura.
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'usr_prueba_lectura')
BEGIN
    CREATE USER usr_prueba_lectura WITHOUT LOGIN;
    GRANT SELECT ON dbo.Entrega TO usr_prueba_lectura;
    DENY UPDATE ON dbo.Entrega TO usr_prueba_lectura;
END
GO

-- Ejecutar verificación suplantando al usuario de prueba
EXECUTE AS USER = 'usr_prueba_lectura';

SELECT 
    USER_NAME() AS UsuarioActual,
    DB_NAME()   AS BaseActual,
    HAS_PERMS_BY_NAME('dbo.Entrega', 'OBJECT', 'SELECT') AS PuedeLeer_SELECT,
    HAS_PERMS_BY_NAME('dbo.Entrega', 'OBJECT', 'UPDATE') AS PuedeModificar_UPDATE;

-- Lectura permitida (debe mostrar las filas)
SELECT TOP 5 EntregaID, CisternaID, Litros, FechaEntrega
FROM dbo.Entrega;

REVERT;
GO