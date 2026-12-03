# Stage 4 — Informe técnico sobre la prueba c100

**Proyecto Library · Amir Benites · 3 de diciembre de 2026**

## Alcance y criterio de aprobación

La pauta pide tres corridas medidas por nivel de concurrencia y descarta toda corrida con una tasa de error superior a cero. La prueba de JMeter combina cuatro rutas durante 60 segundos y arranca los 100 usuarios sin escalonarlos. Se conservó JDK 21, la base SQLite de benchmark y el heap fijo de 512 MB. Se usó la fila de `GET /books` para la métrica primaria del Stage 4, que se evalúa con 50 usuarios.

## Resultados de la entrega

| Verificación | Resultado |
|---|---|
| Build y suite Gradle | Pasaron con Temurin 21. |
| Métrica primaria c50 | El p95 mediano de `GET /books` bajó de 6.191,75 ms a 106 ms, una mejora de 98,29%. Las tres corridas de cada variante tuvieron 0% de errores. |
| Benchmark c100 | La serie oficial de JMeter sigue incompleta. Se conservaron los intentos fallidos como diagnóstico. |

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

## Para revisión docente

La evidencia sostiene la mejora de paginación en la métrica primaria de c50. Para c100, se obtuvo
una corrida exploratoria limpia con la versión paginada y dos ajustes de diagnóstico. La versión
original que devuelve los 10.000 libros sigue sin aportar la serie de tres corridas válidas a
512 MB. Por esa razón la entrega mantiene c100 como pendiente y conserva los fallos reproducibles.

Si se permiten ajustes de infraestructura y del acceso a datos, el siguiente ensayo debería
aplicar una configuración común a ambas variantes y repetir las tres mediciones en un entorno
controlado. Para conservar el baseline exacto del Stage 3, la evidencia adjunta permite revisar
c100 como límite observado de carga bajo las restricciones de la pauta.
