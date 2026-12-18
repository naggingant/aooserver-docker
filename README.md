# aooserver-docker

A container image of [SonoBus](https://sonobus.net)'s connection server,
[`aooserver`](https://github.com/essej/aooserver), for amd64 and arm64.

```
ghcr.io/naggingant/aooserver:latest
```

- Built from a pinned upstream commit (`AOOSERVER_COMMIT` in the
  `Dockerfile`) on a pinned `debian:trixie-slim` digest.
- The binary is built without libcurl (it never fetches a URL), so the image
  holds only Debian's base plus one binary.
- Runs as an unprivileged user (uid 10998) and needs no writable filesystem
  and no capabilities.

## Run

The server listens on TCP **and** UDP 10998; SonoBus clients need both.

```sh
docker run -d --name aooserver --read-only --cap-drop ALL \
  --security-opt no-new-privileges \
  -p 10998:10998/tcp -p 10998:10998/udp \
  ghcr.io/naggingant/aooserver:latest
```

The server must see each client's real address (it tells peers where to
reach each other), so publish the port with Docker's normal port mapping, not
through a proxy that rewrites the source address.

Arguments after the image name replace the default `--port 10998`; see
`aooserver -h` (`--logdir`, `--blocklist`). In SonoBus, set the connection
server to `<host>:10998`.

### Settings

| Variable | Default | What it does |
|---|---|---|
| `AOOSERVER_TIMER_MS` | `20` (upstream's) | How often the server's events are passed to the log. Upstream's 20 ms wakes two threads ~200 times a second, about 1% of a core on a small ARM board while idle; `250` cuts that about tenfold. The network thread is not affected. |

This is the image's only change to upstream's code: unset, it behaves
exactly like upstream.

## Updates

- **Debian base:** Dependabot checks daily and opens a pull request with the
  new digest. Merging it rebuilds and publishes.
- **GitHub Actions:** the same, monthly, with the new commit.
- **aooserver itself:** upstream changes rarely; bump `AOOSERVER_COMMIT` by
  hand.

Every push to `main` builds both architectures on native runners, runs
`test.sh` against each, and publishes `latest` plus the short commit as a tag.
Pull requests only build and test. The per-architecture `build-<sha>-<arch>`
tags are intermediate and can be deleted.

## License

aooserver, AOO and JUCE keep their own licenses; see the upstream
repository. This repository holds only the build files.
