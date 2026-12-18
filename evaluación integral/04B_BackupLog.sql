/* 
   Ejecutar el respaldo del log de transacciones después de
   la entrega adicional de 25 L (saldo esperado: 625 L) y
   antes de simular el incidente.
   Evidencia:   05_respaldo_log.png
 */

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaLog NVARCHAR(260) = N'C:\Backups\AquaCallao_Log.trn';

-- 1. Verificar que la base exista y esté en modo FULL
IF NOT EXISTS (
    SELECT 1
    FROM sys.databases
    WHERE name = N'AquaCallao' AND recovery_model_desc = N'FULL'
)
    THROW 50022, 'AquaCallao no existe o no está en modo FULL. Ejecutar 02_Configuracion.sql primero.', 1;

-- 2. Verificar que exista al menos un respaldo completo previo (requisito de cadena de log)
IF NOT EXISTS (
    SELECT 1
    FROM msdb.dbo.backupset
    WHERE database_name = N'AquaCallao' AND type = 'D'
)
    THROW 50023, 'No existe un respaldo completo previo para AquaCallao. Ejecutar 03_BackupCompleto.sql primero.', 1;

-- 3. Ejecutar el respaldo del log de transacciones
BACKUP LOG AquaCallao
TO DISK = @RutaLog
WITH
    INIT,
    CHECKSUM,
    STATS = 10,
    NAME = N'AquaCallao - Backup Log antes del incidente';
GO

-- 4. Control tabular de saldos basado en pa4/03_Cursores.sql (esperado: 625 L)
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
    CONCAT(SaldoLitros, ' L / ', CapacidadLitros, ' L') AS ResumenVolumetrico,
    CASE WHEN SaldoLitros = 625 THEN 'OK (625 L)' ELSE 'REVISAR' END AS ControlSaldo
FROM dbo.Cisterna
ORDER BY CisternaID ASC;
GO