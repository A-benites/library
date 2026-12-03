# Stage 4 — Informe técnico sobre la prueba c100

**Proyecto Library · Amir Benites · 3 de diciembre de 2026**

## Alcance y criterio de aprobación

La pauta pide tres corridas medidas por nivel de concurrencia y descarta toda corrida con una tasa de error superior a cero. La prueba de JMeter combina cuatro rutas durante 60 segundos y arranca los 100 usuarios sin escalonarlos. Se conservó JDK 21, la base SQLite de benchmark y el heap fijo de 512 MB. Se usó la fila de `GET /books` para la métrica primaria del Stage 4, que se evalúa con 50 usuarios.

## Resultados de la entrega

| Verificación | Resultado |
|---|---|
| Build y suite Gradle | Pasaron con Temurin 21. |
| Métrica primaria c50 | El p95 mediano de `GET /books` bajó de 6.191,75 ms a 106 ms, una mejora de 98,29%. Las tres corridas de cada variante tuvieron 0% de errores. |
| Benchmark c100 | El baseline original queda incompleto. La comparación ajustada tuvo 12 corridas sin errores, pero el p95 empeoró 31,5% y no sustituye al baseline exigido. |

## Fallos reproducidos con 100 usuarios

- **Memoria del baseline.** El servidor sin paginación agotó el heap al serializar el catálogo completo de 10.000 libros. La traza registra `OutOfMemoryError: Java heap space` dentro de Jackson. El problema se reprodujo en un reintento durante el calentamiento de ApacheBench.
- **Conexiones rechazadas.** Al iniciar los hilos de JMeter, `GET /books` registró `HttpHostConnectException`. Cambiar de `localhost` a `127.0.0.1` no eliminó esos fallos. En ese reintento, las tres corridas del baseline tuvieron 11,75%, 35,50% y 37,00% de error global. Las tres de la versión paginada tuvieron 37,00%, 36,50% y 35,75%.
- **Tiempos de espera en la carga mixta.** En las tres corridas IPv4 con paginación, las 100 muestras de `GET /loans/overdue` agotaron el tiempo de espera de respuesta. Esta ruta obtiene todos los préstamos antes de filtrar por fecha y, al materializar cada préstamo, ORMLite puede consultar el libro y el miembro asociados. La carga de esa ruta explica por qué un ensayo de ApacheBench sobre `/books` puede terminar mientras falla el escenario mixto.

## Evidencia

- [Informe principal del Stage 4](benchmark-stage-4.md)
- [Traza del agotamiento de memoria del baseline](bench/baseline/rejected-c100/server-c100.out.log)
- [JTL y estadísticas del baseline por IPv4](bench/baseline/c100-ipv4-512m/)
- [JTL y estadísticas de la versión paginada por IPv4](bench/after/c100-ipv4-512m/)

## Pruebas de diagnóstico a 512 MB

Se hicieron los cambios en copias de trabajo separadas. Las pruebas incluyen una captura de hilos durante la carga y se presentan como diagnósticos. La [documentación de Jetty](https://jetty.org/docs/jetty/12/programming-guide/server/http.html) describe la cola de conexiones pendientes que se ajustó para el experimento.

| Variante paginada | Rechazos de conexión | Tiempos de espera de `/loans/overdue` | Error global |
|---|---:|---:|---:|
| Cola de aceptación TCP de 256 | 0 | 100 | 100/400 (25,00%) |
| Cola de 256 y filtro de préstamos vencidos en SQL | 0 | 0 | 0/800 (0,00%) |

La captura de la primera prueba muestra 100 hilos en `LoanService.overdueLoans`. De esos, 99 esperaban el monitor de la misma conexión nativa `org.sqlite.core.NativeDB`. La cola evitó los rechazos en esa corrida, pero no redujo la contención de SQLite. El segundo cambio restringió la consulta a préstamos abiertos con vencimiento anterior a la fecha actual, antes de que ORMLite cargara las relaciones. La suite de Gradle pasó con ambos cambios. La prueba mixta completó 800 muestras sin error en aproximadamente 67 segundos, incluyendo el drenaje de las últimas solicitudes.

- [Captura de hilos, JTL y estadísticas de la prueba de cola](bench/after/c100-jetty-sql/queue-only/)
- [JTL y estadísticas de la prueba de cola y filtro](bench/after/c100-jetty-sql/queue-and-filter/)
- [Parche experimental de cola y filtro](bench/after/c100-jetty-sql/experiment.patch)

### Prueba del catálogo completo con trabajadores limitados

Se partió de la revisión 409c43f, anterior a la paginación. En una copia aislada se aplicaron
el filtro de préstamos vencidos, la cola de 256 y un grupo HTTP de 40 trabajadores, con un hilo
de aceptación y cuatro selectores. La aplicación mantuvo el heap de 512 MB y JMeter conservó
100 usuarios simultáneos. ApacheBench completó el calentamiento a 4,75 solicitudes/s sin fallos.

JMeter registró 53 errores de 533 muestras (9,94%). Fueron cierres sin respuesta HTTP, 45 en
`GET /books` y 8 en `GET /books/{id}`. El log de este ensayo no registró agotamiento de memoria.
Los ocho fallos de la ruta de detalle duraron de 29.999 a 30.010 ms. Ese patrón motivó un segundo
ensayo con el tiempo de inactividad del conector en 120 segundos. La [guía de módulos de Jetty](https://jetty.org/docs/jetty/12.1/operations-guide/modules/standard.html) documenta el valor de 30 segundos para su conector HTTP estándar.

- [JTL, estadísticas y captura de hilos del ensayo con 40 trabajadores](bench/baseline/c100-jetty-sql/worker-limit/)

Con el timeout de inactividad en 120 segundos, el calentamiento de ApacheBench volvió a registrar
un agotamiento de heap en Jackson y una respuesta no exitosa. Se detuvo el ensayo tras reproducir
el fallo. El timeout más amplio no dio una solución estable al catálogo completo.

- [Log y salida de ApacheBench con el timeout ampliado](bench/baseline/c100-jetty-sql/longer-idle-timeout/)
- [Parche experimental para la revisión anterior a paginación](bench/baseline/c100-jetty-sql/experiment.patch)

## Evaluación de los primeros ensayos

La evidencia sostiene la mejora de paginación en la métrica primaria de c50. El baseline original
que devuelve los 10.000 libros sigue sin aportar la serie de tres corridas c100 válidas a 512 MB.
La última comprobación con el plan guardado desde la interfaz tampoco pasó los calentamientos:
JMeter registró 8,25%, 15,75% y 9,25% de errores globales, por lo que no empezó la serie medida.
La entrega mantiene c100 como pendiente y conserva los fallos reproducibles.

También se ejecutó una comparación c100 con configuración común en las dos variantes. Sus 12 corridas
medidas terminaron sin errores, pero la paginación empeoró el p95 31,5% bajo esa carga mixta. Como
ambas variantes incorporaron ajustes adicionales, esos datos son diagnósticos y no reemplazan el
baseline original ni cambian el resultado primario de c50.

## Repetición con configuración común a 512 MB

Para comprobar si los hallazgos permitían completar c100, se prepararon dos copias de trabajo.
Una partió de la revisión 409c43f y devuelve el catálogo completo. La otra partió de la revisión
635c7ba y devuelve la primera página de libros. Ambas usaron el mismo archivo SQLite, JDK 21,
JMeter con 100 usuarios simultáneos, 60 segundos y los mismos cuatro samplers. Se aplicaron estos
ajustes en ambas copias:

- Cola de aceptación TCP de 256, un hilo de aceptación y dos selectores.
- Grupo HTTP de 20 hilos y timeout de inactividad del conector de 120 segundos.
- Filtro SQL para préstamos abiertos vencidos antes de cargar sus relaciones.

El límite de hilos afecta el paralelismo interno del servidor. El generador sigue arrancando los
100 usuarios en simultáneo y cuenta todos los fallos observados. Los resultados pertenecen al
experimento con configuración común y se conservan separados de las ejecuciones del Stage 3 original.

| Baseline ajustado, JMeter | Muestras totales | Errores globales | p95 de GET /books |
|---|---:|---:|---:|
| Medición 1 | 774 | 0 | 31.078,05 ms |
| Medición 2 | 775 | 0 | 30.842,50 ms |
| Medición 3 | 788 | 0 | 31.545,65 ms |

La mediana del p95 de GET /books fue de 31.078,05 ms. Cada respuesta exitosa tuvo una mediana
de 83.057 bytes registrados por JMeter.

| Versión paginada ajustada, JMeter | Muestras totales | Errores globales | p95 de GET /books |
|---|---:|---:|---:|
| Medición 1 | 1.193 | 0 | 39.618,00 ms |
| Medición 2 | 866 | 0 | 45.707,60 ms |
| Medición 3 | 1.000 | 0 | 40.879,00 ms |

| Mediana de tres corridas | Catálogo completo | Catálogo paginado |
|---|---:|---:|
| JMeter, p50 de GET /books | 6.189 ms | 293 ms |
| JMeter, p95 de GET /books | 31.078,05 ms | 40.879 ms |
| JMeter, p99 de GET /books | 34.439,48 ms | 45.557,44 ms |
| JMeter, GET /books por segundo | 3,031 | 4,576 |
| JMeter, bytes por GET /books exitoso | 83.057 | 463 |
| ApacheBench, GET /books por segundo | 6,90 | 1.296,89 |

ApacheBench completó tres corridas de 2.000 solicitudes por variante, todas sin fallos. Las tasas
fueron 6,90, 6,79 y 6,92 solicitudes/s para el catálogo completo y 1.312,00, 1.296,89 y 1.282,72
solicitudes/s para el catálogo paginado. Los calentamientos se excluyeron de las medianas.

**Resultado del reintento.** Las 12 corridas medidas de c100 completaron sin errores con la
configuración común y el heap exigido. En JMeter, la paginación redujo el p50 y los bytes, pero
el p95 de c100 subió 31,5% durante la carga mixta. El p95 de c50 del protocolo original sigue
siendo la métrica primaria y no se sustituye por estos resultados. Como el experimento incorpora
cambios en el servidor y en la consulta de préstamos de ambas variantes, su validez como
reemplazo del baseline original queda sujeta a la interpretación de la pauta por el profesor.

- [Seis mediciones, dashboards y parche del catálogo completo](bench/baseline/c100-common20/)
- [Seis mediciones, dashboards y parche de la versión paginada](bench/after/c100-common20/)

## Plan reconstruido en JMeter y verificación del baseline original

Se creó un plan vacío en la interfaz de JMeter 5.6.3. Se añadió el Thread Group y se configuraron
los parámetros de concurrencia, ramp-up, bucle y duración en su panel. Los componentes HTTP,
CSV y listeners previamente verificados se incorporaron con Merge y el JMX se guardó desde
la interfaz. El escenario conserva las cuatro rutas, el encabezado gzip y el acceso al CSV.

Se volvió a iniciar el baseline 409c43f sin los ajustes experimentales, con 512 MB y el mismo
archivo SQLite. ApacheBench pasó su calentamiento a 5,64 solicitudes/s. JMeter ejecutó las
cuatro rutas, pero los tres calentamientos tuvieron 33/400 (8,25%), 63/400 (15,75%) y 37/400
(9,25%) errores globales. Se descartaron por la regla de cero errores y no comenzó una serie
medida. La [evidencia del baseline sin ajustes](bench/baseline/c100-gui-plan/) se conserva
separada de las 12 corridas válidas con configuración común.

La validación CLI sobre la versión paginada con 10 usuarios y el plan guardado desde la interfaz
completó 220 muestras con cero errores y produjo un dashboard HTML. El JTL contiene los cuatro
samplers y solicitudes de detalle con distintos IDs. Consulte la
[evidencia de validación de la versión paginada](bench/after/gui-plan-check/).
