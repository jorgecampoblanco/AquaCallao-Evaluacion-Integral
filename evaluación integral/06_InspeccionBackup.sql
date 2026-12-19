/*
   EVALUACION INTEGRAL - AQUACALLAO
   Archivo: 06_InspeccionBackup.sql
   Responsable: Farid Alessandro Mori Barrientos
   Objetivo: inspeccionar los respaldos completo, diferencial y del log
             antes de restaurar el conjunto seleccionado.
*/

USE master;
GO
SET NOCOUNT ON;

-- Ajustar las rutas si los respaldos se guardaron en otra carpeta.
DECLARE @RutaCompleto nvarchar(4000) = N'C:\Backups\AquaCallao_Full.bak';
DECLARE @RutaDiferencial nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

PRINT '=== 1. RESPALDO COMPLETO: HEADERONLY ===';
RESTORE HEADERONLY FROM DISK = @RutaCompleto;
PRINT '=== 2. RESPALDO COMPLETO: FILELISTONLY ===';
RESTORE FILELISTONLY FROM DISK = @RutaCompleto WITH FILE = 1;
PRINT '=== 3. RESPALDO COMPLETO: VERIFYONLY ===';
RESTORE VERIFYONLY FROM DISK = @RutaCompleto WITH FILE = 1, CHECKSUM;
GO

DECLARE @RutaDiferencial nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
PRINT '=== 4. RESPALDO DIFERENCIAL: HEADERONLY ===';
RESTORE HEADERONLY FROM DISK = @RutaDiferencial;
PRINT '=== 5. RESPALDO DIFERENCIAL: VERIFYONLY ===';
RESTORE VERIFYONLY FROM DISK = @RutaDiferencial WITH FILE = 1, CHECKSUM;
GO

DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';
PRINT '=== 6. RESPALDO DEL LOG: HEADERONLY ===';
RESTORE HEADERONLY FROM DISK = @RutaLog;
PRINT '=== 7. RESPALDO DEL LOG: VERIFYONLY ===';
RESTORE VERIFYONLY FROM DISK = @RutaLog WITH FILE = 1, CHECKSUM;
GO

/*
   Revisar los resultados:
   - DatabaseName y BackupType: D = completo, I = diferencial, L = log.
   - Position: posicion del conjunto dentro del medio; se usa en FILE.
   - FirstLSN, LastLSN, CheckpointLSN y DatabaseBackupLSN.
   - DifferentialBaseLSN / DifferentialBaseGUID para el diferencial.
   - LogicalName y Type del respaldo completo para configurar MOVE.
   - VERIFYONLY debe terminar sin errores.

   La inspeccion confirma que cada conjunto se puede leer; no demuestra por
   si sola que el diferencial y el log formen una cadena restaurable. Para
   eso hay que comparar la base diferencial y los LSN con el historial.
*/
