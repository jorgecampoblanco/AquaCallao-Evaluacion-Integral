/*
   EVALUACION INTEGRAL - AQUACALLAO
   Archivo: 07_Restauracion.sql
   Responsable: Farid Alessandro Mori Barrientos

   Restauracion encadenada FULL + DIFFERENTIAL + LOG.
   Las posiciones FILE, nombres logicos y rutas deben obtenerse de
   06_InspeccionBackup.sql y 04C_HistorialBackup.sql. No asumirlos.
*/

USE master;
GO
SET NOCOUNT ON;

DECLARE @RutaCompleto nvarchar(4000) = N'C:\Backups\AquaCallao_Full.bak';
DECLARE @RutaDiferencial nvarchar(4000) = N'C:\Backups\AquaCallao_Diff.bak';
DECLARE @RutaLog nvarchar(4000) = N'C:\Backups\AquaCallao_Log.trn';

-- Completar con Position de HEADERONLY.
DECLARE @FileCompleto int = NULL;
DECLARE @FileDiferencial int = NULL;
DECLARE @FileLog int = NULL;

-- Completar con LogicalName de FILELISTONLY y rutas de destino validas.
DECLARE @LogicalDatos sysname = NULL;
DECLARE @LogicalLog sysname = NULL;
DECLARE @DestinoDatos nvarchar(4000) = N'C:\SQLData\AquaCallao_Recuperada.mdf';
DECLARE @DestinoLog nvarchar(4000) = N'C:\SQLData\AquaCallao_Recuperada_log.ldf';

IF DB_ID(N'AquaCallao') IS NULL
    THROW 51001, N'No existe la base de origen AquaCallao.', 1;

IF DB_ID(N'AquaCallao_Recuperada') IS NOT NULL
    THROW 51002, N'El destino AquaCallao_Recuperada ya existe. Revisarlo antes de continuar.', 1;

IF @FileCompleto IS NULL OR @FileDiferencial IS NULL OR @FileLog IS NULL
   OR @LogicalDatos IS NULL OR @LogicalLog IS NULL
    THROW 51003, N'Completar FILE y LogicalName con los resultados reales de HEADERONLY y FILELISTONLY.', 1;

IF @FileCompleto < 1 OR @FileDiferencial < 1 OR @FileLog < 1
    THROW 51004, N'Las posiciones FILE deben ser enteros positivos.', 1;

IF @RutaCompleto = N'' OR @RutaDiferencial = N'' OR @RutaLog = N''
    THROW 51005, N'Completar las rutas fisicas de los respaldos.', 1;

-- Inspeccionar los medios y revisar los resultados antes de restaurar.
RESTORE HEADERONLY FROM DISK = @RutaCompleto;
RESTORE FILELISTONLY FROM DISK = @RutaCompleto WITH FILE = 1;
RESTORE VERIFYONLY FROM DISK = @RutaCompleto WITH FILE = 1, CHECKSUM;

RESTORE HEADERONLY FROM DISK = @RutaDiferencial;
RESTORE VERIFYONLY FROM DISK = @RutaDiferencial WITH FILE = 1, CHECKSUM;

RESTORE HEADERONLY FROM DISK = @RutaLog;
RESTORE VERIFYONLY FROM DISK = @RutaLog WITH FILE = 1, CHECKSUM;
GO

/*
   VALIDACIONES MANUALES OBLIGATORIAS:
   1. Los tres medios pertenecen a AquaCallao.
   2. El FULL elegido es la base del diferencial, no COPY_ONLY.
   3. DifferentialBaseLSN y DifferentialBaseGUID del DIFF corresponden
      al FULL seleccionado.
   4. FirstLSN/LastLSN de LOG mantienen continuidad despues del DIFF.
   5. FILE es la Position real de HEADERONLY para cada medio.
   6. LogicalName sale de FILELISTONLY y las carpetas de destino existen.
   7. VERIFYONLY comprueba lectura, no garantiza por si solo una cadena valida.

   Una vez confirmada la informacion anterior, ejecutar las tres sentencias
   de restauracion siguientes sustituyendo los marcadores por los valores
   inspeccionados. No ejecutar las plantillas sin completar.
*/

-- PASO 1: restaurar FULL y mantener la base en NORECOVERY.
-- RESTORE DATABASE [AquaCallao_Recuperada]
-- FROM DISK = N'<RUTA_FULL>'
-- WITH FILE = <POSITION_FULL>,
--      MOVE N'<LOGICAL_DATA>' TO N'<DESTINO_MDF>',
--      MOVE N'<LOGICAL_LOG>' TO N'<DESTINO_LDF>',
--      NORECOVERY, STATS = 10;
-- GO

-- PASO 2: aplicar el diferencial correspondiente y mantener NORECOVERY.
-- RESTORE DATABASE [AquaCallao_Recuperada]
-- FROM DISK = N'<RUTA_DIFFERENTIAL>'
-- WITH FILE = <POSITION_DIFFERENTIAL>, NORECOVERY, STATS = 10;
-- GO

-- PASO 3: aplicar el LOG que continua la cadena y finalizar con RECOVERY.
-- RESTORE LOG [AquaCallao_Recuperada]
-- FROM DISK = N'<RUTA_LOG>'
-- WITH FILE = <POSITION_LOG>, RECOVERY, STATS = 10;
-- GO

/*
   Despues de completar la restauracion:
   - Verificar AquaCallao_Recuperada en estado ONLINE.
   - Ejecutar 08_Validacion.sql con @Etapa = 3.
   - Esperado: 1 carga / 1000 L; 3 entregas / 375 L; saldo 625 L;
     saldo calculado 625 L; diferencia 0.
   - Auditoria: 3 eventos INSERT y ningun UPDATE 300 -> 350.
*/
