# 01 · Diagnóstico de riesgos — AquaCallao

**Responsable:** Lucero Helen Corrales Granda · **Curso:** Programación Avanzada de Base de Datos (NRC 30627, Grupo 02, 202620)
**Actividad:** 1 (diagnóstico integral) y parte de la 4 (contingencia sobre una entrega)

## 1. Qué información protege AquaCallao

AquaCallao registra la distribución de agua potable por cisterna en el Callao. La base `AquaCallao` (esquema `dbo`) guarda:

| Tabla | Información | Por qué importa |
|---|---|---|
| `Cliente` | Beneficiarios: nombre, documento (único), sector, activo | Datos personales; define quién recibe agua y en qué sector. |
| `Producto` | Catálogo (Agua potable, unidad L) | Referencia de cargas y entregas. |
| `Cisterna` | Placa, capacidad, **saldo en litros**, estado | El saldo es un dato derivado: depende de cargas y entregas. |
| `CargaAgua` | Entradas de agua por cisterna | Histórico de abastecimiento. |
| `Entrega` | Salidas de agua a cada cliente | Evidencia del reparto; base de reportes por sector. |
| `AuditoriaEntrega` | Huella de INSERT/UPDATE/DELETE sobre `Entrega` (PA4) | Permite detectar y explicar cambios indebidos. |

Lo más sensible es la **consistencia entre `CargaAgua`, `Entrega` y `Cisterna.SaldoLitros`**: perder o alterar un movimiento deja un saldo que ya no corresponde a la realidad.

## 2. Amenazas y efectos posibles

| Amenaza | Ejemplo en AquaCallao | Efecto sobre clientes / catálogo | Efecto sobre cisternas, cargas y entregas |
|---|---|---|---|
| **Fallo de hardware** | Falla del disco con los archivos `.mdf`/`.ldf` | Pérdida de beneficiarios y catálogo | Pérdida de saldo, cargas y entregas; sin copia, no hay reparto verificable |
| **Fallo de software** | Corrupción de datos, error del servicio o de un script | Registros inconsistentes o ilegibles | Procedimiento interrumpido: carga registrada sin saldo actualizado, o al revés |
| **Error de operación** | `UPDATE`/`DELETE` indebido, p. ej. cambiar una entrega de 300 a 350 L | Reporte por sector con litros falsos | La entrega queda alterada **sin recalcular el saldo** (el `UPDATE` directo no pasa por `Sp_RegistrarEntrega`) |
| **Malware / acceso no autorizado** | Ransomware que cifra los archivos o cuenta con permisos excesivos | Exposición de documentos y sectores | Cifrado o borrado de movimientos y de la auditoría |
| **Desastre** | Incendio, inundación o corte prolongado en el servidor | Indisponibilidad total | Pérdida total si las copias están en el mismo equipo/ubicación |

Conclusión: ninguna medida del esquema (restricciones, trigger) sustituye las copias de seguridad. Las restricciones evitan datos *inválidos*, no datos *incorrectos pero válidos*.

## 3. Relaciones del esquema y dónde interviene el trigger

Diagramas: `diagramas/esquema_er.png` (relaciones) y `diagramas/mapa_componentes.png` (componentes). Fuentes editables: `.mmd`.

```mermaid
erDiagram
    Cliente   ||--o{ Entrega   : recibe
    Cisterna  ||--o{ Entrega   : despacha
    Producto  ||--o{ Entrega   : es_entregado
    Cisterna  ||--o{ CargaAgua : se_carga
    Producto  ||--o{ CargaAgua : es_cargado
    Entrega   ||--o{ AuditoriaEntrega : "trigger (sin FK)"
```

- **Claves foráneas reales:** `CargaAgua → Cisterna, Producto` y `Entrega → Cliente, Cisterna, Producto`.
- **Procedimientos PA3:** `usp_RegistrarCarga` registra la entrada y actualiza el saldo; `Sp_RegistrarEntrega` registra la salida y descuenta el saldo. El saldo se mantiene **solo** en ellos.
- **Trigger `trg_Entrega_Auditoria`:** interviene únicamente sobre `dbo.Entrega` (AFTER INSERT/UPDATE/DELETE). Escribe en `AuditoriaEntrega` usando `inserted`/`deleted`. **No toca el saldo, no impide el cambio y no lo revierte.**
- **Sin FK hacia `Entrega`:** `AuditoriaEntrega` conserva la huella aun si la fila se borra.
- **Funciones PA4** (`fn_PorcentajeDisponibleCisterna`, `fn_EntregasPorSector`) solo consultan saldo y reparto, útiles para comparar estados entre copias.

## 4. Qué cubre y qué no cada mecanismo

| Mecanismo | Detecta el error | Corrige el error | Protege ante pérdida de la base |
|---|---|---|---|
| Restricciones `CHECK`/FK | Solo valores inválidos | No | No |
| Trigger de auditoría | Sí (quién, cuándo, antes/después) | No | No (la auditoría vive en la misma base) |
| Copias completa + diferencial + log (FULL) | No | Sí, restaurando a un estado anterior | Sí, si se guardan fuera del origen |

## 5. Incidente simulado (Actividad 4, parte de Helen)

Datos de laboratorio: carga de 1 000 L y entrega de 300 L (`evaluación integral/01_DatosPrueba.sql`), saldo esperado 700 L. Tras las copias, se cambia la entrega objetivo a 350 L (`evaluación integral/05_Contingencia.sql`).

| Punto | Entrega objetivo | Saldo de la cisterna |
|---|---|---|
| Después de la carga y entrega (corte del completo) | 300 L | 700 L |
| Después de las entregas de 50 L y 25 L (antes del incidente) | 300 L | 625 L |
| Después del `UPDATE` indebido (origen afectado) | **350 L** | 625 L (no cambia) |

El saldo por movimientos (1 000 − 350 − 50 − 25 = 575 L) ya no coincide con el saldo registrado (625 L): ese desfase de 50 L es el rastro del error.

**Auditoría esperada para el mismo `EntregaID`:** `INSERT` (NULL → 300) y `UPDATE` (300 → 350), con fecha y usuario.

### Sustentación
- **¿Por qué 350 L pasa la restricción?** `CK_Entrega_Litros` solo exige `Litros > 0`. 350 es positivo, y el `UPDATE` directo no ejecuta ninguna regla de negocio (saldo o capacidad), porque esa lógica está en el procedimiento, no en la tabla.
- **¿Cómo ayuda la auditoría?** Identifica la fila exacta (`EntregaID`), el valor anterior y el nuevo, la hora y el usuario, sin reconstruirlo de memoria. Además fija la **hora del incidente**, que permite elegir la copia anterior a ella para restaurar.
- **Límite:** la auditoría no repara el dato; la recuperación se hace restaurando desde las copias (responsabilidad de Farid).

## 6. Evidencias de esta actividad
- `01_estado_inicial.png` — salida de `01_DatosPrueba.sql` (carga, entrega, saldo 700 L, `EntregaID`).
- `07_incidente_auditoria.png` — salida de `05_Contingencia.sql` (350 L y auditoría 300 → 350, mismo `EntregaID`).

*Pendiente: pegar aquí los valores reales observados (EntregaID, horas) una vez ejecutado el laboratorio.*
