# AquaCallao — Evaluación Integral 2026-2

## Datos del proyecto

- **Curso:** Programación Avanzada de Base de Datos
- **Código:** 30627
- **Grupo:** 02
- **Periodo académico:** 2026-2
- **Caso:** Sistema de gestión de distribución de agua potable mediante cisternas.
- **Motor de base de datos:** Microsoft SQL Server
- **Base de datos de trabajo:** `AquaCallao`

## Integrantes y responsabilidades

| Integrante | Responsabilidad principal |
|---|---|
| Lucero Helen Corrales Granda | Diagnóstico de riesgos, datos de prueba y simulación de contingencia. |
| Fernando | Configuración del modelo de recuperación, respaldo del log e historial de copias. |
| Andy | Respaldo completo y respaldo diferencial. |
| Farid Alessandro Mori Barrientos | Inspección de respaldos y procedimiento de restauración. |
| Jorge Raúl Campoblanco Noriega | Validación de datos, auditoría, integración, resultados y documentación del repositorio. |

> Completar los apellidos de Fernando y Andy antes de la entrega final para que todos los integrantes queden identificados.

## 1. Descripción del proyecto

AquaCallao es una base de datos orientada al registro y control de la distribución de agua potable mediante cisternas. El sistema administra clientes, productos, cisternas, cargas de agua y entregas. También conserva una auditoría de los cambios realizados sobre las entregas.

La evaluación integral desarrolla un escenario de respaldo y recuperación ante incidentes. Se revisa la consistencia entre los litros cargados, los litros entregados y el saldo registrado en cada cisterna. Además, se simula una modificación indebida de una entrega para comprobar cómo se identifica el cambio mediante la auditoría y cómo se recupera un estado anterior a partir de una copia de seguridad.

## 2. Objetivo

Aplicar estrategias de respaldo, inspección, recuperación y validación en SQL Server para proteger la disponibilidad e integridad de la información de AquaCallao. El trabajo busca demostrar la utilidad de los modelos de recuperación y de los respaldos FULL, DIFFERENTIAL y LOG, así como documentar las verificaciones necesarias antes y después de una restauración.

## 3. Escenario de prueba

La validación utiliza la cisterna identificada con la placa **ABC-123**.

La secuencia de trabajo documentada es:

1. Se parte de una base con saldo inicial de 0 litros.
2. Se registra una carga de 1000 litros y una primera entrega de 300 litros. El saldo resultante es de 700 litros.
3. Se registra una segunda entrega de 50 litros y se genera el respaldo diferencial. El total entregado llega a 350 litros y el saldo es de 650 litros.
4. Se registra una tercera entrega de 25 litros y se genera el respaldo del log. El total entregado llega a 375 litros y el saldo es de 625 litros.
5. Se simula un incidente modificando la primera entrega de 300 a 350 litros mediante una actualización directa. El trigger registra el cambio, pero no recalcula el saldo. Por ello, el saldo almacenado permanece en 625 litros mientras que el saldo calculado a partir de los movimientos es de 575 litros: se evidencia una diferencia de 50 litros.
6. Se restaura el respaldo completo en una base independiente y se valida el estado recuperado: una entrega de 300 litros y un saldo de 700 litros.

## 4. Estrategia de copias y recuperación

El repositorio contiene scripts para configurar el entorno, generar respaldos y revisar sus metadatos:

- **FULL:** copia completa utilizada como punto base de recuperación.
- **DIFFERENTIAL:** registra los cambios realizados desde el respaldo completo correspondiente.
- **LOG:** conserva los registros de transacciones incluidos en la copia del log.

Los respaldos se inspeccionan mediante instrucciones `RESTORE HEADERONLY`, `RESTORE FILELISTONLY` y `RESTORE VERIFYONLY`. Estas comprobaciones permiten revisar los metadatos, los archivos lógicos y la legibilidad de los conjuntos de respaldo.

**Alcance de restauración documentado:** la versión actual del script `07_Restauracion.sql` ejecuta la restauración del respaldo FULL en una base independiente llamada `AquaCallao_Recuperada`. La aplicación de los respaldos diferencial y del log en una secuencia de restauración todavía debe completarse y validarse antes de afirmar una recuperación hasta esas etapas.

## 5. Organización del repositorio

```text
AquaCallao-Evaluacion-Integral/
├── docs/
│   ├── 01_Diagnostico.md
│   └── 05_ResultadosIntegracion.md
├── diagramas/
├── evidencias/
│   └── jorge/
├── evaluación integral/
│   ├── 01_DatosPrueba.sql
│   ├── 02_Configuracion.sql
│   ├── 03_BackupCompleto.sql
│   ├── 04_BackupDiferencial.sql
│   ├── 04B_BackupLog.sql
│   ├── 04C_HistorialBackup.sql
│   ├── 05_Contingencia.sql
│   ├── 06_InspeccionBackup.sql
│   ├── 07_Restauracion.sql
│   ├── 08_Validacion.sql
│   └── mapa_componentes.mmd
├── pa3_base/
├── pa4/
└── README.md
```

## 6. Orden general de ejecución

Ejecutar los scripts en SQL Server Management Studio y revisar las rutas de almacenamiento antes de generar o restaurar respaldos.

1. Revisar la base y los objetos de PA3/PA4 necesarios para el caso.
2. Ejecutar `01_DatosPrueba.sql` para preparar el escenario inicial.
3. Ejecutar `02_Configuracion.sql` para establecer la configuración del modelo de recuperación.
4. Ejecutar `03_BackupCompleto.sql`.
5. Registrar la segunda entrega de 50 litros mediante el procedimiento correspondiente y ejecutar `04_BackupDiferencial.sql`.
6. Registrar la tercera entrega de 25 litros y ejecutar `04B_BackupLog.sql`.
7. Consultar el historial mediante `04C_HistorialBackup.sql`.
8. Ejecutar `05_Contingencia.sql` una sola vez sobre el escenario preparado para simular el incidente.
9. Ejecutar `06_InspeccionBackup.sql` para revisar los conjuntos de respaldo.
10. Ajustar y ejecutar `07_Restauracion.sql` en la instancia correspondiente, verificando previamente rutas, posición del conjunto y nombres lógicos de archivos.
11. Ejecutar `08_Validacion.sql` por separado en la base de origen y en la base restaurada, seleccionando la etapa que corresponda.

**Importante:** las rutas de los archivos `.bak` y `.trn` dependen de la instancia y del equipo donde se ejecuta SQL Server. Deben ajustarse antes de ejecutar los scripts. No volver a ejecutar la contingencia sobre una base que ya tenga aplicado el cambio de 300 a 350 litros.

## 7. Evidencias

Las capturas de ejecución disponibles se encuentran en [evidencias/jorge](evidencias/jorge/). Incluyen verificaciones iniciales, configuración del modelo de recuperación, generación de respaldos, historial, simulación del incidente, inspección y restauración FULL, además de la comparación entre el origen y la copia recuperada.

El documento [Diagnóstico de riesgos](docs/01_Diagnostico.md) desarrolla los riesgos, la estructura de datos y los controles del sistema. El documento [Resultados de integración](docs/05_ResultadosIntegracion.md) registra los estados comprobados y diferencia los resultados obtenidos de las actividades que aún están pendientes.

## 8. Video de sustentación

**Enlace público de YouTube:**

 

<!-- Pegar aquí el enlace público del video de sustentación cuando esté disponible. -->

## 9. Conclusiones

- Las copias de seguridad permiten disponer de puntos de recuperación, pero su utilidad debe comprobarse mediante inspección y restauraciones de prueba.
- El respaldo FULL permitió recuperar el estado registrado en el momento de su generación, anterior a las entregas posteriores y al incidente simulado.
- La auditoría permitió identificar la modificación de una entrega de 300 a 350 litros. Sin embargo, registrar el cambio no significa corregir automáticamente el saldo de la cisterna.
- La comparación entre el saldo almacenado y el saldo calculado a partir de las cargas y entregas permitió detectar una diferencia de 50 litros en el escenario afectado.
- La recuperación diferencial y del log debe validarse mediante la secuencia completa de restauración antes de considerarse concluida.

## 10. Referencias de trabajo

- Scripts SQL incluidos en las carpetas `evaluación integral/`, `pa3_base/` y `pa4/`.
- Documentación técnica del proyecto incluida en `docs/`.
- Evidencias de ejecución incluidas en `evidencias/`.
