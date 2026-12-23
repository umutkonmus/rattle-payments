#!/usr/bin/env bash
# A negative control. All edits are confined to a new, temporary Bazel package.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
flags=(--color=no --noshow_progress)
if [[ "${1:-}" == "--playground" ]]; then
  flags+=(--define checked=take)
elif [[ $# != 0 ]]; then
  echo 'Usage: bash tests/mutation.sh [--playground]' >&2
  exit 2
fi
bazel build "${flags[@]}" //payments:payments
package=$(mktemp -d proofcaseXXXXXX)
trap 'rm -rf -- "$package"' EXIT
cp -R payments/{BUILD.bazel,src,proofs} "$package/"
target="//$package:payments"
# A package or dependency error here must fail the test before the mutation.
bazel build "${flags[@]}" "$target"
sed 's/if request <= last /if request < last /' payments/src/lib.rt > "$package/src/lib.rt"
grep -q 'if request < last ' "$package/src/lib.rt"
if bazel build "${flags[@]}" "$target" > "$package/log" 2>&1; then
    echo 'FAIL: Rattle accepted a duplicate refund.' >&2
    exit 1
fi
cat "$package/log"
grep -Eiq 'refund-returns-clause-replay' "$package/log" || {
    echo 'INCONCLUSIVE: build failed without the expected refund diagnostic.' >&2
    exit 1
}
echo 'PASS: Rattle rejected the duplicate-refund mutation.'
