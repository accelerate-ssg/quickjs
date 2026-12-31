# Package

version     = "0.2.0"
author      = "Jonas Schubert Erlandsson, Hannes Elvemyr"
description = "QuickJS-ng, a JavaScript engine, compiled into your program or linked from a static library"
license     = "MIT"
srcDir      = "src"

# Dependencies

requires "nim >= 2.0.0"

task test, "Run the tests":
  exec "nim c -r --hints:off -p:src tests/test_quickjs.nim"

task lib, "Build the engine as static libraries in build/, both variants":
  exec "nim e --hints:off src/quickjspkg/build_library.nims build/libquickjs-dev.a"
  exec "nim e --hints:off src/quickjspkg/build_library.nims --release build/libquickjs-release.a"
