/* =====================================================================
   EVALUACIÓN INTEGRAL - AQUACALLAO
   Archivo: 06_InspeccionBackup.sql
   Responsable: Farid Alessandro Mori Barrientos
   Objetivo: Inspeccionar encabezado, archivos lógicos e integridad
             del respaldo completo antes de la restauración.
   Evidencia: 08_inspeccion.png
   ===================================================================== */

USE master;
GO

-- Ajustar la ruta al archivo .bak real entregado por Andy
DECLARE @RutaBackupCompleto NVARCHAR(260) = N'C:\Backups\AquaCallao_Full.bak';

PRINT '=== 1. RESTORE HEADERONLY: Metadatos y conjuntos de respaldo ===';
RESTORE HEADERONLY
FROM DISK = @RutaBackupCompleto;
GO

DECLARE @RutaBackupCompleto NVARCHAR(260) = N'C:\Backups\AquaCallao_Full.bak';

PRINT '=== 2. RESTORE FILELISTONLY: Nombres lógicos y rutas físicas ===';
-- Anotar el valor de LogicalName para los archivos de Datos (D) y Log (L)
RESTORE FILELISTONLY
FROM DISK = @RutaBackupCompleto;
GO

DECLARE @RutaBackupCompleto NVARCHAR(260) = N'C:\Backups\AquaCallao_Full.bak';

PRINT '=== 3. RESTORE VERIFYONLY: Verificación de integridad (checksum) ===';
RESTORE VERIFYONLY
FROM DISK = @RutaBackupCompleto
WITH CHECKSUM;
GO