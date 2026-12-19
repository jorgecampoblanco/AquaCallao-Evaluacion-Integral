USE master;
SET NOCOUNT ON;

DECLARE @FullID int = 1003;
DECLARE @DiffID int = 1004;
DECLARE @LogID int = 1005;
DECLARE @DestinoID int;
DECLARE @RutaFull nvarchar(4000);
DECLARE @RutaDiff nvarchar(4000);
DECLARE @RutaLog nvarchar(4000);
DECLARE @PosFull int;
DECLARE @PosDiff int;
DECLARE @PosLog int;
DECLARE @MDF nvarchar(260);
DECLARE @LDF nvarchar(260);
DECLARE @SQL nvarchar(max);
DECLARE @Cantidad int;
DECLARE @UltimoBackup int;
DECLARE @UltimaRestauracion int;
DECLARE @TipoRestore char(1);
DECLARE @Recovery bit;
DECLARE @HoraIncidente datetime2(7);
DECLARE @Paso nvarchar(100) = N'Validacion previa';
DECLARE @AccesoExclusivo bit = 0;

BEGIN TRY
    -- Validacion del destino.
    SELECT @DestinoID = database_id
    FROM sys.databases
    WHERE name = N'AquaCallao_Recuperada' AND state_desc = N'ONLINE';

    IF @DestinoID IS NULL
    BEGIN
        RAISERROR(N'AquaCallao_Recuperada no existe o no esta ONLINE.', 16, 1);
    END;

    IF ISNULL(IS_SRVROLEMEMBER('sysadmin'), 0) <> 1
    BEGIN
        RAISERROR(N'La restauracion requiere acceso de administrador.', 16, 1);
    END;

    IF @@TRANCOUNT <> 0
    BEGIN
        RAISERROR(N'La sesion contiene una transaccion abierta.', 16, 1);
    END;

    SELECT TOP (1)
        @UltimaRestauracion = restore_history_id,
        @UltimoBackup = backup_set_id,
        @TipoRestore = restore_type,
        @Recovery = [recovery]
    FROM msdb.dbo.restorehistory
    WHERE destination_database_name = N'AquaCallao_Recuperada'
    ORDER BY restore_history_id DESC;

    IF ISNULL(@UltimoBackup, 0) <> @FullID
    BEGIN
        RAISERROR(N'El destino no corresponde a la restauracion FULL 1003.', 16, 1);
    END;
    IF ISNULL(@TipoRestore, '') <> 'D'
    BEGIN
        RAISERROR(N'El ultimo tipo de restauracion no es FULL.', 16, 1);
    END;
    IF ISNULL(@Recovery, 0) <> 1
    BEGIN
        RAISERROR(N'El destino no tiene la restauracion FULL finalizada.', 16, 1);
    END;

    -- Seleccion de respaldos y medios.
    DECLARE @Seleccion TABLE (Id int PRIMARY KEY, Tipo char(1));
    INSERT INTO @Seleccion VALUES (@FullID, 'D');
    INSERT INTO @Seleccion VALUES (@DiffID, 'I');
    INSERT INTO @Seleccion VALUES (@LogID, 'L');

    DECLARE @Medios TABLE
    (
        Id int PRIMARY KEY,
        Ruta nvarchar(4000) NOT NULL,
        Posicion int NOT NULL
    );

    INSERT INTO @Medios (Id, Ruta, Posicion)
    SELECT B.backup_set_id, M.physical_device_name, B.[position]
    FROM msdb.dbo.backupset AS B
    INNER JOIN @Seleccion AS S
        ON S.Id = B.backup_set_id AND S.Tipo = B.[type]
    INNER JOIN msdb.dbo.backupmediafamily AS M
        ON M.media_set_id = B.media_set_id
    WHERE B.database_name = N'AquaCallao'
        AND B.[recovery_model] = N'FULL'
        AND B.is_damaged = 0
        AND B.has_backup_checksums = 1
        AND B.is_snapshot = 0
        AND B.has_incomplete_metadata = 0
        AND B.[position] >= 1
        AND M.device_type = 2;

    SELECT @Cantidad = COUNT(*) FROM @Medios;

    IF @Cantidad <> 3
    BEGIN
        RAISERROR(N'No se encontraron los tres respaldos validos.', 16, 1);
    END;

    SELECT @RutaFull = Ruta, @PosFull = Posicion FROM @Medios WHERE Id = @FullID;
    SELECT @RutaDiff = Ruta, @PosDiff = Posicion FROM @Medios WHERE Id = @DiffID;
    SELECT @RutaLog = Ruta, @PosLog = Posicion FROM @Medios WHERE Id = @LogID;

    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupset AS F
    INNER JOIN msdb.dbo.backupset AS D ON D.backup_set_id = @DiffID
    INNER JOIN msdb.dbo.backupset AS L ON L.backup_set_id = @LogID
    WHERE F.backup_set_id = @FullID
      AND F.is_copy_only = 0
      AND D.differential_base_guid = F.backup_set_uuid
      AND D.database_backup_lsn = F.checkpoint_lsn
      AND D.differential_base_lsn IN (F.first_lsn, F.checkpoint_lsn)
      AND F.family_guid = D.family_guid
      AND D.family_guid = L.family_guid
      AND F.last_recovery_fork_guid = D.first_recovery_fork_guid
      AND D.last_recovery_fork_guid = L.first_recovery_fork_guid
      AND L.first_lsn <= D.last_lsn
      AND L.last_lsn > D.last_lsn
      AND F.backup_finish_date <= D.backup_start_date
      AND D.backup_finish_date <= L.backup_finish_date;

    IF @Cantidad <> 1
    BEGIN
        RAISERROR(N'La cadena FULL, DIFERENCIAL y LOG no es compatible.', 16, 1);
    END;

    -- Fecha de la contingencia.
    EXEC sys.sp_executesql N'
        SELECT @n = COUNT(*), @fecha = MAX(A.FechaAuditoria)
        FROM AquaCallao.dbo.AuditoriaEntrega AS A
        INNER JOIN AquaCallao.dbo.Cisterna AS C ON C.CisternaID = A.CisternaID
        WHERE C.Placa = ''ABC-123''
          AND A.Operacion = ''UPDATE''
          AND A.LitrosAnterior = 300
          AND A.LitrosNuevo = 350;',
        N'@n int OUTPUT, @fecha datetime2(7) OUTPUT',
        @n = @Cantidad OUTPUT, @fecha = @HoraIncidente OUTPUT;

    IF @Cantidad <> 1
    BEGIN
        RAISERROR(N'No se identifico un unico incidente en la auditoria.', 16, 1);
    END;
    IF @HoraIncidente IS NULL
    BEGIN
        RAISERROR(N'No se encontro la fecha del incidente.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupset AS B
    INNER JOIN @Seleccion AS S ON S.Id = B.backup_set_id
    WHERE B.backup_finish_date < @HoraIncidente;

    IF @Cantidad <> 3
    BEGIN
        RAISERROR(N'Los respaldos deben terminar antes de la contingencia.', 16, 1);
    END;

    -- Archivos logicos y fisicos.
    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupfile
    WHERE backup_set_id = @FullID;
    IF @Cantidad <> 2
    BEGIN
        RAISERROR(N'El FULL no tiene los dos archivos esperados.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupfile
    WHERE backup_set_id = @FullID
      AND logical_name = N'AquaCallao'
      AND file_type = 'D'
      AND is_present = 1;
    IF @Cantidad <> 1
    BEGIN
        RAISERROR(N'Nombre logico de datos no valido.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupfile
    WHERE backup_set_id = @FullID
      AND logical_name = N'AquaCallao_log'
      AND file_type = 'L'
      AND is_present = 1;
    IF @Cantidad <> 1
    BEGIN
        RAISERROR(N'Nombre logico del log no valido.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM msdb.dbo.backupfile
    WHERE backup_set_id IN (@DiffID, @LogID)
      AND ISNULL(logical_name, N'') NOT IN (N'AquaCallao', N'AquaCallao_log');
    IF @Cantidad <> 0
    BEGIN
        RAISERROR(N'Se detectaron archivos adicionales en DIFF o LOG.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*) FROM sys.master_files WHERE database_id = @DestinoID;
    IF @Cantidad <> 2
    BEGIN
        RAISERROR(N'El destino debe tener exactamente dos archivos.', 16, 1);
    END;

    SELECT @MDF = physical_name
    FROM sys.master_files WHERE database_id = @DestinoID AND [type] = 0;
    SELECT @LDF = physical_name
    FROM sys.master_files WHERE database_id = @DestinoID AND [type] = 1;

    IF @MDF IS NULL
    BEGIN
        RAISERROR(N'No se encontro la ruta de datos del destino.', 16, 1);
    END;
    IF @LDF IS NULL
    BEGIN
        RAISERROR(N'No se encontro la ruta de log del destino.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM sys.master_files
    WHERE database_id <> @DestinoID AND physical_name IN (@MDF, @LDF);
    IF @Cantidad <> 0
    BEGIN
        RAISERROR(N'Conflicto de archivos con otra base de datos.', 16, 1);
    END;

    SELECT @Cantidad = COUNT(*)
    FROM @Medios WHERE Ruta IN (@MDF, @LDF);
    IF @Cantidad <> 0
    BEGIN
        RAISERROR(N'Conflicto de rutas con los archivos de respaldo.', 16, 1);
    END;

    SELECT Id, Ruta, Posicion FROM @Medios ORDER BY Id;
    SELECT @MDF AS ArchivoDatos, @LDF AS ArchivoLog, @HoraIncidente AS HoraIncidente;

    -- Verificacion de medios.
    SET @Paso = N'Verificacion FULL';
    RESTORE VERIFYONLY FROM DISK = @RutaFull WITH FILE = @PosFull, CHECKSUM;
    SET @Paso = N'Verificacion DIFERENCIAL';
    RESTORE VERIFYONLY FROM DISK = @RutaDiff WITH FILE = @PosDiff, CHECKSUM;
    SET @Paso = N'Verificacion LOG';
    RESTORE VERIFYONLY FROM DISK = @RutaLog WITH FILE = @PosLog, CHECKSUM;

    -- Restauracion de la base existente.
    SET @Paso = N'Acceso exclusivo';
    IF ISNULL(DB_ID(N'AquaCallao_Recuperada'), 0) <> @DestinoID
    BEGIN
        RAISERROR(N'El destino cambio durante la validacion.', 16, 1);
    END;

    ALTER DATABASE [AquaCallao_Recuperada] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    SET @AccesoExclusivo = 1;

    SET @Paso = N'FULL 1003';
    SET @SQL = N'RESTORE DATABASE [AquaCallao_Recuperada] FROM DISK = @Ruta
        WITH FILE = @Pos, REPLACE, NORECOVERY, CHECKSUM, STATS = 10,
        MOVE N''AquaCallao'' TO N''' + REPLACE(@MDF, N'''', N'''''') +
        N''', MOVE N''AquaCallao_log'' TO N''' + REPLACE(@LDF, N'''', N'''''') + N''';';

    EXEC sys.sp_executesql @SQL, N'@Ruta nvarchar(4000), @Pos int',
        @Ruta = @RutaFull, @Pos = @PosFull;

    SET @Paso = N'DIFERENCIAL 1004';
    RESTORE DATABASE [AquaCallao_Recuperada] FROM DISK = @RutaDiff
        WITH FILE = @PosDiff, NORECOVERY, CHECKSUM, STATS = 10;

    SET @Paso = N'LOG 1005';
    RESTORE LOG [AquaCallao_Recuperada] FROM DISK = @RutaLog
        WITH FILE = @PosLog, RECOVERY, CHECKSUM, STATS = 10;

    SET @Paso = N'Estado final';
    ALTER DATABASE [AquaCallao_Recuperada] SET MULTI_USER;
    SET @AccesoExclusivo = 0;

    SELECT name AS BaseDatos, state_desc AS Estado, recovery_model_desc AS Modelo
    FROM sys.databases WHERE name IN (N'AquaCallao', N'AquaCallao_Recuperada');

    SELECT restore_date AS FechaRestauracion,
           destination_database_name AS BaseDestino,
           restore_type AS TipoRestauracion,
           [recovery] AS [Recovery],
           backup_set_id AS IDBackup
    FROM msdb.dbo.restorehistory
    WHERE destination_database_name = N'AquaCallao_Recuperada'
      AND restore_history_id > @UltimaRestauracion
    ORDER BY restore_history_id;

    SET @Paso = N'Integridad';
    DBCC CHECKDB (N'AquaCallao_Recuperada') WITH NO_INFOMSGS, ALL_ERRORMSGS;
END TRY
BEGIN CATCH
    SELECT @Paso AS PasoFallido, ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS Mensaje;
    IF @AccesoExclusivo = 1
    BEGIN
        DECLARE @Estado nvarchar(60);
        SELECT @Estado = state_desc FROM sys.databases WHERE name = N'AquaCallao_Recuperada';
        IF @Estado = N'ONLINE'
            ALTER DATABASE [AquaCallao_Recuperada] SET MULTI_USER;
    END;
    SELECT name AS BaseDatos, state_desc AS Estado
    FROM sys.databases WHERE name IN (N'AquaCallao', N'AquaCallao_Recuperada');
    RETURN;
END CATCH;