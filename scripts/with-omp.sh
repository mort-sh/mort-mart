#!/bin/sh
set -eu
# Runs a command with one version of omp first on PATH, installed in its own folder so your own omp stays as it is.
# `make ci-gate` uses the version in .github/omp-version, `make ci-integration` the newest.
#
# Usage: with-omp.sh <version|latest|canary> <command> [argument...]

package=@oh-my-pi/pi-coding-agent
version="$1"
shift
case "$version" in [0-9]*) ;; *) version="$(bun pm view "$package@$version" version)" ;; esac
[ -n "$version" ] || { echo "with-omp: could not find that omp version" >&2; exit 1; }
folder="${XDG_CACHE_HOME:-$HOME/.cache}/mort-mart/omp-$version"
if [ ! -x "$folder/bin/omp" ]; then
  mkdir -p "$folder"
  BUN_INSTALL_GLOBAL_DIR="$folder/global" BUN_INSTALL_BIN="$folder/bin" bun add --global "$package@$version" >&2
fi
echo "with-omp: omp $version" >&2
PATH="$folder/bin:$PATH" exec "$@"
