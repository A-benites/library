# Apéndice E — Log de prompts de Stage 5

El registro conserva el mensaje del usuario tal como fue enviado. El identificador de la variante del modelo no estuvo disponible en la sesión.

<table>
  <thead>
    <tr><th>Número</th><th>Modelo</th><th>Prompt exacto</th><th>Archivos modificados</th></tr>
  </thead>
  <tbody>
    <tr>
      <td>1</td>
      <td>GPT-6 (Codex, variante no expuesta)</td>
      <td><pre>Ahora necesito hacer el stage 5, esta vez no me gusto como colocaste los prompts, ya que las versiones anteriores me lo hacian de mejor manera y con los mismos mensajes que te mande, para este ultimo stage quiero que lo hagas de la misma forma que los otros</pre></td>
      <td><ul>
        <li><code>src/main/java/cl/ucn/disc/arqsist/library/App.java</code></li>
        <li><code>src/main/java/cl/ucn/disc/arqsist/library/MemberClientApp.java</code></li>
        <li><code>Dockerfile</code></li>
        <li><code>.dockerignore</code></li>
        <li><code>docker-compose.yaml</code></li>
        <li><code>docs/c4-stage-5.md</code></li>
        <li><code>README.md</code></li>
        <li><code>docs/prompts-stage-5.md</code></li>
        <li><code>docs/memory/CURRENT.md</code></li>
      </ul></td>
    </tr>
  </tbody>
</table>

## Verificación de Stage 5

Los diagramas se renderizaron con PlantUML 1.2025.10. El build de Gradle pasó con Temurin 21. Los casos se ejecutaron con Docker Compose sobre un volumen de prueba nuevo.

| Caso | Comando o acción | Resultado observado |
|---:|---|---|
| 1 | `docker compose up -d --build` | `library` healthy |
| 2 | Abrir `http://localhost:7070` | Interfaz visible con 3 libros y 3 miembros iniciales |
| 3 | `curl http://localhost:7070/members` | Lista JSON con 3 miembros |
| 4 | `docker compose run --rm member-client` | Código 0 y miembros iniciales |
| 5 | `docker compose run --rm member-client 9999` | Código 1 y `member not found` |
| 6 | Registrar en la interfaz, ejecutar `down` y `up -d` | El miembro de prueba permaneció |
| 7 | `docker compose down -v` y `up -d` | Solo los 3 miembros iniciales |
| 8 | `docker compose exec library id` | `uid=10001(library)` |
| 9 | `docker compose stop library` y revisar logs | 1,57 s y ambos mensajes de apagado |
| 10 | Cambiar un comentario Java y ejecutar `docker compose build` | Capa de dependencias `CACHED` |
| 11 | `docker compose up -d` sin perfil | Solo `library` en ejecución |
| 12 | `docker image ls library:stage5` | 341 MB |

`docker compose config` pasó. En una copia temporal sin variables de entorno, `gradlew run` creó `database.db` y `runClient` conectó a `127.0.0.1`. Al terminar se retiraron los contenedores y el volumen de prueba.

La imagen usa un entorno Java 21 de Temurin generado con `jlink` sobre Ubuntu 22.04. Esta elección permitió cumplir el límite de tamaño. La etapa final parte de Ubuntu y no de la imagen completa de Temurin JRE.
