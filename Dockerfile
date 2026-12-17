# syntax=docker/dockerfile:1.19
# Build the application with the project Gradle wrapper.
FROM eclipse-temurin:21-jdk-jammy AS build
WORKDIR /workspace
COPY gradlew settings.gradle build.gradle ./
COPY gradle ./gradle
# Resolve application dependencies before copying source files for layer reuse.
RUN chmod +x gradlew && printf '%s\n' 'allprojects { tasks.register("downloadDependencies") { doLast { configurations.runtimeClasspath.resolve(); configurations.compileClasspath.resolve() } } }' > /tmp/dependencies.gradle && ./gradlew --no-daemon -I /tmp/dependencies.gradle downloadDependencies
COPY src ./src
RUN ./gradlew --no-daemon installDist -x test
# Run the installed distribution with a JRE and an unprivileged user.
FROM ubuntu:22.04 AS runtime
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="/opt/java/openjdk/bin:${PATH}"
# CDS archives are optional startup caches and exceed the image size budget.
COPY --from=eclipse-temurin:21-jre-jammy --exclude=**/classes*.jsa /opt/java/openjdk/ /opt/java/openjdk/
RUN useradd --system --uid 10001 --create-home library && mkdir -p /data && chown library:library /data
WORKDIR /app
COPY --from=build --chown=library:library /workspace/build/install/library/ /app/
ENV DB_PATH=/data/database.db
ENV GRPC_BIND_HOST=0.0.0.0
EXPOSE 7070 50051
USER library
CMD ["/app/bin/library"]
