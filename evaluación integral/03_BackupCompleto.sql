/*
   Respaldo completo de AquaCallao para la Evaluacion Integral.
   Ejecutar despues de 01_DatosPrueba.sql y 02_Configuracion.sql,
   cuando la cisterna de prueba tenga 1000 L cargados y 300 L entregados.
   Saldo esperado: 700 L.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaBackup NVARCHAR(260) = N'C:\Backups\AquaCallao_Full.bak';

IF DB_ID(N'AquaCallao') IS NULL
    THROW 50031, 'No existe la base de datos AquaCallao.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM sys.databases
    WHERE name = N'AquaCallao'
      AND state_desc = N'ONLINE'
      AND recovery_model_desc = N'FULL'
)
    THROW 50032, 'AquaCallao debe estar ONLINE y en modo FULL. Ejecutar 02_Configuracion.sql.', 1;

-- Confirmar que se esta respaldando el primer estado de la prueba.
IF NOT EXISTS (
    SELECT 1
    FROM AquaCallao.dbo.Cisterna
    WHERE CisternaID = 1 AND SaldoLitros = 700
)
    THROW 50033, 'La cisterna 1 no tiene el saldo esperado de 700 L.', 1;

IF (SELECT COUNT(*) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1
   OR (SELECT ISNULL(SUM(Litros), 0) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1000
   OR (SELECT COUNT(*) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 1
   OR (SELECT ISNULL(SUM(Litros), 0) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 300
    THROW 50034, 'El estado de AquaCallao no corresponde al primer respaldo (carga 1000 L y entrega 300 L).', 1;

BACKUP DATABASE AquaCallao
TO DISK = @RutaBackup
WITH
    INIT,
    CHECKSUM,
    STATS = 10,
    NAME = N'AquaCallao - Respaldo completo inicial';

-- Confirmar el registro del respaldo generado.
SELECT TOP (1)
    database_name AS BaseDatos,
    type AS TipoCodigo,
    backup_start_date AS Inicio,
    backup_finish_date AS Fin,
    first_lsn AS FirstLSN,
    last_lsn AS LastLSN,
    checkpoint_lsn AS CheckpointLSN,
    is_copy_only AS EsCopyOnly,
    physical_device_name AS Archivo
FROM msdb.dbo.backupset AS bs
INNER JOIN msdb.dbo.backupmediafamily AS bmf
    ON bs.media_set_id = bmf.media_set_id
WHERE bs.database_name = N'AquaCallao'
  AND bs.type = 'D'
ORDER BY bs.backup_finish_date DESC;
GO
