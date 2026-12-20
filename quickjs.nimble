# Package

version     = "0.1.0"
author      = "Jonas Schubert Erlandsson, Hannes Elvemyr"
description = "QuickJS-ng, a JavaScript engine, compiled into your program"
license     = "MIT"
srcDir      = "src"

# Dependencies

requires "nim >= 2.0.0"

task test, "Run the tests":
  exec "nim c -r --hints:off -p:src tests/test_quickjs.nim"
