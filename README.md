# quickjs

[QuickJS-ng](https://github.com/quickjs-ng/quickjs) 0.18.0 for Nim. The engine
is compiled into your program from the C sources in this package, so there is
no library to install or ship. If compiling it into every program costs you
too much build time, you can link it from a static library instead: see
[A prebuilt engine](#a-prebuilt-engine).

```nim
requires "https://github.com/accelerate-ssg/quickjs.git#v0.1.0"
```

```nim
import quickjs

let
  rt = JS_NewRuntime()
  ctx = JS_NewContext(rt)
  code = "6 * 7"
  value = JS_Eval(ctx, code.cstring, code.len.csize_t, "example.js",
                  JS_EVAL_TYPE_GLOBAL)
var number: cdouble
discard JS_ToFloat64(ctx, addr number, value)
echo number                  # 42.0

JS_FreeValue(ctx, value)
JS_FreeContext(ctx)
JS_FreeRuntime(rt)
```

This is a thin binding: the names and the ownership rules are those of the C
API. A value you get back is yours to free. A value you pass is borrowed,
except where a comment in `src/quickjs.nim` says it is taken. Not all of the
API is bound.

- **Callbacks** are `raises: []`, since a Nim exception must not pass through
  the engine's C frames.
- **Leaks:** `JS_SetDumpFlags(rt, JS_ABORT_ON_LEAKS)` makes `JS_FreeRuntime`
  abort when a value is still held.
- **Windows:** the engine lets a script use 1 MB of stack, and a program gets
  2 MB. If yours needs more than what is left, link it with
  `--passL:"-Wl,--stack,8388608"`.

## A prebuilt engine

Compiling the engine's C takes several seconds, and Nim does it again for
every program, since each has its own cache. With `-d:quickjsLib` the binding
compiles none of it and links a static library of the engine instead:

```sh
nim c -d:quickjsLib=/abs/path/libquickjs-0.1.0-linux-amd64-dev.a app.nim
nim c -d:release -d:quickjsLib=/abs/path/libquickjs-0.1.0-linux-amd64-release.a app.nim
```

The path must be absolute. Use the `dev` library for development builds and
the `release` one with `-d:release` or `-d:danger`: they are built with the
flags the binding would use in each (`dev` is optimized and keeps the
engine's assertions, `release` has `-DNDEBUG`). The header still comes from
this package, so the library must be built from the same version of it. Each
library carries a symbol named after that version, and a library of another
version fails to link with an undefined `quickjs_nim_library_version_0_1_0`.
Without the define nothing changes.

**Building it.** `src/quickjspkg/build_library.nims` builds the library for
the platform it runs on, from the sources next to it, with the C flags in
`src/quickjspkg/flags.nim`, the file the binding also reads. It works on an
installed copy of the package, so you can build exactly the sources you
depend on:

```sh
tool=$(ls -d ~/.nimble/pkgs2/quickjs-0.1.0-*)/quickjspkg/build_library.nims
nim e --hints:off $tool /abs/path/libquickjs-dev.a
nim e --hints:off $tool --release /abs/path/libquickjs-release.a
```

`--cc:gcc` or `--cc:clang` and `--ar:...` choose the tools (by default those
of Nim: clang on macOS, gcc elsewhere); `--name` prints the release asset
name for this platform instead of building. In this repository,
`nimble lib` builds both into `build/`.

The library matches what Nim passes for the engine with its default gcc or
clang configuration and threads on: `-fno-strict-aliasing`, `-pthread`
outside Windows, `-mno-ms-bitfields` with gcc on Windows, and `-O3` (gcc:
`-O3 -fno-ident -fno-math-errno`) in a release build. It does not follow
`--debuginfo`, `--opt:size`, `-d:lto`, `--threads:off` or another C compiler.

**Release assets.** Each release (from a `v*` tag) has eight libraries,
`libquickjs-<version>-<os>-<cpu>-<variant>.a`, where `<os>` is `linux`,
`macos` or `windows`, `<cpu>` is `amd64` or `arm64` (Nim's names), and
`<variant>` is `dev` or `release`: built on `linux-amd64`, `macos-arm64`,
`macos-amd64` and `windows-amd64` (MinGW gcc). With them comes
`libquickjs-<version>-SHA256SUMS.txt`.

## Updating the engine

See `src/quickjs/VENDORED.txt`. The sources are unmodified.

## Licence

MIT. QuickJS-ng is also MIT, see `src/quickjs/LICENSE`.
