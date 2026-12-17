USE AquaCallao;
GO
SET NOCOUNT ON;

/* ---- Entrega objetivo: pegar el EntregaID que mostró 01_DatosPrueba.sql.
        Si se deja NULL se busca la única entrega de 300 L de la cisterna de prueba. */
DECLARE @EntregaID  int = NULL;
DECLARE @CisternaID int = 1;
DECLARE @LitrosOriginal int = 300;
DECLARE @LitrosNuevo    int = 350;

IF DB_NAME() <> N'AquaCallao'
    THROW 50011, 'Base incorrecta: se esperaba AquaCallao (laboratorio).', 1;

IF OBJECT_ID(N'dbo.trg_Entrega_Auditoria', N'TR') IS NULL OR OBJECT_ID(N'dbo.AuditoriaEntrega', N'U') IS NULL
    THROW 50015, 'Falta el trigger trg_Entrega_Auditoria o la tabla AuditoriaEntrega (ejecutar pa4/01_Triggers.sql).', 1;

IF @EntregaID IS NULL
BEGIN
    IF (SELECT COUNT(*) FROM dbo.Entrega WHERE CisternaID = @CisternaID AND Litros = @LitrosOriginal) <> 1
        THROW 50012, 'No hay exactamente una entrega de 300 L: indicar @EntregaID manualmente.', 1;
    SELECT @EntregaID = EntregaID FROM dbo.Entrega
    WHERE CisternaID = @CisternaID AND Litros = @LitrosOriginal;
END

IF NOT EXISTS (SELECT 1 FROM dbo.Entrega WHERE EntregaID = @EntregaID AND Litros = @LitrosOriginal)
    THROW 50013, 'La entrega no existe o ya no tiene 300 L (¿incidente ya ejecutado?).', 1;

/* ---- Estado ANTES ---------------------------------------------------- */
SELECT 'ANTES' AS Momento, DB_NAME() AS Base, e.EntregaID, e.Litros, c.SaldoLitros
FROM   dbo.Entrega e JOIN dbo.Cisterna c ON c.CisternaID = e.CisternaID
WHERE  e.EntregaID = @EntregaID;                       -- esperado: 300 L, saldo 625 L

/* ---- Incidente: cambia SOLO esa fila (350 > 0, cumple CK_Entrega_Litros) --- */
DECLARE @HoraIncidente datetime2;
BEGIN TRAN;
    UPDATE dbo.Entrega SET Litros = @LitrosNuevo WHERE EntregaID = @EntregaID;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK TRAN;
        THROW 50014, 'El UPDATE no afectó exactamente una fila: se revirtió.', 1;
    END
    SET @HoraIncidente = SYSDATETIME();
COMMIT TRAN;

/* ---- Evidencia (CAPTURA 07_incidente_auditoria.png) ------------------- */
SELECT 'DESPUES' AS Momento, DB_NAME() AS Base, @HoraIncidente AS HoraIncidente,
       e.EntregaID, e.ClienteID, e.CisternaID, e.Litros, c.SaldoLitros
FROM   dbo.Entrega e JOIN dbo.Cisterna c ON c.CisternaID = e.CisternaID
WHERE  e.EntregaID = @EntregaID;                       -- esperado: 350 L; saldo SIN cambio (625)

SELECT AuditoriaID, EntregaID, Operacion, LitrosAnterior, LitrosNuevo, FechaAuditoria, UsuarioSistema
FROM   dbo.AuditoriaEntrega
WHERE  EntregaID = @EntregaID
ORDER BY AuditoriaID;                                  -- INSERT (NULL->300) y UPDATE (300->350)

/* ---- Control de consistencia: muestra por qué el error se detecta ------
   Saldo esperado por movimientos = cargas - entregas; tras el incidente
   difiere del SaldoLitros porque el UPDATE directo no recalcula el saldo.   */
SELECT c.SaldoLitros AS SaldoRegistrado,
       (SELECT ISNULL(SUM(Litros),0) FROM dbo.CargaAgua WHERE CisternaID = c.CisternaID)
     - (SELECT ISNULL(SUM(Litros),0) FROM dbo.Entrega   WHERE CisternaID = c.CisternaID) AS SaldoPorMovimientos
FROM   dbo.Cisterna c WHERE c.CisternaID = @CisternaID;   -- 625 vs 575 (diferencia = 50 L)
GO
