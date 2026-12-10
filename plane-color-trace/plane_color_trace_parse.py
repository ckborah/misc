#!/usr/bin/env python3
"""Count plane color programming per phase of the kms_color_pipeline plane-color-persist subtest.

usage: plane_color_trace_parse.py trace.txt [flips]
Reads an ftrace dump that contains the test's trace markers and the function events
for intel_color_plane_program_pipeline, icl_plane_update_noarm and intel_color_plane_commit_arm
(the last one is only reported, it is not checked). Exit status 1 if an
expectation is violated.
"""
import re
import sys
from collections import OrderedDict

MARK = re.compile(r"color-persist: (pipe-\S+-plane-\d+): (\S+) (begin|end)\s*$")
FUNC = re.compile(r":\s+(intel_color_plane_program_pipeline|icl_plane_update_noarm|intel_color_plane_commit_arm)\b")
PROG = "intel_color_plane_program_pipeline"
NOARM = "icl_plane_update_noarm"
ARM = "intel_color_plane_commit_arm"


def parse(lines):
    counts = OrderedDict()
    cur = None
    for line in lines:
        m = MARK.search(line)
        if m:
            plane, phase, edge = m.groups()
            if edge == "begin":
                cur = (plane, phase)
                counts.setdefault(cur, {PROG: 0, NOARM: 0, ARM: 0})
            else:
                cur = None
            continue
        f = FUNC.search(line)
        if f and cur is not None:
            counts[cur][f.group(1)] += 1
    return counts


def check(counts, flips):
    """(plane, phase) -> list of problems"""
    bad = []
    for (plane, phase), c in counts.items():
        if phase == "flip-only":
            if c[NOARM] < flips:
                bad.append((plane, phase, f"{NOARM} ran {c[NOARM]} times, expected at least {flips}: "
                            "the commits did not reach the plane update"))
            if c[PROG] != 0:
                bad.append((plane, phase, f"{PROG} ran {c[PROG]} times, expected 0"))
        else:
            if c[PROG] < 1:
                bad.append((plane, phase, f"{PROG} did not run, expected at least once"))
    return bad


def main():
    path = sys.argv[1]
    flips = int(sys.argv[2]) if len(sys.argv) > 2 else 20
    with open(path, errors="replace") as fh:
        counts = parse(fh)
    if not counts:
        print("no color-persist markers found in the trace (is tracing on, or copy_trace_marker unset?)")
        return 1
    print(f"{'plane':<18}{'phase':<20}{'update_noarm':>13}{'program_pipeline':>18}{'commit_arm':>12}")
    for (plane, phase), c in counts.items():
        print(f"{plane:<18}{phase:<20}{c[NOARM]:>13}{c[PROG]:>18}{c[ARM]:>12}")
    bad = check(counts, flips)
    print()
    for plane, phase, msg in bad:
        print(f"FAIL {plane} {phase}: {msg}")
    print("RESULT:", "FAIL" if bad else "OK")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
