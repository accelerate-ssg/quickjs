# quickjs

[QuickJS-ng](https://github.com/quickjs-ng/quickjs) 0.18.0 for Nim. The engine
is compiled into your program from the C sources in this package, so there is
no library to install or ship.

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

## Updating the engine

See `src/quickjs/VENDORED.txt`. The sources are unmodified.

## Licence

MIT. QuickJS-ng is also MIT, see `src/quickjs/LICENSE`.
