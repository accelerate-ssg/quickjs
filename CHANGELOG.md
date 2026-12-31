# Changelog

## [0.2.0] - 2026-12-31

- `-d:quickjsLib=/abs/path/libquickjs.a` links the engine from a static
  library instead of compiling it into the program. Without it nothing
  changes. A library of another version of the package fails to link.
- `src/quickjspkg/build_library.nims` (and `nimble lib`) builds that library,
  for development or release builds, with the flags in
  `src/quickjspkg/flags.nim`, which the binding now reads as well.
- CI tests both ways on Linux, macOS (ARM and Intel) and Windows, and
  attaches the libraries and their SHA-256 sums to each release.

## [0.1.0] - 2026-12-20

- QuickJS-ng 0.18.0 and a binding to the parts of its C API that
  [acc](https://github.com/accelerate-ssg/acc) uses.
