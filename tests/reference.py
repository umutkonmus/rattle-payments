"""Generate the demo trace independently using arbitrary precision arithmetic."""
from pathlib import Path
from difflib import unified_diff

LIMIT = 2**64 - 1


def transfer(sender, recipient, platform, amount):
    charge = amount * 250 // 10_000
    balances = sender - amount, recipient + amount - charge, platform + charge
    if min(balances) < 0 or max(balances) > LIMIT:
        return sender, recipient, platform, 0
    return (*balances, amount)


def refund(balance, cursor, seq, amount):
    if 0 < amount <= balance and seq > cursor:
        return balance - amount, seq, amount
    return balance, cursor, 0


def examples():
    yield "REFUND", "remaining", "last", "paid"
    remaining, cursor = 2500, 0
    for name, seq, amount in [
        ("partial", 1, 800), ("duplicate", 1, 800), ("second", 2, 500),
        ("late-retry", 1, 800), ("same-id-other-amount", 2, 50), ("zero", 3, 0),
        ("over", 3, 1201), ("exact", 3, 1200), ("empty", 4, 1),
    ]:
        remaining, cursor, paid = refund(remaining, cursor, seq, amount)
        yield name, remaining, cursor, paid
    yield "last-id", *refund(LIMIT, LIMIT, LIMIT, 1)
    yield "max-refund", *refund(LIMIT, 0, 1, LIMIT)
    yield "FEE", "gross", "commission"
    for name, amount in [("below", 39), ("threshold", 40), ("rounded", 199), ("max-fee", LIMIT)]:
        yield name, amount, amount * 250 // 10_000
    yield "TRANSFER", "sender", "recipient", "platform", "moved"
    for name, *args in [
        ("normal", 10000, 200, 0, 2500), ("all", 40, 0, 0, 40),
        ("zero-send", 12, 5, 1, 0), ("short", 50, 5, 1, 51),
        ("recipient-full", 50, LIMIT, 0, 40), ("platform-full", 50, 0, LIMIT, 40),
        ("exact-room", 40, LIMIT-39, LIMIT-1, 40), ("max-send", LIMIT, 0, 0, LIMIT),
    ]:
        yield name, *transfer(*args)


if __name__ == "__main__":
    trace = [" ".join(map(str, row)) for row in examples()]
    expected = Path(__file__).with_name("expected.txt").read_text().splitlines()
    if trace != expected:
        raise SystemExit("\n".join(unified_diff(expected, trace, "expected.txt", "model", lineterm="")))
    print(f"PASS: Python reference agrees with all {len(trace)-3} expected rows.")
