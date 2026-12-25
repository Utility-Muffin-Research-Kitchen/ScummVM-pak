#!/usr/bin/env bash
# Give files a build container wrote back to whoever runs the build.
#
#   scripts/own-build-files.sh IMAGE DIR...
#
# The toolchain containers run as root. On Linux, what they write to a mounted
# folder then belongs to root, and the next clean can't delete it: building for
# one toolchain after the other fails there. Docker Desktop and rootless Docker
# map the owner themselves, so this finds nothing to do on them.
set -euo pipefail

IMAGE="${1:?image}"
shift

for dir in "$@"; do
  [ -d "$dir" ] || continue
  foreign="$(find "$dir" ! -user "$(id -u)" -print -quit)"
  [ -n "$foreign" ] || continue
  echo "own-build-files: taking over what the container wrote in $dir"
  docker run --rm -v "$dir":/own "$IMAGE" chown -R "$(id -u):$(id -g)" /own
done
