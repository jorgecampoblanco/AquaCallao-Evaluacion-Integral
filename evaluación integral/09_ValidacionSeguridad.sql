USE master;
SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = N'AquaCallao' AND state_desc = N'ONLINE')
    OR NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = N'AquaCallao_Recuperada' AND state_desc = N'ONLINE')
BEGIN
    RAISERROR(N'Las dos bases deben estar ONLINE.', 16, 1);
    RETURN;
END;

SELECT N'AquaCallao' AS BaseDatos, R.name AS Rol, U.name AS Usuario
FROM AquaCallao.sys.database_role_members RM
JOIN AquaCallao.sys.database_principals R ON R.principal_id = RM.role_principal_id
JOIN AquaCallao.sys.database_principals U ON U.principal_id = RM.member_principal_id
WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
UNION ALL
SELECT N'AquaCallao_Recuperada', R.name, U.name
FROM AquaCallao_Recuperada.sys.database_role_members RM
JOIN AquaCallao_Recuperada.sys.database_principals R ON R.principal_id = RM.role_principal_id
JOIN AquaCallao_Recuperada.sys.database_principals U ON U.principal_id = RM.member_principal_id
WHERE R.name IN (N'rol_operador_agua', N'rol_gestor_catalogo', N'rol_auditor_reportes')
ORDER BY BaseDatos, Rol, Usuario;

DECLARE @Perfiles TABLE (BaseDatos sysname, Usuario sysname);
INSERT @Perfiles VALUES
    (N'AquaCallao', N'usr_operador'), (N'AquaCallao', N'usr_gestor'), (N'AquaCallao', N'usr_auditor'),
    (N'AquaCallao_Recuperada', N'usr_operador'), (N'AquaCallao_Recuperada', N'usr_gestor'),
    (N'AquaCallao_Recuperada', N'usr_auditor');

DECLARE @Resultado TABLE (
    BaseDatos sysname, Usuario sysname, Existe bit,
    EjecutarCarga int, EjecutarEntrega int, InsertCarga int, InsertEntrega int,
    UpdateEntrega int, UpdateSaldo int, InsertCliente int, DeleteCliente int,
    LeerEntrega int, LeerAuditoria int, Estado nvarchar(4000)
);

DECLARE @Base sysname, @Usuario sysname, @SQL nvarchar(max);

DECLARE perfiles CURSOR LOCAL FAST_FORWARD FOR
    SELECT BaseDatos, Usuario FROM @Perfiles;
OPEN perfiles;
FETCH NEXT FROM perfiles INTO @Base, @Usuario;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @SQL = N'USE ' + QUOTENAME(@Base) + N';
        IF USER_ID(@Usuario) IS NULL
        BEGIN
            SELECT DB_NAME(), @Usuario, CONVERT(bit,0),
                NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,
                CONVERT(nvarchar(4000),N''USUARIO NO ENCONTRADO'');
            RETURN;
        END;
        DECLARE @Cambio bit = 0;
        BEGIN TRY
            EXECUTE AS USER = ' + QUOTENAME(@Usuario, '''') + N';
            SET @Cambio = 1;
            SELECT DB_NAME(), @Usuario, CONVERT(bit,1),
                HAS_PERMS_BY_NAME(N''dbo.usp_RegistrarCarga'', N''OBJECT'', N''EXECUTE''),
                HAS_PERMS_BY_NAME(N''dbo.Sp_RegistrarEntrega'', N''OBJECT'', N''EXECUTE''),
                HAS_PERMS_BY_NAME(N''dbo.CargaAgua'', N''OBJECT'', N''INSERT''),
                HAS_PERMS_BY_NAME(N''dbo.Entrega'', N''OBJECT'', N''INSERT''),
                HAS_PERMS_BY_NAME(N''dbo.Entrega'', N''OBJECT'', N''UPDATE''),
                HAS_PERMS_BY_NAME(N''dbo.Cisterna'', N''OBJECT'', N''UPDATE'', N''SaldoLitros'', N''COLUMN''),
                HAS_PERMS_BY_NAME(N''dbo.Cliente'', N''OBJECT'', N''INSERT''),
                HAS_PERMS_BY_NAME(N''dbo.Cliente'', N''OBJECT'', N''DELETE''),
                HAS_PERMS_BY_NAME(N''dbo.Entrega'', N''OBJECT'', N''SELECT''),
                HAS_PERMS_BY_NAME(N''dbo.AuditoriaEntrega'', N''OBJECT'', N''SELECT''),
                CONVERT(nvarchar(4000),N''CONSULTADO'');
            REVERT;
            SET @Cambio = 0;
        END TRY
        BEGIN CATCH
            IF @Cambio = 1 REVERT;
            THROW;
        END CATCH;';

    BEGIN TRY
        INSERT @Resultado EXEC sys.sp_executesql @SQL, N'@Usuario sysname', @Usuario = @Usuario;
    END TRY
    BEGIN CATCH
        INSERT @Resultado (BaseDatos, Usuario, Existe, Estado)
        VALUES (@Base, @Usuario, NULL, ERROR_MESSAGE());
    END CATCH;

    FETCH NEXT FROM perfiles INTO @Base, @Usuario;
END;
CLOSE perfiles;
DEALLOCATE perfiles;

SELECT BaseDatos, Usuario, Existe, EjecutarCarga, EjecutarEntrega, InsertCarga, InsertEntrega,
       UpdateEntrega, UpdateSaldo, InsertCliente, DeleteCliente, LeerEntrega, LeerAuditoria, Estado
FROM @Resultado
ORDER BY BaseDatos, Usuario;
