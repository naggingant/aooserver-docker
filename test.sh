#!/usr/bin/env bash
# Smoke test for a built image: it starts as a non-root user, accepts a TCP
# connection on 10998, links nothing beyond libc/libstdc++, and stops on
# SIGTERM. Usage: ./test.sh <image> (uses docker, or podman if ENGINE=podman).
set -euo pipefail

image="${1:?usage: test.sh <image>}"
engine="${ENGINE:-docker}"
name="aooserver-test-$$"
port="${TEST_PORT:-20998}"

cleanup() { "$engine" rm -f "$name" >/dev/null 2>&1 || true; }
trap cleanup EXIT

fail() { echo "FAIL: $*" >&2; "$engine" logs "$name" >&2 || true; exit 1; }

# Shared libraries: no libcurl or anything else unexpected.
libs="$("$engine" run --rm --entrypoint /usr/bin/ldd "$image" /usr/local/bin/aooserver)"
echo "$libs"
if grep -vE 'linux-vdso|ld-linux|libc\.so|libm\.so|libstdc\+\+|libgcc_s|libpthread|libdl|librt' <<<"$libs" | grep -q .; then
  fail "unexpected shared libraries"
fi

"$engine" run -d --name "$name" --read-only --cap-drop ALL \
  --security-opt no-new-privileges -p "127.0.0.1:$port:10998/tcp" -p "127.0.0.1:$port:10998/udp" "$image" >/dev/null

for _ in $(seq 20); do
  if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then break; fi
  sleep 0.5
done
(exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null || fail "no TCP listener on 10998"
[[ "$("$engine" inspect -f '{{.State.Running}}' "$name")" == true ]] || fail "not running"

uid="$("$engine" exec "$name" /usr/bin/id -u)"
[[ "$uid" != 0 ]] || fail "runs as root"

start=$(date +%s)
"$engine" stop -t 10 "$name" >/dev/null
took=$(( $(date +%s) - start ))
(( took < 10 )) || fail "ignored SIGTERM (took ${took}s, killed)"

echo "OK: listening, uid $uid, stopped in ${took}s"
