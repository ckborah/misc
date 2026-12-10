# plane-color-trace

Counts how often the i915/xe display driver programs the plane color
pipeline (`intel_color_plane_program_pipeline()`) in each phase of the
`plane-color-persist` IGT subtest.

The subtest is on
<https://github.com/ckborah/igt-sandbox/tree/wip/plane-color-persist-test>
(`tests/intel/kms_color_pipeline.c`). It writes a marker to the trace buffer
before and after each phase: 20 flip-only commits, plane off and on,
pipeline deselected, pipeline selected again.

## Usage

On the machine under test, with IGT built from that branch, xe (or i915)
loaded, no compositor running, and sudo available:

    ./trace-plane-color.sh [igt-build-dir] [results-dir]

It runs the subtest in a private tracefs instance (other users' tracing is
not touched, the instance is removed on exit), writes `trace.txt`, `test.log`
and `summary.txt` to the results directory, and prints a table of
`icl_plane_update_noarm` (control) and `intel_color_plane_program_pipeline`
calls per plane and phase.

## What is checked

- flip-only commits: at least 20 plane updates and 0 programming calls
- plane off and on, pipeline deselected, pipeline selected again: at least
  1 programming call each

The exit status is non-zero if the subtest fails or an expectation is not met.
On a kernel that programs the color on every update the flip-only phase shows
20 calls.

## Notes

- `plane_color_trace_parse.py` can be run on its own on a saved trace:
  `python3 plane_color_trace_parse.py trace.txt [flips]`.
- The two traced functions must not be inlined. Check that both are listed in
  `available_filter_functions`.
- Needs a kernel with `CONFIG_FUNCTION_TRACER` and the tracefs
  `copy_trace_marker` option.
