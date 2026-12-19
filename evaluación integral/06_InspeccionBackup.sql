/*
   EVALUACION INTEGRAL - AQUACALLAO
   Archivo: 06_InspeccionBackup.sql
   Responsable: Farid Alessandro Mori Barrientos

   Inspeccion previa de los medios FULL, DIFFERENTIAL y LOG.
   IMPORTANTE:
   1. Primero ejecutar HEADERONLY y anotar la columna Position.
   2. Copiar las posiciones reales en las variables FILE de abajo.
   3. Volver a ejecutar el archivo para FILELISTONLY / VERIFYONLY.
   No se presupone FILE = 1: un medio puede contener varios conjuntos.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaCompleto nvarchar(4000) = N'C:\Backups\AquaCallao_Full.bak';
DECLARE @RutaDiferencial nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

-- Completar SOLO con Position obtenida de HEADERONLY para cada medio.
DECLARE @FileCompleto int = NULL;
DECLARE @FileDiferencial int = NULL;
DECLARE @FileLog int = NULL;

PRINT '=== 1. FULL: HEADERONLY (identificar Position y metadatos) ===';
RESTORE HEADERONLY FROM DISK = @RutaCompleto;

PRINT '=== 2. DIFFERENTIAL: HEADERONLY (identificar Position y base) ===';
RESTORE HEADERONLY FROM DISK = @RutaDiferencial;

PRINT '=== 3. LOG: HEADERONLY (identificar Position y LSN) ===';
RESTORE HEADERONLY FROM DISK = @RutaLog;
GO

/*
   DESPUES DE REVISAR HEADERONLY:
   Asignar @FileCompleto, @FileDiferencial y @FileLog con los valores reales.
   Ejecutar este segundo bloque. No copiar una Position de otro medio.
*/
DECLARE @RutaCompleto2 nvarchar(4000) = N'C:\Backups\AquaCallao_Full.bak';
DECLARE @RutaDiferencial2 nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
DECLARE @RutaLog2 nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

DECLARE @FileCompleto2 int = NULL;
DECLARE @FileDiferencial2 int = NULL;
DECLARE @FileLog2 int = NULL;
DECLARE @SQL nvarchar(max);

IF @FileCompleto2 IS NULL OR @FileDiferencial2 IS NULL OR @FileLog2 IS NULL
    THROW 51001, N'Complete las tres posiciones FILE con los valores reales de HEADERONLY y vuelva a ejecutar este bloque.', 1;

IF @FileCompleto2 < 1 OR @FileDiferencial2 < 1 OR @FileLog2 < 1
    THROW 51002, N'Las posiciones FILE deben ser enteros positivos.', 1;

PRINT '=== 4. FULL: FILELISTONLY ===';
SET @SQL = N'RESTORE FILELISTONLY FROM DISK = N''' +
           REPLACE(@RutaCompleto2, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileCompleto2) + N';';
EXEC sys.sp_executesql @SQL;

PRINT '=== 5. FULL: VERIFYONLY ===';
SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaCompleto2, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileCompleto2) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

PRINT '=== 6. DIFFERENTIAL: VERIFYONLY ===';
SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaDiferencial2, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileDiferencial2) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

PRINT '=== 7. LOG: VERIFYONLY ===';
SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaLog2, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileLog2) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

/*
   Revisar manualmente:
   - DatabaseName y BackupType: D = completo, I = diferencial, L = log.
   - Position es la posicion real que se asigna a FILE.
   - El FULL no debe ser COPY_ONLY y debe ser la base del diferencial.
   - DifferentialBaseLSN y DifferentialBaseGUID del DIFF deben corresponder
     al FULL seleccionado.
   - Revisar FirstLSN / LastLSN para la continuidad del LOG despues del DIFF.
   - Los LogicalName y Type del FULL se usan en MOVE del archivo 07.
   - VERIFYONLY comprueba legibilidad, pero no garantiza una cadena restaurable.
   - Si un medio contiene varios conjuntos, inspeccionar y verificar cada
     Position elegida; no asumir que la primera fila es la correcta.
*/
