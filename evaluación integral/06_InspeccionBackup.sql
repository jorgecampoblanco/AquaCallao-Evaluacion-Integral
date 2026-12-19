/* AquaCallao - Evaluacion Integral
   Farid - 06_InspeccionBackup.sql
   Inspeccion de respaldos. No restaura bases de datos.
   Ejecutar el archivo completo en la misma instancia. */
USE master;
GO
DECLARE @RutaFull nvarchar(4000),
        @RutaDiff nvarchar(4000),
        @RutaLog nvarchar(4000);

SELECT @RutaFull = M.physical_device_name
FROM msdb.dbo.backupset B
JOIN msdb.dbo.backupmediafamily M ON B.media_set_id = M.media_set_id
WHERE B.backup_set_id = 1003;

SELECT @RutaDiff = M.physical_device_name
FROM msdb.dbo.backupset B
JOIN msdb.dbo.backupmediafamily M ON B.media_set_id = M.media_set_id
WHERE B.backup_set_id = 1004;

SELECT @RutaLog = M.physical_device_name
FROM msdb.dbo.backupset B
JOIN msdb.dbo.backupmediafamily M ON B.media_set_id = M.media_set_id
WHERE B.backup_set_id = 1005;

IF @RutaFull IS NULL OR @RutaDiff IS NULL OR @RutaLog IS NULL
BEGIN
    RAISERROR('No se encontraron los tres respaldos en msdb.', 16, 1);
    RETURN;
END;

PRINT '1. Cabecera FULL';
RESTORE HEADERONLY FROM DISK = @RutaFull;
PRINT '2. Cabecera DIFERENCIAL';
RESTORE HEADERONLY FROM DISK = @RutaDiff;
PRINT '3. Cabecera LOG';
RESTORE HEADERONLY FROM DISK = @RutaLog;
PRINT '4. Archivos logicos del FULL';
RESTORE FILELISTONLY FROM DISK = @RutaFull WITH FILE = 1;
PRINT '5. Verificacion FULL';
RESTORE VERIFYONLY FROM DISK = @RutaFull WITH FILE = 1, CHECKSUM;
PRINT '6. Verificacion DIFERENCIAL';
RESTORE VERIFYONLY FROM DISK = @RutaDiff WITH FILE = 1, CHECKSUM;
PRINT '7. Verificacion LOG';
RESTORE VERIFYONLY FROM DISK = @RutaLog WITH FILE = 1, CHECKSUM;
GO
