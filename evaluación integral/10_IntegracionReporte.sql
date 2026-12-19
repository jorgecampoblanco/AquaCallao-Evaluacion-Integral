USE master;
SET NOCOUNT ON;
SET IMPLICIT_TRANSACTIONS OFF;
SET XACT_ABORT ON;

DECLARE @AutorizarIntegracion bit = 0;

IF @AutorizarIntegracion <> 1
BEGIN
    SELECT N'Cambiar @AutorizarIntegracion a 1 para instalar el reporte en ambas bases.' AS Resultado;
    RETURN;
END;

IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1 OR @@TRANCOUNT <> 0
BEGIN
    RAISERROR(N'Ejecutar con una cuenta administradora en una ventana sin transacciones.', 16, 1);
    RETURN;
END;

IF (SELECT COUNT(*) FROM sys.databases
    WHERE name IN (N'AquaCallao', N'AquaCallao_Recuperada')
      AND state_desc = N'ONLINE' AND is_read_only = 0) <> 2
BEGIN
    RAISERROR(N'Las dos bases deben existir, estar ONLINE y admitir escritura.', 16, 1);
    RETURN;
END;

DECLARE @Definicion nvarchar(max) = N'
CREATE PROCEDURE dbo.usp_ReporteEntregasPorSector
    @Sector nvarchar(60)
AS
BEGIN
    SET NOCOUNT ON;
    SET @Sector = LTRIM(RTRIM(@Sector));

    IF @Sector IS NULL OR @Sector = N''''
        THROW 50001, N''Debe indicar un sector.'', 1;

    SELECT @Sector AS Sector,
           COUNT_BIG(e.EntregaID) AS TotalEntregas,
           COALESCE(SUM(CONVERT(bigint, e.Litros)), CONVERT(bigint, 0)) AS TotalLitros
    FROM dbo.Cliente AS c
    INNER JOIN dbo.Entrega AS e ON e.ClienteID = c.ClienteID
    WHERE c.Sector = @Sector;
END;';

DECLARE @Sector nvarchar(60);
DECLARE @SalidaOrigen TABLE (Sector nvarchar(60), TotalEntregas bigint, TotalLitros bigint);
DECLARE @SalidaRecuperada TABLE (Sector nvarchar(60), TotalEntregas bigint, TotalLitros bigint);

BEGIN TRY
    BEGIN TRAN;

    IF OBJECT_ID(N'AquaCallao.dbo.usp_ReporteEntregasPorSector') IS NOT NULL
       AND OBJECT_ID(N'AquaCallao.dbo.usp_ReporteEntregasPorSector', N'P') IS NULL
        RAISERROR(N'El nombre del reporte esta ocupado por otro objeto en AquaCallao.', 16, 1);

    IF OBJECT_ID(N'AquaCallao_Recuperada.dbo.usp_ReporteEntregasPorSector') IS NOT NULL
       AND OBJECT_ID(N'AquaCallao_Recuperada.dbo.usp_ReporteEntregasPorSector', N'P') IS NULL
        RAISERROR(N'El nombre del reporte esta ocupado por otro objeto en la copia.', 16, 1);

    IF OBJECT_ID(N'AquaCallao.dbo.usp_ReporteEntregasPorSector', N'P') IS NULL
        EXEC AquaCallao.sys.sp_executesql @Definicion;

    IF OBJECT_ID(N'AquaCallao_Recuperada.dbo.usp_ReporteEntregasPorSector', N'P') IS NULL
        EXEC AquaCallao_Recuperada.sys.sp_executesql @Definicion;

    SELECT TOP (1) @Sector = C.Sector
    FROM AquaCallao.dbo.Entrega E
    JOIN AquaCallao.dbo.Cliente C ON C.ClienteID = E.ClienteID
    JOIN AquaCallao.dbo.Cisterna CI ON CI.CisternaID = E.CisternaID
    WHERE CI.Placa = 'ABC-123'
    ORDER BY E.EntregaID;

    IF @Sector IS NULL
        RAISERROR(N'No se encontro el sector de las entregas de ABC-123.', 16, 1);

    INSERT @SalidaOrigen EXEC AquaCallao.dbo.usp_ReporteEntregasPorSector @Sector;
    INSERT @SalidaRecuperada EXEC AquaCallao_Recuperada.dbo.usp_ReporteEntregasPorSector @Sector;

    IF (SELECT COUNT(*) FROM @SalidaOrigen WHERE TotalEntregas = 3 AND TotalLitros = 425) <> 1
        OR (SELECT COUNT(*) FROM @SalidaRecuperada WHERE TotalEntregas = 3 AND TotalLitros = 375) <> 1
        OR (SELECT COUNT(*) FROM @SalidaOrigen) <> 1
        OR (SELECT COUNT(*) FROM @SalidaRecuperada) <> 1
        RAISERROR(N'Los resultados del reporte no coinciden con el caso documentado.', 16, 1);

    COMMIT;

    SELECT N'AquaCallao' AS BaseDatos, Sector, TotalEntregas, TotalLitros,
           N'PRESENTE' AS Procedimiento, N'OK' AS Validacion
    FROM @SalidaOrigen
    UNION ALL
    SELECT N'AquaCallao_Recuperada', Sector, TotalEntregas, TotalLitros,
           N'PRESENTE', N'OK'
    FROM @SalidaRecuperada
    ORDER BY BaseDatos;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;
