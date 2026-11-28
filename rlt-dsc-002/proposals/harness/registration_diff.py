#!/usr/bin/env python3
"""P1 differential: baseline vs proposal encoder on the same inputs.
Usage: registration_diff.py <baseline_driver> <proposal_driver>"""
import random, subprocess, sys
rng = random.Random(1128)
printable = [bytes([c]) for c in range(0x20, 0x7f)]
accepted, rejected = [], []
for n in range(1, 65):
    for _ in range(40):
        accepted.append(b"".join(rng.choice(printable) for _ in range(n)))
accepted += [b"a" * 16, b"a" * 17, b"a" * 64, b" " * 3, b"~" * 48, b"Folding_User-01.x"]
rejected += [b"", b"ab\x00", b"\x00", b"tab\there", b"\x7f", "é".encode() * 3, b"a" * 15 + "é".encode(), b"\x1f"]
rejected += [b"a" * 65]  # rejected by both (length)
cases = accepted + rejected
inp = "".join((c.hex() if c else "-") + "\n" for c in cases)
run = lambda b: subprocess.run([b], input=inp, capture_output=True, text=True, check=True).stdout.splitlines()
base, prop = run(sys.argv[1]), run(sys.argv[2])
fails = 0
for i, c in enumerate(cases):
    if i < len(accepted):
        if not (base[i] == prop[i] and prop[i] != "REJECT"): fails += 1; print("FAIL accepted", c)
    else:
        expect_base = "REJECT" if len(c) > 64 else "accept"
        okb = (base[i] == "REJECT") == (expect_base == "REJECT")
        if not (prop[i] == "REJECT" and okb): fails += 1; print("FAIL rejected", c, base[i], prop[i])
print(f"accepted_inputs={len(accepted)} identical_encoding={len(accepted) if not fails else 'see failures'}")
print(f"newly_rejected_inputs={len(rejected)-1} (baseline accepted them): empty, NUL, control, DEL, non-ASCII")
print(f"# fails={fails}")
sys.exit(1 if fails else 0)
