# Rattle Payments

A small payment engine with executable examples and mathematical contracts. It models one captured payment and a transfer between three distinct accounts in a single currency. All amounts are unsigned 64-bit integers in minor units.

**What happens when a payment provider times out and the caller retries a refund?** Start with a capture of 2,500. The caller saves both the remaining amount and the highest accepted request number after every step.

| Request | Amount | Paid | Remaining | Last accepted | Reason |
| --- | ---: | ---: | ---: | ---: | --- |
| 1 | 800 | 800 | 1,700 | 1 | First partial refund |
| 1 | 800 | 0 | 1,700 | 1 | Retry |
| 2 | 500 | 500 | 1,200 | 2 | Second partial refund |
| 1 | 800 | 0 | 1,200 | 2 | Late retry |
| 3 | 1,201 | 0 | 1,200 | 2 | Over budget |
| 3 | 1,200 | 1,200 | 0 | 3 | Corrected amount |

The same state does two jobs. The remaining balance bounds cumulative payouts. The sequence number prevents a duplicate payout even when enough balance remains to pay twice.

## Rules and assumptions

- **Refund.** Call `refund(remaining, last, request, amount)` with `last = 0` for a fresh capture. The result is `(remaining, last, paid)`. A positive payout requires a strictly newer request, a nonzero amount and enough remaining balance. Every accepted request increases the cursor. Every zero payout preserves it. Consequently a replay of any previously accepted sequence cannot pay again on the same state history.
- **Commission.** The example charges 250 basis points per transfer, rounding down to a whole minor unit. Integer division by 40 avoids overflowing the multiplication in `gross * 250 / 10000`. A transfer of 39 costs 0 and 40 costs 1. Splitting a transfer can change the total fee.
- **Transfer.** Call `transfer(sender, recipient, platform, gross)`. The returned tuple contains the three updated balances and gross moved. The sender pays gross, the recipient gets gross minus the fee, and the platform gets the fee. Sending 2,500 from balances (10,000, 200, 0) yields (7,500, 2,638, 62). Insufficient funds or either credit overflowing leaves all three balances unchanged.
- **Conservation.** Contracts use mathematical natural numbers for totals. A total may exceed the largest single account. The program never adds the three balances into one machine integer.

## Reproduce the checks

For the [community Rattle playground](https://github.com/Divij-Bhoj/rattle-playground), place this directory beside its existing `rattle-src` directory. Run from the project root.

```bash
make playground
```

The playground option checks the expected compiler digest and reuses the playground's cached standard library results. Your own payment rules still go through proof checking. Only use caches from a source you trust.

For a separate build, use [Anthropic's instructions](https://github.com/anthropics/rattle/blob/main/rattle/README.md) to build Rattle on x86-64 Linux with AVX2. The Bazel module expects that checkout at `../rattle-src`, with its compiler at `../rattle-src/rattle/build/rattle`.

```bash
make verify
make mutation
```

| Check | What it establishes |
| --- | --- |
| `make check` | Recomputes the expected trace with Python integer arithmetic and checks shell syntax. This runs without Rattle. |
| `bash verify.sh` | Builds the Rattle library with its proof obligations, runs the demo and compares all 23 rows against the expected trace. |
| `bash tests/mutation.sh` | Builds a temporary copy, changes the replay guard from `<=` to `<` and expects the refund proof to fail. The original source stays intact. |

The negative test intentionally prints a compiler error. Its final line should say `PASS`. A failure to compile the unchanged copy fails the test.

## Read the code

- [Payment functions and contracts](payments/src/lib.rt)
- [AnTT proof configuration](payments/proofs/Lib.antt)
- [Executable examples](demo/src/main.rt) and [expected output](tests/expected.txt)
- [Independent Python reference](tests/reference.py)

## Scope

This is an educational model. It never moves real money, contacts a payment provider or stores secrets. It assumes serialized calls, unique increasing request numbers per capture and durable storage of the returned state. An older unseen request is rejected after a newer one succeeds. A rejected request can be corrected and retried. At the highest possible sequence number the caller must stop issuing new refunds for that capture.

Two callers using the same stale snapshot could each produce a payout. A real integration would need atomic persistence, concurrency control, provider idempotency and reconciliation. Transfers assume distinct accounts and do not deduplicate retries. The proof scope is the individual pure functions under [Rattle's research assumptions](https://github.com/anthropics/rattle#security-considerations). It excludes databases, scheduling, external services, the demo's printing code and the compiler's trusted components.
