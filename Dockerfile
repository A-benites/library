# Build the application with the project Gradle wrapper.
FROM eclipse-temurin:21-jdk-jammy AS build
WORKDIR /workspace
COPY gradlew settings.gradle build.gradle ./
COPY gradle ./gradle
# Resolve application dependencies before copying source files for layer reuse.
RUN chmod +x gradlew && printf '%s\n' 'allprojects { tasks.register("downloadDependencies") { doLast { configurations.runtimeClasspath.resolve(); configurations.compileClasspath.resolve() } } }' > /tmp/dependencies.gradle && ./gradlew --no-daemon -I /tmp/dependencies.gradle downloadDependencies
COPY src ./src
RUN ./gradlew --no-daemon installDist -x test
# Create a small Temurin 21 runtime with the Java modules used by the application.
RUN jlink --add-modules java.se,jdk.unsupported,jdk.crypto.ec,jdk.management,jdk.zipfs,jdk.charsets --strip-debug --no-header-files --no-man-pages --output /opt/library-jre

# Run the installed distribution with a JRE and an unprivileged user.
FROM ubuntu:22.04 AS runtime
ENV JAVA_HOME=/opt/library-jre
ENV PATH="/opt/library-jre/bin:${PATH}"
COPY --from=build /opt/library-jre /opt/library-jre
RUN useradd --system --uid 10001 --create-home library && mkdir -p /data && chown library:library /data
WORKDIR /app
COPY --from=build --chown=library:library /workspace/build/install/library/ /app/
ENV DB_PATH=/data/database.db
ENV GRPC_BIND_HOST=0.0.0.0
EXPOSE 7070 50051
USER library
CMD ["/app/bin/library"]
