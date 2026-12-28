FROM dart:stable AS build

WORKDIR /workspace

COPY pubspec.yaml pubspec.lock ./
COPY shared/pubspec.yaml shared/
COPY server/pubspec.yaml server/
# Resolve only the Dart packages so the builder doesn't need Flutter.
RUN echo 'workspace: [server, shared]' > pubspec_overrides.yaml && dart pub get

WORKDIR /workspace/server
COPY shared/lib/ ../shared/lib/
COPY server/bin/ bin/
COPY server/lib/ lib/
COPY server/assets/ assets/
RUN dart compile exe bin/server.dart -o /workspace/server-bin
RUN dart compile exe bin/cleanup_sessions.dart -o /workspace/cleanup-sessions

FROM scratch

WORKDIR /app
COPY --from=build /runtime/ /
COPY --from=build /workspace/server-bin /server
COPY --from=build /workspace/cleanup-sessions /cleanup-sessions
COPY --from=build /workspace/server/assets/db/ assets/db/

EXPOSE 8080

ENTRYPOINT ["/server"]
