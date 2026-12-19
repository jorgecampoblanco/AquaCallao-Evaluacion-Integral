# AquaCallao — Evaluación Integral 2026-2

**Curso:** Programación Avanzada de Base de Datos (30627) · ISIL · Sesión 16  
**Motor:** Microsoft SQL Server / SQL Server Management Studio

**Estado de la evaluación (19/12/2026):** restauración encadenada y validación de datos completadas. La integración del procedimiento de reportes y la configuración de seguridad PA4 permanecen pendientes.

## Integrantes y responsabilidades

| Integrante | Archivos y responsabilidad |
|---|---|
| Lucero Helen Corrales Granda | Datos de prueba, contingencia y diagnóstico de riesgos. |
| Fernando Álvaro Quispe Trigos | Configuración del modelo de recuperación, respaldo LOG e historial. |
| Andy Alexandre Lescano Espino | Respaldo completo y diferencial. |
| Farid Alessandro Mori Barrientos | Inspección de los medios y restauración encadenada. |
| Jorge Raúl Campoblanco Noriega | Validación, documentación, mapa de componentes e integración. |

## 1. Descripción y objetivo

AquaCallao administra los beneficiarios, productos, cisternas, cargas y entregas de agua. Los procedimientos de PA3 mantienen el saldo de cada cisterna; PA4 aporta auditoría, funciones, cursores y el diseño de controles de acceso, cuya configuración queda pendiente de acreditar.

El objetivo de la Evaluación Integral es proteger la información mediante una estrategia FULL, diferencial y LOG, simular una modificación incorrecta y recuperar el estado anterior al incidente en una copia independiente.

## 2. Diagnóstico y componentes

Los principales riesgos son fallos de hardware y software, errores de operación, accesos indebidos, malware y desastres. El [diagnóstico](docs/01_Diagnostico.md) describe los riesgos, restricciones, transacciones y controles propuestos. El [mapa de componentes SQL Server](evaluaci%C3%B3n%20integral/mapa_componentes.mmd) relaciona PA3, PA4 y la recuperación.


```mermaid
flowchart LR
    subgraph SEG["Seguridad PA4: usuarios esperados no encontrados; configuración pendiente"]
        OP["Operador"]
        GES["Gestor de catálogo"]
        AUD["Auditor de reportes"]
    end

    subgraph ORIG["AquaCallao · origen"]
        subgraph PROC["Procedimientos PA3"]
            RC["usp_RegistrarCliente"]
            CA["usp_RegistrarCarga"]
            EN["Sp_RegistrarEntrega"]
            RP["usp_ReporteEntregasPorSector<br/>definido en PA3, instalación pendiente"]
        end
        subgraph MODELO["Modelo físico"]
            CL["Cliente"]
            PR["Producto"]
            CI["Cisterna / SaldoLitros"]
            CAR["CargaAgua"]
            ENT["Entrega"]
            AU["AuditoriaEntrega"]
        end
        TX["Transacciones"]
        TR["trg_Entrega_Auditoria"]
        FC["fn_PorcentajeDisponibleCisterna"]
        FE["fn_EntregasPorSector"]
        CU["Script de cursor: resumen de cisternas"]
        INC["Incidente UPDATE 300 a 350 L"]
    end

    GES -. permiso previsto .-> RC
    OP -. permiso previsto .-> CA
    OP -. permiso previsto .-> EN
    AUD -. lectura prevista .-> FE
    AUD -. consulta prevista .-> FC
    AUD -. consulta prevista .-> RP
    RC --> CL
    CA --> TX
    EN --> TX
    TX -->|INSERT| CAR
    TX -->|INSERT| ENT
    TX -->|actualiza saldo| CI
    CL -->|FK| ENT
    PR -->|FK| ENT
    PR -->|FK| CAR
    CI -->|FK| CAR
    CI -->|FK| ENT
    ENT -->|INSERT / UPDATE / DELETE| TR
    TR --> AU
    INC --> ENT
    CI --> FC
    CI --> CU
    ENT --> FE
    CL --> FE
    ENT -.-> RP
    CL -.-> RP

    subgraph REC["Recuperación · sesión 14 y 15"]
        F["FULL 1003"]
        D["Diferencial 1004"]
        L["LOG 1005"]
        R1["RESTORE FULL / NORECOVERY"]
        R2["RESTORE DIFF / NORECOVERY"]
        R3["RESTORE LOG / RECOVERY"]
        DEST["AquaCallao_Recuperada<br/>ONLINE / FULL"]
        VAL["08_Validacion.sql<br/>Datos, auditoría, historial e inventario"]
        VSEC["09_ValidacionSeguridad.sql<br/>Diagnóstico de permisos"]
        INTEG["DBCC CHECKDB<br/>0 errores de asignación y consistencia"]
    end
    ORIG --> F
    ORIG --> D
    ORIG --> L
    F --> R1
    D --> R2
    L --> R3
    R1 --> R2 --> R3 --> DEST --> VAL
    ORIG --> VAL
    ORIG --> VSEC
    DEST --> VSEC
    DEST --> INTEG
```

## 3. Estrategia y modelo de recuperación

La [estrategia de respaldos](docs/02_EstrategiaRespaldos.md) define tipos, frecuencia propuesta, conservación, almacenamiento y responsables. La [comparación de modelos](docs/03_ModoRecuperacion.md) justifica FULL frente a SIMPLE y BULK_LOGGED.

La secuencia aplicada fue FULL (NORECOVERY), diferencial (NORECOVERY) y LOG (RECOVERY). Antes de restaurar se revisaron medios, posiciones, nombres lógicos, CHECKSUM, base diferencial y continuidad de LSN. VERIFYONLY comprueba el respaldo sin restaurarlo y no sustituye una restauración ni DBCC CHECKDB.

## 4. Escenario y resultados

Cisterna de laboratorio: placa ABC-123, capacidad 2 000 L y saldo inicial 0 L.

| Etapa | Operación | Cargas | Litros cargados | Entregas | Litros entregados | Saldo registrado | Saldo calculado |
|---|---|---:|---:|---:|---:|---:|---:|
| 0 | Estado inicial | 0 | 0 | 0 | 0 | 0 | 0 |
| 1 | Carga de 1000 L, entrega de 300 L y FULL | 1 | 1000 | 1 | 300 | 700 | 700 |
| 2 | Entrega de 50 L y diferencial | 1 | 1000 | 2 | 350 | 650 | 650 |
| 3 | Entrega de 25 L y LOG | 1 | 1000 | 3 | 375 | 625 | 625 |
| 4 | Incidente: UPDATE de 300 a 350 L | 1 | 1000 | 3 | 425 | 625 | 575 |

El 19/12/2026 se realizó la restauración encadenada sobre `AquaCallao_Recuperada`, conservando intacta la base original en etapa 4.

| Respaldo | ID en la instancia de prueba | Posición | Tipo de restauración | Recovery |
|---|---:|---:|---|---:|
| FULL | 1003 | 1 | D | 0 |
| Diferencial | 1004 | 1 | I | 0 |
| LOG | 1005 | 1 | L | 1 |

| Indicador | AquaCallao | AquaCallao_Recuperada |
|---|---:|---:|
| Estado | ONLINE | ONLINE |
| Modelo | FULL | FULL |
| Cargas | 1 | 1 |
| Litros cargados | 1000 | 1000 |
| Entregas | 3 | 3 |
| Litros entregados | 425 | 375 |
| Saldo registrado | 625 | 625 |
| Saldo calculado | 575 | 625 |
| Diferencia | 50 | 0 |
| INSERT en auditoría | 3 | 3 |
| UPDATE de contingencia | 1 | 0 |
| DELETE en auditoría | 0 | 0 |

La validación de datos y auditoría dio OK según las etapas esperadas. En el origen, OK significa que el incidente se reproduce correctamente; no significa que el saldo sea consistente.

Se encontraron 12 de los 13 objetos esperados en ambas bases, incluido el trigger habilitado. El procedimiento `dbo.usp_ReporteEntregasPorSector` se encuentra definido en PA3, pero no apareció en el inventario de ninguna de las dos bases. Se registra como integración pendiente, no como pérdida durante RESTORE.

**Integridad:** el 19/12/2026, DBCC CHECKDB sobre `AquaCallao_Recuperada` terminó con **0 errores de asignación y 0 errores de consistencia** (P15).

**Seguridad:** la ejecución de `09_ValidacionSeguridad.sql` no devolvió membresías para los tres roles esperados y reportó USUARIO NO ENCONTRADO para usr_operador, usr_gestor y usr_auditor en ambas bases. Los valores NULL significan permisos no evaluados; no significan permisos denegados o concedidos. P16 documenta la ausencia observada, no la implementación exitosa de seguridad. La configuración original de PA4 debe completarse en una etapa separada.

## 5. Cómo revisar el caso ejecutado

Esta es la ruta de revisión del caso histórico. **No ejecutar de nuevo los scripts que modifican datos, el modelo, respaldos o destinos de restauración.**

### Consultas y verificaciones

| Orden | Archivo | Uso sobre la instancia de evidencia |
|---|---|---|
| 1 | `03_BackupCompleto.sql` | Verifica el FULL histórico 1003; autorización de respaldo desactivada. |
| 2 | `04_BackupDiferencial.sql` | Verifica el diferencial 1004 y su relación con el FULL 1003; no genera nuevas copias. |
| 3 | `04C_HistorialBackup.sql` | Consulta el historial; la versión ampliada está pendiente de publicación. |
| 4 | `08_Validacion.sql` | Compara las dos bases en una sola ejecución (`@EtapaOrigen = 4`, `@EtapaRecuperada = 3`). |
| 5 | `09_ValidacionSeguridad.sql` | Consulta membresías y permisos efectivos; la prueba detectó usuarios no encontrados. |

### Archivos de configuración y recuperación: revisión de código

- 02_Configuracion.sql, 04B_BackupLog.sql y 04C_HistorialBackup.sql: Fernando probó las revisiones; al cierre de esta documentación faltaba publicar las versiones corregidas. Las versiones de 02 y 04B presentes en el repositorio pueden cambiar el modelo o generar respaldos. No ejecutarlas sobre la base histórica.
- 06_InspeccionBackup.sql y 07_Restauracion.sql: Farid probó la inspección y restauración; faltaba publicar las versiones corregidas. Los archivos publicados originalmente contienen rutas y parámetros de ejemplo. Revisar su código junto con P08 y P13, sin volver a restaurar.
- 01_DatosPrueba.sql y 05_Contingencia.sql: ya fueron ejecutados para preparar el caso e introducir el incidente. No repetir sobre la cisterna histórica.

Los scripts corregidos de Andy y los de validación 08 y 09 fueron probados. El orden anterior está pensado para revisar el caso existente. Las rutas, posiciones e IDs de msdb dependen de la instancia; verificar los medios requiere que sigan disponibles y que la cuenta tenga permisos suficientes.

## 6. Reproducción en un entorno aislado

La evidencia histórica no es un instalador automático. Para una nueva práctica se requiere autorización y una base independiente, sin acceder a las bases de evidencia.

1. Instalar el modelo de PA3 con datos iniciales en el entorno de práctica; instalar solo los bloques de definición de los procedimientos. En `pa3_base/sql/03_RegistrarCarga.sql`, no ejecutar el protocolo de demostración a partir de la línea 90 durante la instalación. Instalar también `pa3_base/06_reporte_sector.sql`.
2. Instalar la tabla y trigger de auditoría PA4 y las funciones, separando sus pruebas de la preparación de los datos. Para reproducir los permisos se requiere el script de configuración de seguridad PA4 del equipo, todavía pendiente de incorporación al repositorio. No publicar contraseñas ni credenciales. No ejecutar las pruebas antiguas de seguridad sobre las bases de evidencia: contienen INSERT, UPDATE y DELETE.
3. El script 01 crea una carga de 1000 L y una entrega de 300 L. Confirmar que el escenario esté limpio y que el trigger esté habilitado.
4. Las versiones corregidas de 03 y 04, así como las revisiones probadas de 02 y 04B pendientes de publicación, contemplan un modo de laboratorio expresamente autorizado sobre `AquaCallao_Laboratorio`. Preparar ese entorno previamente; los scripts no lo crean. No utilizar las versiones anteriores de 02/04B hasta revisar las condiciones y los parámetros. Los archivos 01 y 05 y las definiciones PA3/PA4 contienen referencias a AquaCallao: adaptar una copia separada de las instrucciones al nombre del laboratorio antes de ejecutar, sin modificar los archivos probados.
5. Configurar FULL, generar un FULL inicial y conservar su ID. Registrar una entrega de 50 L mediante el procedimiento y generar el diferencial usando el ID del FULL propio. Registrar otra entrega de 25 L mediante el procedimiento y generar el LOG con los nuevos IDs. Ejecutar cada entrega una sola vez.
6. Simular el incidente solo después de verificar el LOG. Revisar el estado y las auditorías.
7. Inspeccionar los tres medios nuevos. La versión 07 probada (pendiente de publicación al cierre de esta documentación) está diseñada para sustituir una copia de prueba existente (`AquaCallao_Recuperada`) cuyo último restore previo era FULL 1003 con RECOVERY; después de la restauración histórica ya no cumple esa precondición. En otro entorno se deben adaptar los nombres, rutas, archivos lógicos, IDs y precondiciones a copias independientes; no retirar las protecciones sobre los destinos reales. No hay un flujo automatizado de instalación/restauración desde cero probado.
8. Validar las dos etapas, la secuencia de restauración, el inventario de objetos, roles y los mensajes finales de integridad.

Ejemplo de registro de la entrega adicional, únicamente en el entorno aislado, después del FULL y con los IDs de cliente, cisterna y producto verificados:

```sql
USE AquaCallao_Laboratorio;
GO
DECLARE @EntregaID int;
EXEC dbo.Sp_RegistrarEntrega
    @ClienteID = 1, @CisternaID = 1, @ProductoID = 1,
    @Litros = 50, @EntregaID = @EntregaID OUTPUT;
SELECT @EntregaID AS EntregaIDRegistrada;
GO
```

Para la etapa previa al LOG se usa 25 L en lugar de 50 L. No ejecutar estos bloques en el caso histórico.

## 7. Evidencias y resultados

Las capturas originales P00 a P11 se conservan como historial de pruebas, incluida la recuperación FULL inicial. La comparación final se documenta en [05_ResultadosIntegracion.md](docs/05_ResultadosIntegracion.md).

| Evidencia | Resultado comprobado |
|---|---|
| [P12 — Validación comparativa](evidencias/jorge/P12_ValidacionComparativa.png) | Movimientos, saldos y auditoría de las dos bases. |
| [P13 — Restauración encadenada](evidencias/jorge/P13_RestauracionEncadenada.webp) | FULL 1003, diferencial 1004 y LOG 1005; Recovery 0, 0 y 1. |
| [P14 — Integración de objetos](evidencias/jorge/P14_IntegracionObjetos.png) | 12/13 objetos encontrados y trigger habilitado; procedimiento de reportes pendiente. |
| [P15 — Integridad recuperada](evidencias/jorge/P15_IntegridadRecuperada.png) | DBCC CHECKDB: 0 errores de asignación y 0 de consistencia. |
| [P16 — Diagnóstico de seguridad](evidencias/jorge/P16_DiagnosticoSeguridad.webp) | Usuarios esperados no encontrados en ambas bases; permisos no evaluados. |

## 8. Video de sustentación

Video público de YouTube: PENDIENTE DE PUBLICACIÓN

## 9. Conclusiones

- La combinación de FULL, diferencial y LOG permitió reconstruir el estado anterior al incidente, manteniendo el origen intacto.
- La base recuperada conserva las tres entregas válidas por 375 L y concilia los 625 L restantes.
- La auditoría permite identificar el UPDATE indebido sin recalcular el saldo automáticamente.
- La restauración preservó los 12 objetos observados en el origen y DBCC CHECKDB no detectó errores de asignación ni de consistencia. La instalación del procedimiento de reportes y la configuración de usuarios, roles y permisos permanecen pendientes.
- La estrategia de copias complementa los controles transaccionales y de acceso, y debe verificarse periódicamente.

## 10. Organización del repositorio

- `pa3_base/`: modelo físico, procedimientos almacenados y pruebas PA3.
- `pa4/`: auditoría, funciones, cursores, seguridad y pruebas PA4.
- `evaluación integral/`: scripts de datos, respaldos, contingencia, recuperación y validación.
- `docs/`: diagnóstico, estrategia, modelos de recuperación y resultados.
- `evidencias/jorge/`: capturas de los hitos y resultados.
