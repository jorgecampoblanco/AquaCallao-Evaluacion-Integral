/*
   Respaldo diferencial de AquaCallao para la Evaluacion Integral.
   Ejecutar despues de la segunda entrega adicional de 50 L y despues
   de 03_BackupCompleto.sql.
   Estado esperado: 2 entregas, 350 L entregados y saldo de 650 L.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaBackup NVARCHAR(260) = N'C:\Backups\AquaCallao_Diff.bak';

IF DB_ID(N'AquaCallao') IS NULL
    THROW 50041, 'No existe la base de datos AquaCallao.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM sys.databases
    WHERE name = N'AquaCallao'
      AND state_desc = N'ONLINE'
      AND recovery_model_desc = N'FULL'
)
    THROW 50042, 'AquaCallao debe estar ONLINE y en modo FULL. Ejecutar 02_Configuracion.sql.', 1;

-- El diferencial requiere un respaldo completo previo que sirva como base.
IF NOT EXISTS (
    SELECT 1
    FROM msdb.dbo.backupset
    WHERE database_name = N'AquaCallao'
      AND type = 'D'
      AND is_copy_only = 0
)
    THROW 50043, 'No existe un respaldo completo base. Ejecutar 03_BackupCompleto.sql primero.', 1;

-- Confirmar que la segunda entrega ya fue registrada y el saldo es 650 L.
IF NOT EXISTS (
    SELECT 1
    FROM AquaCallao.dbo.Cisterna
    WHERE CisternaID = 1 AND SaldoLitros = 650
)
    THROW 50044, 'La cisterna 1 no tiene el saldo esperado de 650 L.', 1;

IF (SELECT COUNT(*) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1
   OR (SELECT ISNULL(SUM(Litros), 0) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1000
   OR (SELECT COUNT(*) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 2
   OR (SELECT ISNULL(SUM(Litros), 0) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 350
    THROW 50045, 'El estado no corresponde al diferencial (2 entregas por 350 L en total).', 1;

BACKUP DATABASE AquaCallao
TO DISK = @RutaBackup
WITH
    DIFFERENTIAL,
    INIT,
    CHECKSUM,
    STATS = 10,
    NAME = N'AquaCallao - Respaldo diferencial despues de segunda entrega';

-- Mostrar el diferencial y su base registrada por SQL Server.
SELECT TOP (1)
    bs.database_name AS BaseDatos,
    bs.type AS TipoCodigo,
    bs.backup_start_date AS Inicio,
    bs.backup_finish_date AS Fin,
    bs.first_lsn AS FirstLSN,
    bs.last_lsn AS LastLSN,
    bs.database_backup_lsn AS DatabaseBackupLSN,
    bs.differential_base_lsn AS DifferentialBaseLSN,
    bs.differential_base_guid AS DifferentialBaseGUID,
    bmf.physical_device_name AS Archivo
FROM msdb.dbo.backupset AS bs
INNER JOIN msdb.dbo.backupmediafamily AS bmf
    ON bs.media_set_id = bmf.media_set_id
WHERE bs.database_name = N'AquaCallao'
  AND bs.type = 'I'
ORDER BY bs.backup_finish_date DESC;
GO
