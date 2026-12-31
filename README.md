# AquaCallao — Evaluación Integral 2026-2

## Vista interactiva

Compara los tres estados de la cisterna ABC-123 con los datos de [la prueba de integración](docs/05_ResultadosIntegracion.md). La diferencia pasa de 50 L durante la contingencia a 0 L en la copia recuperada. El panel ilustra el ensayo documentado y no ejecuta restauraciones.

Abre [demo/index.html](demo/index.html) desde una copia descargada del repositorio. También puedes ejecutar `python -m http.server 8000` en la raíz y entrar a http://localhost:8000/demo/. Los archivos están incluidos y funcionan sin instalar dependencias. La demostración es independiente de SQL Server y no modifica la base de datos.


**Curso:** Programación Avanzada de Base de Datos (30627) · ISIL · Sesión 16  
**Motor:** Microsoft SQL Server / SQL Server Management Studio

## Integrantes y responsabilidades

| Integrante | Archivos y responsabilidad |
|---|---|
| Lucero Helen Corrales Granda | Datos de prueba, contingencia y diagnóstico de riesgos. |
| Fernando Álvaro Quispe Trigos | Configuración del modelo de recuperación, respaldo LOG e historial. |
| Andy Alexandre Lescano Espino | Respaldo completo y diferencial. |
| Farid Alessandro Mori Barrientos | Inspección de los medios y restauración encadenada. |
| Jorge Raúl Campoblanco Noriega | Validación, documentación, mapa de componentes e integración. |

## 1. Descripción y objetivo

AquaCallao administra los beneficiarios, productos, cisternas, cargas y entregas de agua. Los procedimientos de PA3 mantienen el saldo de cada cisterna; PA4 aporta auditoría, funciones, cursores y controles de acceso de base de datos, configurados y comprobados posteriormente a la restauración.

El objetivo de la Evaluación Integral es proteger la información mediante una estrategia FULL, diferencial y LOG, simular una modificación incorrecta y recuperar el estado anterior al incidente en una copia independiente.

## 2. Diagnóstico y componentes

Los principales riesgos son fallos de hardware y software, errores de operación, accesos indebidos, malware y desastres. El [diagnóstico](docs/01_Diagnostico.md) describe los riesgos, restricciones, transacciones y controles propuestos. El [mapa de componentes SQL Server](evaluaci%C3%B3n%20integral/mapa_componentes.mmd) relaciona PA3, PA4 y la recuperación.


```mermaid
flowchart LR
    subgraph SEG["Seguridad PA4: configurada después de RESTORE"]
        OP["Operador"]
        GES["Gestor de catálogo"]
        AUD["Auditor de reportes"]
    end

    subgraph ORIG["AquaCallao · origen"]
        subgraph PROC["Procedimientos PA3"]
            RC["usp_RegistrarCliente"]
            CA["usp_RegistrarCarga"]
            EN["Sp_RegistrarEntrega"]
            RP["usp_ReporteEntregasPorSector<br/>instalado después de RESTORE"]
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

    GES -. permiso asignado .-> RC
    OP -. permiso asignado .-> CA
    OP -. permiso asignado .-> EN
    AUD -. lectura asignada .-> FE
    AUD -. consulta asignada .-> FC
    AUD -. consulta asignada .-> RP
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
        VSEC["09_ValidacionSeguridad.sql<br/>Permisos efectivos P18"]
        INTEG["DBCC CHECKDB histórico<br/>0 errores de asignación y consistencia"]
        POST["Integración posterior: scripts 10 y 11<br/>Reporte y seguridad sin nuevos respaldos"]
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
    ORIG --> POST
    DEST --> POST
    POST --> VAL
    POST --> VSEC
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

**Inventario histórico:** inmediatamente después de restaurar se observaron 12 de los 13 objetos esperados y el trigger habilitado (P14). El procedimiento `dbo.usp_ReporteEntregasPorSector`, definido en PA3, no apareció en ninguna de las dos bases. La consulta de seguridad inicial tampoco encontró los tres usuarios esperados (P16). Estos hallazgos son pendientes de la integración original, no pérdidas demostradas durante RESTORE.

**Integridad histórica:** el 19/12/2026, DBCC CHECKDB sobre `AquaCallao_Recuperada` terminó con **0 errores de asignación y 0 errores de consistencia** (P15).

### Integración posterior a la restauración

Sin generar respaldos nuevos ni repetir la restauración, se ejecutaron dos scripts de integración autorizados en las mismas bases:

1. `10_IntegracionReporte.sql`: instaló el procedimiento de reportes que faltaba, conservando sus movimientos originales.
2. `11_ConfiguracionSeguridad.sql`: creó tres roles y tres usuarios de prueba por base, asignó permisos y restringió la modificación directa de movimientos y saldos.
3. Se ejecutaron nuevamente `09_ValidacionSeguridad.sql` y `08_Validacion.sql` para verificar los permisos y la permanencia de los resultados del caso.

| Base | Sector | Entregas del reporte | Litros del reporte | Validación |
|---|---|---:|---:|---|
| AquaCallao | Ventanilla | 3 | 425 | OK |
| AquaCallao_Recuperada | Ventanilla | 3 | 375 | OK |

Los reportes coinciden con las etapas 4 y 3 del caso (P17). El saldo registrado, el saldo calculado, la auditoría y el historial FULL + diferencial + LOG se mantuvieron sin cambios en la validación posterior (P19).

La comparación de seguridad (P18) devolvió las seis membresías esperadas y los mismos permisos efectivos en ambas bases:

| Permiso evaluado | Operador | Gestor | Auditor |
|---|---|---|---|
| Ejecutar procedimiento de carga y entrega | Sí | No | No |
| Insertar cargas o entregas directamente | No | No | No |
| Actualizar entrega o saldo directamente | No | No | No |
| Insertar clientes | No | Sí | No |
| Eliminar clientes | No | No | No |
| Leer entregas | Sí | No | Sí |
| Leer auditoría | No | No | Sí |

Se utilizaron usuarios de base de datos `WITHOUT LOGIN` para una prueba académica de autorización con `EXECUTE AS USER`. No se crearon logins de servidor ni se probó autenticación externa.

La nueva configuración de seguridad y el reporte fueron añadidos con DDL **después** de RESTORE: no se afirma que estos objetos hayan sido recuperados de los respaldos 1003–1005. P14 y P16 se conservan como diagnóstico histórico. P19 muestra la revalidación de la cadena y los datos; P20 muestra el inventario completo de los 13 objetos esperados presentes y el trigger habilitado en ambas bases, junto con el resultado OK de la cadena FULL + DIFERENCIAL + LOG. P17 acredita el funcionamiento del procedimiento añadido y P18 documenta los roles y permisos.

## 5. Cómo revisar el caso ejecutado

Esta es la ruta de revisión del caso histórico. **No ejecutar de nuevo los scripts que modifican datos, el modelo, respaldos o destinos de restauración.**

### Consultas y verificaciones

| Orden | Archivo | Uso sobre la instancia de evidencia |
|---|---|---|
| 1 | `03_BackupCompleto.sql` | Verifica el FULL histórico 1003; autorización de respaldo desactivada. |
| 2 | `04_BackupDiferencial.sql` | Verifica el diferencial 1004 y su relación con el FULL 1003; no genera nuevas copias. |
| 3 | `04C_HistorialBackup.sql` | Consulta ampliada de historial, posiciones, GUID y LSN; no modifica la base. |
| 4 | `08_Validacion.sql` | Compara las dos bases en una sola ejecución (`@EtapaOrigen = 4`, `@EtapaRecuperada = 3`). |
| 5 | `09_ValidacionSeguridad.sql` | Consulta membresías y permisos efectivos. P16 muestra el diagnóstico inicial y P18 la configuración posterior. |

### Archivos de configuración y recuperación: revisión de código

- `02_Configuracion.sql`, `04B_BackupLog.sql` y `04C_HistorialBackup.sql`: las versiones corregidas y probadas por Fernando verifican el modelo FULL y el respaldo LOG histórico, y consultan el historial de copias. Para la revisión, comprobar que 02 y 04B tengan `@AutorizarCambio = 0` y `@AutorizarBackup = 0`, respectivamente. Si el archivo disponible no coincide con la versión corregida, no ejecutarlo sobre la base histórica.
- [06_InspeccionBackup.sql](evaluaci%C3%B3n%20integral/06_InspeccionBackup.sql) y [07_Restauracion.sql](evaluaci%C3%B3n%20integral/07_Restauracion.sql): versiones probadas de Farid, ya publicadas. Está diseñado para la prueba histórica; revisar el código junto con P08 y P13, sin volver a restaurar.
- 01_DatosPrueba.sql y 05_Contingencia.sql: ya fueron ejecutados para preparar el caso e introducir el incidente. No repetir sobre la cisterna histórica.
- [10_IntegracionReporte.sql](evaluaci%C3%B3n%20integral/10_IntegracionReporte.sql) y [11_ConfiguracionSeguridad.sql](evaluaci%C3%B3n%20integral/11_ConfiguracionSeguridad.sql): integración posterior probada con autorización explícita en las dos bases. Los archivos publicados conservan los valores de autorización en 0. No deben ejecutarse de nuevo en modo de escritura sobre el caso histórico; para verificar el resultado usar P17, P18 y el script 09.

Los scripts corregidos de Andy y los de validación 08 y 09 fueron probados. El orden anterior está pensado para revisar el caso existente. Las rutas, posiciones e IDs de msdb dependen de la instancia; verificar los medios requiere que sigan disponibles y que la cuenta tenga permisos suficientes.

## 6. Reproducción en un entorno aislado

La evidencia histórica no es un instalador automático. Para una nueva práctica se requiere autorización y una base independiente, sin acceder a las bases de evidencia.

1. Instalar el modelo de PA3 con datos iniciales en el entorno de práctica; instalar solo los bloques de definición de los procedimientos. En `pa3_base/sql/03_RegistrarCarga.sql`, no ejecutar el protocolo de demostración a partir de la línea 90 durante la instalación. Instalar también `pa3_base/06_reporte_sector.sql`.
2. Instalar la tabla y trigger de auditoría PA4 y las funciones, separando sus pruebas de la preparación de los datos. Para reproducir el control de acceso se dispone del script 11, configurado para las dos bases históricas. Para un entorno independiente debe revisarse y adaptarse el destino explícitamente; no habilitar escrituras en las bases de evidencia. No publicar contraseñas ni credenciales. No ejecutar las pruebas antiguas de seguridad sobre las bases de evidencia: contienen INSERT, UPDATE y DELETE.
3. El script 01 crea una carga de 1000 L y una entrega de 300 L. Confirmar que el escenario esté limpio y que el trigger esté habilitado.
4. Las versiones corregidas de 03, 04, 02 y 04B contemplan un modo de laboratorio expresamente autorizado sobre `AquaCallao_Laboratorio`. Preparar ese entorno previamente; los scripts no lo crean. Comprobar los parámetros y las condiciones de autorización antes de habilitar cualquier escritura. Los archivos 01 y 05 y las definiciones PA3/PA4 contienen referencias a AquaCallao: adaptar una copia separada de las instrucciones al nombre del laboratorio antes de ejecutar, sin modificar los archivos probados.
5. Configurar FULL, generar un FULL inicial y conservar su ID. Registrar una entrega de 50 L mediante el procedimiento y generar el diferencial usando el ID del FULL propio. Registrar otra entrega de 25 L mediante el procedimiento y generar el LOG con los nuevos IDs. Ejecutar cada entrega una sola vez.
6. Simular el incidente solo después de verificar el LOG. Revisar el estado y las auditorías.
7. Inspeccionar los tres medios nuevos. La versión 07 probada y publicada está diseñada para sustituir una copia de prueba existente (`AquaCallao_Recuperada`) cuyo último restore previo era FULL 1003 con RECOVERY; después de la restauración histórica ya no cumple esa precondición. En otro entorno se deben adaptar los nombres, rutas, archivos lógicos, IDs y precondiciones a copias independientes; no retirar las protecciones sobre los destinos reales. No hay un flujo automatizado de instalación/restauración desde cero probado.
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
| [P14 — Inventario histórico](evidencias/jorge/P14_IntegracionObjetos.png) | 12/13 objetos encontrados y trigger habilitado; procedimiento de reportes aún no instalado. |
| [P15 — Integridad recuperada](evidencias/jorge/P15_IntegridadRecuperada.png) | DBCC CHECKDB: 0 errores de asignación y 0 de consistencia. |
| [P16 — Diagnóstico histórico de seguridad](evidencias/jorge/P16_DiagnosticoSeguridad.webp) | Estado inicial: usuarios esperados no encontrados. |
| [P17 — Integración de reportes](evidencias/jorge/P17_IntegracionReporte.webp) | Procedimiento presente, reporte 425 L / 375 L; validación OK. |
| [P18 — Seguridad implementada](evidencias/jorge/P18_SeguridadImplementada.webp) | Seis membresías y permisos efectivos evaluados en ambas bases. |
| [P19 — Validación posterior](evidencias/jorge/P19_ValidacionPosterior.webp) | Datos, auditoría y cadena de restauración OK después de integrar los módulos; primeras cinco filas del inventario. |
| [P20 — Validación final de objetos](evidencias/jorge/P20_ValidacionFinalObjetos.webp) | Inventario completo: 13/13 objetos presentes, trigger habilitado en ambas bases y cadena FULL + DIFERENCIAL + LOG OK. |

## 8. Video de sustentación

Video público de YouTube: https://youtu.be/NZN56bLlZX0

## 9. Conclusiones

- La combinación de FULL, diferencial y LOG permitió reconstruir el estado anterior al incidente, manteniendo el origen intacto.
- La base recuperada conserva las tres entregas válidas por 375 L y concilia los 625 L restantes.
- La auditoría permite identificar el UPDATE indebido sin recalcular el saldo automáticamente.
- La restauración preservó los 12 objetos observados en el origen y DBCC CHECKDB no detectó errores de asignación ni de consistencia en la prueba histórica.
- La integración posterior instaló el reporte y los roles y usuarios de prueba. La validación de permisos y la revalidación de los movimientos y saldos confirman los resultados del caso, sin repetir respaldos.
- La estrategia de copias complementa los controles transaccionales y de acceso, y debe verificarse periódicamente.

## 10. Organización del repositorio

- `pa3_base/`: modelo físico, procedimientos almacenados y pruebas PA3.
- `pa4/`: auditoría, funciones, cursores, seguridad y pruebas PA4.
- `evaluación integral/`: scripts de datos, respaldos, contingencia, recuperación y validación.
- `docs/`: diagnóstico, estrategia, modelos de recuperación y resultados.
- `evidencias/jorge/`: capturas de los hitos y resultados.

