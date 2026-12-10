#!/bin/bash
# Run the plane-color-persist subtest under function tracing and count how often the plane
# color programming runs in each phase. Run on the DUT; needs sudo.
# usage: trace-plane-color.sh [igt-build-dir] [results-dir] [subtest]
# Uses a private tracefs instance, so other users' tracing is not touched; the instance is
# removed on exit. Top-level trace_marker writes are copied into it (copy_trace_marker).
B=${1:-$HOME/chaitanya/igt-latest/build}
OUT=${2:-$HOME/chaitanya/igt-results/plane-color-persist}
HERE=$(cd "$(dirname "$0")" && pwd)
FLIPS=20
SUBTEST=${3:-plane-color-persist}
TR=/sys/kernel/tracing
sudo test -d $TR || TR=/sys/kernel/debug/tracing
INST=$TR/instances/plane-color-persist
mkdir -p "$OUT"

cleanup() {
	sudo sh -c "echo 0 > $INST/tracing_on; echo nop > $INST/current_tracer; : > $INST/set_ftrace_filter" 2>/dev/null
	sudo rmdir $INST 2>/dev/null
}
trap cleanup EXIT

sudo rmdir $INST 2>/dev/null
sudo mkdir $INST || { echo "cannot create $INST"; exit 2; }
sudo test -e $INST/options/copy_trace_marker || { echo "kernel has no copy_trace_marker option"; exit 2; }

sudo sh -c "
	echo 0 > $INST/tracing_on
	echo nop > $INST/current_tracer
	: > $INST/set_ftrace_filter
	echo intel_color_plane_program_pipeline >> $INST/set_ftrace_filter
	echo icl_plane_update_noarm >> $INST/set_ftrace_filter
	echo intel_color_plane_commit_arm >> $INST/set_ftrace_filter
	echo 1 > $INST/options/copy_trace_marker
	echo 16384 > $INST/buffer_size_kb
	echo function > $INST/current_tracer
	: > $INST/trace
" || exit 2

n=$(sudo grep -cE "^(intel_color_plane_program_pipeline|icl_plane_update_noarm|intel_color_plane_commit_arm)" $INST/set_ftrace_filter)
[ "$n" = 3 ] || { echo "ftrace filter has $n of 3 functions (is xe loaded, are they inlined?)"; exit 2; }

uname -r > "$OUT/kernel.txt"
sudo sh -c "echo 1 > $INST/tracing_on"
sudo env LD_LIBRARY_PATH="$B/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$B/tests/kms_color_pipeline" --run-subtest $SUBTEST > "$OUT/test.log" 2>&1
rc=$?
sudo sh -c "echo 0 > $INST/tracing_on"
sudo cat $INST/trace > "$OUT/trace.txt"

echo "test exit status: $rc ($(grep -cE '^(Dynamic subtest|Subtest).*: (SUCCESS|PASS)' "$OUT/test.log") passed, $(grep -cE ': FAIL' "$OUT/test.log") failed, $(grep -cE ': SKIP' "$OUT/test.log") skipped)"
python3 -I "$HERE/plane_color_trace_parse.py" "$OUT/trace.txt" $FLIPS | tee "$OUT/summary.txt"
prc=${PIPESTATUS[0]}
[ $rc -eq 0 ] && [ $prc -eq 0 ]
