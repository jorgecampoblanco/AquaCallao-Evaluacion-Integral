# Integración y validación de la recuperación

**Responsable:** Jorge Raúl Campoblanco Noriega

La prueba utiliza la cisterna 1 (ABC-123) de AquaCallao, con capacidad de 2000 L y saldo inicial de 0 L. Este documento diferencia los resultados locales registrados de la ejecución conjunta de la cadena de recuperación.

## Estados previstos

| Etapa | Momento | Cargas | Litros cargados | Entregas | Litros entregados | Saldo registrado | Saldo calculado | Diferencia |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | Base inicial | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 1 | Primera entrega y FULL | 1 | 1000 | 1 | 300 | 700 | 700 | 0 |
| 2 | Segunda entrega y DIFFERENTIAL | 1 | 1000 | 2 | 350 | 650 | 650 | 0 |
| 3 | Tercera entrega y LOG | 1 | 1000 | 3 | 375 | 625 | 625 | 0 |
| 4 | Incidente en el origen | 1 | 1000 | 3 | 425 | 625 | 575 | 50 |
| Destino FULL | Recuperación del completo | 1 | 1000 | 1 | 300 | 700 | 700 | 0 |
| Destino DIFF | Recuperación diferencial | 1 | 1000 | 2 | 350 | 650 | 650 | 0 |
| Destino LOG | Recuperación hasta el LOG previo al incidente | 1 | 1000 | 3 | 375 | 625 | 625 | 0 |

Los valores anteriores son los resultados esperados del escenario, no una nueva ejecución conjunta.

## Resultados locales registrados

En el ensayo local documentado el 17/12/2026, las etapas 0 a 4 y la restauración FULL mostraron `ValidacionDatos` y `ValidacionAuditoria` en OK. El historial registró respaldos FULL, DIFFERENTIAL y LOG. El incidente modificó la entrega original de 300 a 350 L y produjo una diferencia de 50 L.

Las capturas existentes se conservan en [evidencias/jorge](../evidencias/jorge/):

- [P11a_Origen.webp](../evidencias/jorge/P11a_Origen.webp): origen afectado.
- [P11b_Recuperada.webp](../evidencias/jorge/P11b_Recuperada.webp): recuperación FULL del ensayo local.

Estas capturas no prueban una restauración encadenada FULL + DIFFERENTIAL + LOG.

## Integración pendiente de ejecución conjunta

Antes de ejecutar `07_Restauracion.sql` deben confirmarse:

1. Las rutas físicas de los medios.
2. La posición real de cada conjunto mediante `RESTORE HEADERONLY`.
3. Los nombres lógicos mediante `RESTORE FILELISTONLY`.
4. La correspondencia `DifferentialBaseLSN` y `DifferentialBaseGUID` entre FULL y DIFFERENTIAL.
5. La continuidad de los LSN de los respaldos LOG.

`RESTORE VERIFYONLY` comprueba legibilidad, pero no demuestra por sí solo la continuidad de la cadena.

Para validar el destino recuperado hasta LOG, seleccionar `@Etapa = 3` en `08_Validacion.sql`, ejecutado sobre `AquaCallao_Recuperada`. Se espera una carga de 1000 L, tres entregas por 375 L, saldo registrado y calculado de 625 L y diferencia 0. La auditoría debe contener tres INSERT y no el UPDATE de contingencia 300 a 350 L.

## Evidencias pendientes

| Evidencia | Contenido | Estado |
|---|---|---|
| P12a_Objetos.png | Objetos y auditoría del destino después de restaurar la cadena | Pendiente |
| P12b_Permisos.png | Usuarios y roles del destino, cuando corresponda | Pendiente |
| Captura de validación LOG | Resultado de etapa 3 sobre destino recuperado con LOG | Pendiente |
| Video de sustentación | Enlace público de YouTube | Pendiente |

No se han generado capturas ni resultados para completar estos pendientes.

## Interpretación

La restauración FULL recupera el estado de la primera entrega. Para alcanzar el estado inmediatamente anterior al incidente se requiere aplicar el diferencial correspondiente y el respaldo de log correcto, manteniendo la base en `NORECOVERY` hasta el último paso. La integración documental queda preparada, pero la restauración encadenada y su validación conjunta deben registrarse cuando se ejecuten en SQL Server.
