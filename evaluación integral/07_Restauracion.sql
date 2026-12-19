/*
   EVALUACION INTEGRAL - AQUACALLAO
   Archivo: 07_Restauracion.sql
   Responsable: Farid Alessandro Mori Barrientos

   Restauracion encadenada FULL + DIFFERENTIAL + LOG.
   Antes de ejecutar:
   - Completar rutas, FILE reales y LogicalName obtenidos de 06.
   - Confirmar DifferentialBaseLSN / GUID y continuidad de LSN.
   - Confirmar que las carpetas de destino existen y son accesibles por SQL Server.
   - Ejecutar el archivo completo una sola vez sobre una instancia preparada.
   Este script NO inventa posiciones ni nombres logicos.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @BaseDestino sysname = N'AquaCallao_Recuperada';

DECLARE @RutaCompleto nvarchar(4000) = N'C:\Backups\AquaCallao_Full.bak';
DECLARE @RutaDiferencial nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

-- Sustituir NULL por Position real de HEADERONLY para cada medio.
DECLARE @FileCompleto int = NULL;
DECLARE @FileDiferencial int = NULL;
DECLARE @FileLog int = NULL;

-- Sustituir por LogicalName real de FILELISTONLY del respaldo FULL.
DECLARE @LogicalDatos sysname = NULL;
DECLARE @LogicalLog sysname = NULL;

-- Rutas fisicas NUEVAS para los archivos de la base recuperada.
DECLARE @DestinoDatos nvarchar(4000) = N'C:\SQLData\AquaCallao_Recuperada.mdf';
DECLARE @DestinoLog nvarchar(4000) = N'C:\SQLData\AquaCallao_Recuperada_log.ldf';

DECLARE @SQL nvarchar(max);

IF DB_ID(@BaseDestino) IS NOT NULL
    THROW 51001, N'La base destino ya existe. No se sobrescribira; revise y prepare el destino antes de continuar.', 1;

IF @FileCompleto IS NULL OR @FileDiferencial IS NULL OR @FileLog IS NULL
   OR @LogicalDatos IS NULL OR @LogicalLog IS NULL
    THROW 51002, N'Complete FILE y LogicalName con los resultados reales de HEADERONLY y FILELISTONLY.', 1;

IF @FileCompleto < 1 OR @FileDiferencial < 1 OR @FileLog < 1
    THROW 51003, N'Las posiciones FILE deben ser enteros positivos.', 1;

IF NULLIF(@RutaCompleto, N'') IS NULL
   OR NULLIF(@RutaDiferencial, N'') IS NULL
   OR NULLIF(@RutaLog, N'') IS NULL
   OR NULLIF(@DestinoDatos, N'') IS NULL
   OR NULLIF(@DestinoLog, N'') IS NULL
    THROW 51004, N'Las rutas de respaldo y destino son obligatorias.', 1;

IF @LogicalDatos = @LogicalLog
    THROW 51005, N'Los nombres logicos de datos y log deben ser distintos.', 1;

/*
   VERIFICACION DE LECTURA CON LOS FILE REALES.
   La inspeccion de metadatos y la correspondencia de LSN/backup base
   siguen siendo una comprobacion manual obligatoria antes de continuar.
*/
SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaCompleto, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileCompleto) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaDiferencial, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileDiferencial) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

SET @SQL = N'RESTORE VERIFYONLY FROM DISK = N''' +
           REPLACE(@RutaLog, N'''', N'''''') +
           N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileLog) + N', CHECKSUM;';
EXEC sys.sp_executesql @SQL;

/*
   VALIDACIONES MANUALES OBLIGATORIAS ANTES DE RESTAURAR:
   1. Los tres medios corresponden a AquaCallao.
   2. El FULL seleccionado es completo y no COPY_ONLY.
   3. DifferentialBaseLSN y DifferentialBaseGUID del DIFF corresponden
      al FULL elegido.
   4. El LOG seleccionado continua la cadena despues del diferencial.
   5. Las posiciones FILE son las Position reales de HEADERONLY.
   6. LogicalName procede de FILELISTONLY y las rutas MOVE son validas.
   Si cualquiera de estas comprobaciones no se cumple, DETENERSE.
*/

-- PASO 1: FULL con NORECOVERY para permitir aplicar el diferencial.
SET @SQL = N'RESTORE DATABASE ' + QUOTENAME(@BaseDestino) +
    N' FROM DISK = N''' + REPLACE(@RutaCompleto, N'''', N'''''') +
    N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileCompleto) +
    N', MOVE N''' + REPLACE(@LogicalDatos, N'''', N'''''') +
    N''' TO N''' + REPLACE(@DestinoDatos, N'''', N'''''') +
    N''', MOVE N''' + REPLACE(@LogicalLog, N'''', N'''''') +
    N''' TO N''' + REPLACE(@DestinoLog, N'''', N'''''') +
    N''', NORECOVERY, STATS = 10;';
EXEC sys.sp_executesql @SQL;

-- PASO 2: diferencial correspondiente, manteniendo NORECOVERY.
SET @SQL = N'RESTORE DATABASE ' + QUOTENAME(@BaseDestino) +
    N' FROM DISK = N''' + REPLACE(@RutaDiferencial, N'''', N'''''') +
    N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileDiferencial) +
    N', NORECOVERY, STATS = 10;';
EXEC sys.sp_executesql @SQL;

-- PASO 3: LOG que continua la cadena; RECOVERY deja la base ONLINE.
SET @SQL = N'RESTORE LOG ' + QUOTENAME(@BaseDestino) +
    N' FROM DISK = N''' + REPLACE(@RutaLog, N'''', N'''''') +
    N''' WITH FILE = ' + CONVERT(nvarchar(12), @FileLog) +
    N', RECOVERY, STATS = 10;';
EXEC sys.sp_executesql @SQL;

-- Comprobar que el destino quedo ONLINE.
SELECT name AS BaseDatos, state_desc AS Estado
FROM sys.databases
WHERE name = @BaseDestino;

/*
   Resultado esperado despues de la cadena:
   - AquaCallao_Recuperada en estado ONLINE.
   - Ejecutar 08_Validacion.sql sobre el destino con @Etapa = 3.
   - 1 carga / 1000 L; 3 entregas / 375 L; saldo 625 L;
     saldo calculado 625 L; diferencia 0.
   - Auditoria: 3 INSERT y ningun UPDATE 300 -> 350.

   IMPORTANTE: VERIFYONLY no valida por si solo la relacion FULL/DIFF/LOG.
   No ejecutar la restauracion hasta confirmar manualmente la metadata y LSN.
*/
GO
