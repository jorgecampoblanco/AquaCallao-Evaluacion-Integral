USE master;
SET NOCOUNT ON;
SET IMPLICIT_TRANSACTIONS OFF;
SET XACT_ABORT ON;

DECLARE @AutorizarConfiguracion bit = 0;

IF @AutorizarConfiguracion <> 1
BEGIN
    SELECT N'Cambiar @AutorizarConfiguracion a 1 para configurar roles y usuarios de prueba en ambas bases.' AS Resultado;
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

DECLARE @Configuracion nvarchar(max) = N'
IF OBJECT_ID(N''dbo.usp_RegistrarCliente'', N''P'') IS NULL
    OR OBJECT_ID(N''dbo.usp_RegistrarCarga'', N''P'') IS NULL
    OR OBJECT_ID(N''dbo.Sp_RegistrarEntrega'', N''P'') IS NULL
    OR OBJECT_ID(N''dbo.usp_ReporteEntregasPorSector'', N''P'') IS NULL
    OR OBJECT_ID(N''dbo.fn_EntregasPorSector'', N''IF'') IS NULL
    OR OBJECT_ID(N''dbo.fn_PorcentajeDisponibleCisterna'', N''FN'') IS NULL
    RAISERROR(N''Faltan objetos de PA3 o PA4. Ejecutar primero el script 10.'', 16, 1);

IF EXISTS (
    SELECT 1 FROM sys.database_principals
    WHERE name IN (N''rol_operador_agua'', N''rol_gestor_catalogo'', N''rol_auditor_reportes'',
                   N''usr_operador'', N''usr_gestor'', N''usr_auditor'')
)
    RAISERROR(N''Ya existen uno o mas perfiles. No se modificaran perfiles existentes.'', 16, 1);

CREATE ROLE rol_operador_agua;
CREATE ROLE rol_gestor_catalogo;
CREATE ROLE rol_auditor_reportes;

CREATE USER usr_operador WITHOUT LOGIN;
CREATE USER usr_gestor WITHOUT LOGIN;
CREATE USER usr_auditor WITHOUT LOGIN;

ALTER ROLE rol_operador_agua ADD MEMBER usr_operador;
ALTER ROLE rol_gestor_catalogo ADD MEMBER usr_gestor;
ALTER ROLE rol_auditor_reportes ADD MEMBER usr_auditor;

GRANT EXECUTE ON OBJECT::dbo.usp_RegistrarCarga TO rol_operador_agua;
GRANT EXECUTE ON OBJECT::dbo.Sp_RegistrarEntrega TO rol_operador_agua;
GRANT SELECT ON OBJECT::dbo.Cisterna TO rol_operador_agua;
GRANT SELECT ON OBJECT::dbo.Producto TO rol_operador_agua;
GRANT SELECT ON OBJECT::dbo.Cliente (ClienteID, Nombre, Sector, Activo) TO rol_operador_agua;
GRANT SELECT ON OBJECT::dbo.CargaAgua TO rol_operador_agua;
GRANT SELECT ON OBJECT::dbo.Entrega TO rol_operador_agua;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Cliente TO rol_operador_agua;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Producto TO rol_operador_agua;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.CargaAgua TO rol_operador_agua;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Entrega TO rol_operador_agua;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Cisterna TO rol_operador_agua;

GRANT EXECUTE ON OBJECT::dbo.usp_RegistrarCliente TO rol_gestor_catalogo;
GRANT SELECT, INSERT ON OBJECT::dbo.Cliente TO rol_gestor_catalogo;
GRANT SELECT, INSERT ON OBJECT::dbo.Producto TO rol_gestor_catalogo;
GRANT UPDATE ON OBJECT::dbo.Cliente (Nombre, Sector, Activo) TO rol_gestor_catalogo;
GRANT UPDATE ON OBJECT::dbo.Producto (Nombre, UnidadMedida, Activo) TO rol_gestor_catalogo;
GRANT SELECT ON OBJECT::dbo.Cisterna TO rol_gestor_catalogo;
GRANT UPDATE ON OBJECT::dbo.Cisterna (Estado) TO rol_gestor_catalogo;
DENY UPDATE ON OBJECT::dbo.Cisterna (SaldoLitros) TO rol_gestor_catalogo;
DENY DELETE ON OBJECT::dbo.Cliente TO rol_gestor_catalogo;
DENY DELETE ON OBJECT::dbo.Producto TO rol_gestor_catalogo;
DENY INSERT, DELETE ON OBJECT::dbo.Cisterna TO rol_gestor_catalogo;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.CargaAgua TO rol_gestor_catalogo;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Entrega TO rol_gestor_catalogo;

GRANT SELECT ON OBJECT::dbo.Cliente TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.Producto TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.Cisterna TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.CargaAgua TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.Entrega TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.AuditoriaEntrega TO rol_auditor_reportes;
GRANT SELECT ON OBJECT::dbo.fn_EntregasPorSector TO rol_auditor_reportes;
GRANT EXECUTE ON OBJECT::dbo.fn_PorcentajeDisponibleCisterna TO rol_auditor_reportes;
GRANT EXECUTE ON OBJECT::dbo.usp_ReporteEntregasPorSector TO rol_auditor_reportes;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Cliente TO rol_auditor_reportes;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Producto TO rol_auditor_reportes;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Cisterna TO rol_auditor_reportes;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.CargaAgua TO rol_auditor_reportes;
DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.Entrega TO rol_auditor_reportes;

DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.AuditoriaEntrega
    TO rol_operador_agua, rol_gestor_catalogo, rol_auditor_reportes;
';

BEGIN TRY
    BEGIN TRAN;

    EXEC AquaCallao.sys.sp_executesql @Configuracion;
    EXEC AquaCallao_Recuperada.sys.sp_executesql @Configuracion;

    COMMIT;

    SELECT N'AquaCallao' AS BaseDatos, R.name AS Rol, U.name AS Usuario,
           U.authentication_type_desc AS TipoAutenticacion
    FROM AquaCallao.sys.database_role_members RM
    JOIN AquaCallao.sys.database_principals R ON R.principal_id = RM.role_principal_id
    JOIN AquaCallao.sys.database_principals U ON U.principal_id = RM.member_principal_id
    WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
    UNION ALL
    SELECT N'AquaCallao_Recuperada', R.name, U.name, U.authentication_type_desc
    FROM AquaCallao_Recuperada.sys.database_role_members RM
    JOIN AquaCallao_Recuperada.sys.database_principals R ON R.principal_id = RM.role_principal_id
    JOIN AquaCallao_Recuperada.sys.database_principals U ON U.principal_id = RM.member_principal_id
    WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
    ORDER BY BaseDatos, Rol, Usuario;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;
