/*
   Respaldo del log de transacciones de AquaCallao.
   Ejecutar despues de la tercera entrega (25 L adicionales)
   y antes de ejecutar 05_Contingencia.sql.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

IF DB_ID(N'AquaCallao') IS NULL
    THROW 50022, N'No existe la base de datos AquaCallao.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM sys.databases
    WHERE name = N'AquaCallao'
      AND state_desc = N'ONLINE'
      AND recovery_model_desc = N'FULL'
)
    THROW 50023, N'AquaCallao debe estar ONLINE y en modo FULL.', 1;

IF @@TRANCOUNT <> 0
    THROW 50024, N'Hay una transaccion abierta. Confirmar o revertir antes del respaldo del log.', 1;

IF NOT EXISTS
(
    SELECT 1
    FROM msdb.dbo.backupset
    WHERE database_name = N'AquaCallao'
      AND type = 'D'
      AND is_copy_only = 0
)
    THROW 50025, N'No existe un respaldo completo base para la cadena de respaldos.', 1;

-- Confirmar el estado previo al incidente: 1 carga de 1000 L,
-- 3 entregas por 375 L y saldo registrado de 625 L.
IF NOT EXISTS
(
    SELECT 1
    FROM AquaCallao.dbo.Cisterna
    WHERE CisternaID = 1
      AND SaldoLitros = 625
)
    THROW 50026, N'La cisterna 1 no tiene el saldo esperado de 625 L.', 1;

IF (SELECT COUNT(*) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1
   OR (SELECT COALESCE(SUM(Litros), 0) FROM AquaCallao.dbo.CargaAgua WHERE CisternaID = 1) <> 1000
   OR (SELECT COUNT(*) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 3
   OR (SELECT COALESCE(SUM(Litros), 0) FROM AquaCallao.dbo.Entrega WHERE CisternaID = 1) <> 375
    THROW 50027, N'El estado no corresponde al respaldo del log: se esperan 3 entregas por 375 L.', 1;

-- El log se respalda antes de la contingencia.
IF EXISTS
(
    SELECT 1
    FROM AquaCallao.dbo.Entrega
    WHERE CisternaID = 1
      AND Litros = 350
)
    THROW 50028, N'La contingencia ya parece aplicada. No generar el log previo al incidente.', 1;

BACKUP LOG AquaCallao
TO DISK = @RutaLog
WITH
    INIT,
    CHECKSUM,
    STATS = 10,
    NAME = N'AquaCallao - Backup Log antes del incidente';
GO

-- Confirmar el saldo y consultar el registro generado.
USE AquaCallao;
GO

SELECT
    DB_NAME() AS BaseDatos,
    SYSDATETIME() AS HoraControlPostLog,
    CisternaID,
    Placa,
    SaldoLitros,
    CapacidadLitros,
    Estado,
    CASE WHEN SaldoLitros = 625
         THEN N'OK (625 L)' ELSE N'REVISAR' END AS ControlSaldo
FROM dbo.Cisterna
WHERE CisternaID = 1;
GO

USE msdb;
GO

SELECT TOP (1)
    bs.database_name AS BaseDatos,
    bs.type AS TipoCodigo,
    bs.backup_start_date AS Inicio,
    bs.backup_finish_date AS Fin,
    bs.first_lsn AS FirstLSN,
    bs.last_lsn AS LastLSN,
    bs.database_backup_lsn AS DatabaseBackupLSN,
    bs.position AS Posicion,
    bmf.physical_device_name AS ArchivoFisico
FROM dbo.backupset AS bs
INNER JOIN dbo.backupmediafamily AS bmf
    ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'AquaCallao'
  AND bs.type = 'L'
ORDER BY bs.backup_finish_date DESC;
GO
