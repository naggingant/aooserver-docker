# SonoBus's connection server (aooserver, https://github.com/essej/aooserver),
# built from a pinned commit on a pinned Debian base.
#
# Dependabot bumps the two FROM digests (same tag, new digest); bump
# AOOSERVER_COMMIT by hand when upstream changes.

FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS build

ARG AOOSERVER_REPO=https://github.com/essej/aooserver.git
ARG AOOSERVER_COMMIT=81a4cf94cfc0b25a7efa8fdbb4d53a0ecf00f10b

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates git g++ make pkg-config libcurl4-openssl-dev \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git init -q . \
 && git remote add origin "$AOOSERVER_REPO" \
 && git fetch -q --depth 1 origin "$AOOSERVER_COMMIT" \
 && git checkout -q FETCH_HEAD \
 && test "$(git rev-parse HEAD)" = "$AOOSERVER_COMMIT"

# The one source change: upstream's 20 ms event timer (it passes server
# events to the log) can be set with AOOSERVER_TIMER_MS. Unset or invalid,
# it stays 20 ms, exactly as upstream. A longer interval, e.g. 250, saves
# CPU on small boards; the network thread blocks in poll() either way.
RUN grep -q 'startTimer(20);' Source/Main.cpp \
 && sed -i 's/startTimer(20);/startTimer([] { int ms = SystemStats::getEnvironmentVariable("AOOSERVER_TIMER_MS", "20").getIntValue(); return ms > 0 ? ms : 20; }());/' Source/Main.cpp \
 && grep -q 'AOOSERVER_TIMER_MS' Source/Main.cpp

# The Makefile asks pkg-config for libcurl, but the server never fetches a URL:
# JUCE_USE_CURL=0 and --as-needed keep libcurl out of the binary, so the
# runtime image needs only libc and libstdc++.
RUN cd Builds/LinuxMakefile \
 && CONFIG=Release CPPFLAGS="-DJUCE_USE_CURL=0" LDFLAGS="-Wl,--as-needed" \
      make -j"$(nproc)" \
 && strip build/aooserver \
 && install -D -m 755 build/aooserver /out/aooserver

FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979

ARG AOOSERVER_COMMIT=81a4cf94cfc0b25a7efa8fdbb4d53a0ecf00f10b
LABEL org.opencontainers.image.source="https://github.com/naggingant/aooserver-docker" \
      org.opencontainers.image.description="SonoBus connection server (aooserver), built from essej/aooserver" \
      org.opencontainers.image.revision.aooserver="${AOOSERVER_COMMIT}"

COPY --from=build /out/aooserver /usr/local/bin/aooserver

# No shell work needed at runtime; run as an unprivileged, nameless user.
USER 10998:10998
EXPOSE 10998/tcp 10998/udp
# aooserver quits cleanly on SIGINT (Ctrl-C) and ignores SIGTERM as PID 1.
STOPSIGNAL SIGINT
ENTRYPOINT ["/usr/local/bin/aooserver"]
CMD ["--port", "10998"]
