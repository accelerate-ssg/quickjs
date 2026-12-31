import std/[os, strutils, unittest]
import quickjs
import quickjspkg/flags

template with_context(body: untyped) =
  ## Aborts when `body` leaves a value behind.
  let rt {.inject.} = JS_NewRuntime()
  JS_SetDumpFlags(rt, JS_ABORT_ON_LEAKS)
  let ctx {.inject.} = JS_NewContext(rt)
  body
  JS_FreeContext(ctx)
  JS_FreeRuntime(rt)

proc eval(ctx: ptr JSContext, code: string,
          flags = JS_EVAL_TYPE_GLOBAL): JSValue =
  JS_Eval(ctx, code.cstring, code.len.csize_t, "test.js", flags)

proc text(ctx: ptr JSContext, value: JSValue): string =
  ## Takes `value`.
  var len: csize_t
  let chars = JS_ToCStringLen(ctx, addr len, value)
  result = newString(len)
  if len > 0: copyMem(addr result[0], chars, len)
  JS_FreeCString(ctx, chars)
  JS_FreeValue(ctx, value)

proc add(ctx: ptr JSContext, this: JSValue, argc: cint,
         argv: JSArguments): JSValue {.cdecl, raises: [].} =
  var sum = 0.0
  for i in 0 ..< argc:
    var n: cdouble
    if JS_ToFloat64(ctx, addr n, argv[i]) < 0: return JS_EXCEPTION
    sum += n
  JS_NewFloat64(ctx, sum)

suite "QuickJS":
  test "runs current JavaScript":
    with_context:
      check ctx.text(ctx.eval("""
        const { a, ...rest } = { a: 1, b: 2n ** 64n, c: "å" };
        `${a} ${Object.values(rest).join(" ")} ${[3, 1].toSorted()}`
      """)) == "1 18446744073709551616 å 1,3"

  test "a script calls Nim":
    with_context:
      let global = JS_GetGlobalObject(ctx)
      check JS_SetPropertyStr(ctx, global, "add",
                              JS_NewCFunction(ctx, add, "add", 2)) == 1
      JS_FreeValue(ctx, global)
      check ctx.text(ctx.eval("add(1, 2.5)")) == "3.5"

  test "an error is an exception with a message":
    with_context:
      check JS_IsException(ctx.eval("throw new TypeError('boom')"))
      let error = JS_GetException(ctx)
      check JS_IsError(error)
      check ctx.text(error) == "TypeError: boom"

  test "a module may await":
    with_context:
      let promise = ctx.eval("globalThis.x = await Promise.resolve(7)",
                             JS_EVAL_TYPE_MODULE)
      var job_ctx: ptr JSContext
      while JS_ExecutePendingJob(rt, addr job_ctx) > 0: discard
      check JS_PromiseState(ctx, promise) == JS_PROMISE_FULFILLED
      JS_FreeValue(ctx, promise)
      check ctx.text(ctx.eval("x")) == "7"

  test "endless recursion is an error and not a crash":
    with_context:
      check JS_IsException(ctx.eval("(function f() { return f() + 1 })()"))
      check ctx.text(JS_GetException(ctx)) ==
        "RangeError: Maximum call stack size exceeded"

  test "the version stamped into the library is the package's":
    const nimble = staticRead(currentSourcePath().parentDir.parentDir /
                              "quickjs.nimble")
    check ("version     = \"" & packageVersion & "\"") in nimble
