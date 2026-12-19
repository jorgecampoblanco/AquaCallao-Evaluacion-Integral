USE master;
SET NOCOUNT ON;

DECLARE @Base sysname = N'AquaCallao';
DECLARE @AutorizarBackup bit = 0;
DECLARE @IdFull int = 1003, @IdDiff int = 1004, @IdLog int = 1005;
DECLARE @Ruta nvarchar(4000), @Posicion int, @Cantidad int;
DECLARE @Carpeta nvarchar(260), @Nombre nvarchar(128);
DECLARE @Modelo nvarchar(60);

SELECT @Modelo = recovery_model_desc
FROM sys.databases WHERE name = @Base AND state_desc = N'ONLINE';

IF ISNULL(@Modelo, N'') <> N'FULL'
BEGIN
    RAISERROR(N'La base debe existir, estar ONLINE y tener modelo FULL.', 16, 1);
    RETURN;
END;

SELECT name AS BaseDatos, state_desc AS Estado,
       recovery_model_desc AS ModeloRecuperacion, log_reuse_wait_desc AS ReutilizacionLog
FROM sys.databases WHERE name = @Base;

IF ISNULL(@AutorizarBackup, 0) = 0
BEGIN
    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
    WHERE B.backup_set_id = @IdLog AND B.database_name = @Base
      AND B.[type] = 'L' AND M.device_type = 2
      AND B.has_backup_checksums = 1 AND B.is_damaged = 0;

    IF @Cantidad <> 1
    BEGIN
        RAISERROR(N'No se encontro un respaldo LOG valido de un solo medio.', 16, 1);
        RETURN;
    END;

    SELECT @Ruta = M.physical_device_name, @Posicion = B.[position]
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
    WHERE B.backup_set_id = @IdLog AND M.device_type = 2;

    BEGIN TRY
        RESTORE VERIFYONLY FROM DISK = @Ruta WITH FILE = @Posicion, CHECKSUM, STOP_ON_ERROR;
    END TRY
    BEGIN CATCH
        SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS Mensaje;
        RETURN;
    END CATCH;

    SELECT B.backup_set_id AS IDBackup, B.database_name AS BaseDatos,
           B.[type] AS Tipo, B.backup_start_date AS Inicio, B.backup_finish_date AS Fin,
           B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN,
           B.has_backup_checksums AS TieneChecksum, B.[position] AS Posicion,
           M.physical_device_name AS Archivo
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON B.media_set_id = M.media_set_id
    WHERE B.backup_set_id = @IdLog;

    SELECT N'LOG historico verificado; no se genero un nuevo respaldo.' AS Resultado;
    RETURN;
END;

IF @Base <> N'AquaCallao_Laboratorio' OR @@TRANCOUNT <> 0
BEGIN
    RAISERROR(N'La generacion de LOG solo se permite en el laboratorio autorizado.', 16, 1);
    RETURN;
END;

IF EXISTS (SELECT 1 FROM sys.databases WHERE name = @Base AND is_read_only = 1)
BEGIN
    RAISERROR(N'La base de laboratorio debe permitir escritura.', 16, 1);
    RETURN;
END;

SELECT @Cantidad = COUNT(*)
FROM msdb.dbo.backupset F
JOIN msdb.dbo.backupset D ON D.differential_base_guid = F.backup_set_uuid
JOIN sys.database_recovery_status R ON R.database_id = DB_ID(@Base)
WHERE F.backup_set_id = @IdFull AND D.backup_set_id = @IdDiff
  AND F.database_name = @Base AND D.database_name = @Base
  AND F.[type] = 'D' AND D.[type] = 'I'
  AND F.is_copy_only = 0 AND F.is_damaged = 0 AND D.is_damaged = 0
  AND D.differential_base_lsn IN (F.first_lsn, F.checkpoint_lsn)
  AND D.database_backup_lsn = F.checkpoint_lsn
  AND F.database_guid = R.database_guid AND D.database_guid = R.database_guid
  AND F.last_recovery_fork_guid = R.recovery_fork_guid
  AND D.last_recovery_fork_guid = R.recovery_fork_guid
  AND F.backup_finish_date <= D.backup_start_date;

IF @Cantidad <> 1
BEGIN
    RAISERROR(N'Indicar FULL y diferencial propios del laboratorio y compatibles con su rama actual.', 16, 1);
    RETURN;
END;

DECLARE @HitoValido bit = 0;

EXEC sys.sp_executesql N'
    DECLARE @CisternaID int, @Cargas int, @Cargado bigint, @Entregas int;
    DECLARE @N300 int, @N50 int, @N25 int, @Incidentes int;
    SELECT @CisternaID = CisternaID
    FROM AquaCallao_Laboratorio.dbo.Cisterna
    WHERE Placa = ''ABC-123'' AND CapacidadLitros = 2000 AND SaldoLitros = 625;
    IF @CisternaID IS NULL RETURN;

    SELECT @Cargas = COUNT(*), @Cargado = SUM(Litros)
    FROM AquaCallao_Laboratorio.dbo.CargaAgua WHERE CisternaID = @CisternaID;
    SELECT @Entregas = COUNT(*),
           @N300 = COUNT(CASE WHEN Litros = 300 THEN 1 END),
           @N50 = COUNT(CASE WHEN Litros = 50 THEN 1 END),
           @N25 = COUNT(CASE WHEN Litros = 25 THEN 1 END)
    FROM AquaCallao_Laboratorio.dbo.Entrega WHERE CisternaID = @CisternaID;
    SELECT @Incidentes = COUNT(*)
    FROM AquaCallao_Laboratorio.dbo.AuditoriaEntrega
    WHERE CisternaID = @CisternaID AND Operacion = ''UPDATE''
      AND LitrosAnterior = 300 AND LitrosNuevo = 350;

    IF @Cargas = 1 AND @Cargado = 1000 AND @Entregas = 3
       AND @N300 = 1 AND @N50 = 1 AND @N25 = 1 AND @Incidentes = 0
        SET @Valido = 1;',
    N'@Valido bit OUTPUT', @Valido = @HitoValido OUTPUT;

IF @HitoValido <> 1
BEGIN
    RAISERROR(N'El laboratorio no corresponde al estado previo a la contingencia.', 16, 1);
    RETURN;
END;

SET @Carpeta = CONVERT(nvarchar(260), SERVERPROPERTY('InstanceDefaultBackupPath'));

IF NULLIF(@Carpeta, N'') IS NULL
BEGIN
    RAISERROR(N'No se encontro el directorio de respaldo de la instancia.', 16, 1);
    RETURN;
END;

IF RIGHT(@Carpeta, 1) NOT IN (N'\', N'/') SET @Carpeta += N'\';
SET @Nombre = N'AquaCallao_LAB_LOG_' + CONVERT(nvarchar(36), NEWID());
SET @Ruta = @Carpeta + @Nombre + N'.trn';

SELECT @Cantidad = COUNT(*)
FROM sys.dm_os_file_exists(@Ruta)
WHERE file_exists = 0 AND file_is_a_directory = 0 AND parent_directory_exists = 1;

IF @Cantidad <> 1 OR LEN(@Ruta) > 259
BEGIN
    RAISERROR(N'La ruta de respaldo no esta disponible o el archivo ya existe.', 16, 1);
    RETURN;
END;

BEGIN TRY
    BACKUP LOG [AquaCallao_Laboratorio] TO DISK = @Ruta
        WITH NOINIT, CHECKSUM, STOP_ON_ERROR, STATS = 10, NAME = @Nombre;
    RESTORE VERIFYONLY FROM DISK = @Ruta WITH FILE = 1, CHECKSUM;

    SELECT B.backup_set_id AS IDBackup, B.[type] AS Tipo,
           B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN,
           B.has_backup_checksums AS TieneChecksum, M.physical_device_name AS Archivo
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON B.media_set_id = M.media_set_id
    WHERE B.database_name = @Base AND B.name = @Nombre AND M.physical_device_name = @Ruta;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS Mensaje;
    RETURN;
END CATCH;
