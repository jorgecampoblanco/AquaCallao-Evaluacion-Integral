# Integración y validación de la recuperación

**Responsable:** Jorge Raúl Campoblanco Noriega

La prueba utiliza la cisterna 1 (ABC-123) de AquaCallao, con capacidad de 2000 L y saldo inicial de 0 L. Se comprueba la consistencia entre las cargas, las entregas, el saldo registrado y la auditoría antes del incidente y después de restaurar la base.

## Estados esperados

| Etapa | Momento | Cargas | Litros cargados | Entregas | Litros entregados | Saldo registrado | Saldo calculado | Diferencia | Resultado obtenido |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 0 | Base inicial | 0 | 0 | 0 | 0 | 0 | 0 | 0 | OK, prueba local |
| 1 | Primera entrega y respaldo completo | 1 | 1000 | 1 | 300 | 700 | 700 | 0 | OK, prueba local |
| 2 | Segunda entrega y diferencial | 1 | 1000 | 2 | 350 | 650 | 650 | 0 | OK, prueba local |
| 3 | Tercera entrega y respaldo del log | 1 | 1000 | 3 | 375 | 625 | 625 | 0 | OK, prueba local |
| 4 | Incidente confirmado | 1 | 1000 | 3 | 425 | 625 | 575 | 50 | OK, prueba local |
| 1 | Restauración del completo | 1 | 1000 | 1 | 300 | 700 | 700 | 0 | OK, prueba local |
| 2 | Restauración con diferencial, si se ejecuta | 1 | 1000 | 2 | 350 | 650 | 650 | 0 | Pendiente |
| 3 | Restauración con log previo, si se ejecuta | 1 | 1000 | 3 | 375 | 625 | 625 | 0 | Pendiente |

## Ejecución de la validación

El script `08_Validacion.sql` utiliza `@Etapa` para seleccionar el estado de la tabla anterior. Se ejecuta con `USE AquaCallao` sobre el origen y con `USE AquaCallao_EF_Restaurada` una vez restaurada la copia completa. Si la restauración incluye el diferencial o el log, se selecciona su etapa correspondiente.

La consulta de resumen compara los conteos, totales, cantidades de cada entrega y saldos. La diferencia se calcula restando el saldo de los movimientos al saldo almacenado en Cisterna. En la etapa 4, un resultado OK indica que se detectó el desfase de 50 L previsto en el incidente. El resultado también se contrasta en las consultas de detalle.

La auditoría debe mostrar los INSERT de las entregas confirmadas y, solo en el origen afectado, el UPDATE de 300 a 350 L asociado al mismo EntregaID. Se revisa el estado del trigger y la existencia de los objetos de PA3 y PA4 instalados antes del respaldo. Los usuarios y los roles se comprueban junto con Farid cuando existan en la base. La consulta de miembros de roles puede devolver cero filas si la seguridad no se ha instalado.

## Evidencias de integración

| Captura prevista | Contenido | Estado |
|---|---|---|
| [P11a_Origen.webp](../evidencias/jorge/P11a_Origen.webp) | Resumen y detalle del origen afectado (etapa 4) | OK, local |
| [P11b_Recuperada.webp](../evidencias/jorge/P11b_Recuperada.webp) | Resumen y detalle del destino (etapa 1, completo) | OK, local |
| P12a_Objetos.png | Objetos y auditoría del destino | Pendiente |
| P12b_Permisos.png | Usuarios y roles del destino, cuando corresponda | Pendiente |

En el ensayo local del 17/12/2026, las etapas 0 a 4 y la recuperación del completo mostraron ValidacionDatos y ValidacionAuditoria en OK. El historial registra el completo de las 06:06:25, el diferencial de las 06:11:21 y el log de las 06:15:39. El incidente modificó EntregaID 1 de 300 a 350 L a las 06:25:30 y registró un desfase de 50 L. La base AquaCallao_EF_Restaurada quedó ONLINE y validó el estado del completo (300 L entregados, 700 L de saldo y un INSERT sin UPDATE). Las capturas de este ensayo están en [evidencias/jorge](../evidencias/jorge/). Falta la captura específica de todos los objetos recuperados y contrastar los resultados con la ejecución conjunta.

## Interpretación

La restauración local del respaldo completo recuperó la entrega original de 300 L, un saldo de 700 L y su auditoría INSERT. Las dos entregas posteriores no pertenecen a ese respaldo. La restauración con diferencial y log todavía no está implementada en `07_Restauracion.sql`; por ahora, ese script restaura únicamente el respaldo completo. Si la consigna exige recuperar también las etapas posteriores, Farid deberá ampliar la restauración para aplicar FULL con NORECOVERY, luego DIFFERENTIAL con NORECOVERY y finalmente LOG con RECOVERY, usando las rutas y posiciones verificadas en `06_InspeccionBackup.sql` y el historial. Los resultados reales se completarán después de la ejecución conjunta.
