#!/usr/bin/env bash
# Run only the two targets in this Bazel module. Never disable application proofs.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
if [[ ! -x ../rattle-src/rattle/build/rattle ]]; then
  echo "Expected a built compiler at ../rattle-src/rattle/build/rattle" >&2
  exit 1
fi
flags=(--color=no --noshow_progress)
if [[ "${1:-}" == "--playground" ]]; then
  bin=../rattle-src/rattle/build/rattle
  expected=f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0
  printf '%s  %s\n' "$expected" "$bin" | sha256sum --check --status || { echo "Unexpected playground compiler. Check the upstream release." >&2; exit 1; }
  if compgen -G '../rattle-src/rattle/build/checked/*.tar' >/dev/null; then
    flags+=(--define checked=take)
  fi
elif [[ $# -ne 0 ]]; then
  echo 'Usage: bash verify.sh [--playground]' >&2
  exit 2
fi
bazel build "${flags[@]}" //payments:payments
actual=$(mktemp)
trap 'rm -f "$actual"' EXIT
bazel run "${flags[@]}" //demo:demo | tee "$actual"
diff -u tests/expected.txt "$actual"
echo 'PASS: Rattle contracts and 23 payment scenarios.'
