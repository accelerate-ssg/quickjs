## A thin binding to the C API of QuickJS-ng, and the engine itself, compiled
## into the program from the sources in quickjs/ (see VENDORED.txt there), or,
## with `-d:quickjsLib=/abs/path/libquickjs.a`, linked from a static library
## built from those sources by quickjspkg/build_library.nims.
## Not all of the API is bound: add what you need.
##
## Everything is bound through the header rather than declared again: how a
## JSValue is laid out differs between targets, and half the API is macros
## and inline functions.

import std/[os, strutils]
import quickjspkg/flags

const
  # An absolute path, so that the directory, with its list.h and cutils.h,
  # is not on the include path of every other C file in the build.
  quickjs_h = (currentSourcePath().parentDir / "quickjs/quickjs.h").replace('\\', '/')

  # A static library of the engine to link instead of compiling it. The
  # header is still the one above, so the library must be built from these
  # sources: see the version check below.
  quickjsLib {.strdefine.} = ""

when quickjsLib == "":
  # The flags are in quickjspkg/flags.nim, shared with build_library.nims.
  const engine_flags = engineFlags(defined(windows), defined(release) or defined(danger))
  {.compile("quickjs/quickjs.c", engine_flags).}
  {.compile("quickjs/dtoa.c", engine_flags).}
  {.compile("quickjs/libregexp.c", engine_flags).}
  {.compile("quickjs/libunicode.c", engine_flags).}
else:
  when not isAbsolute(quickjsLib):
    {.error: "-d:quickjsLib must be an absolute path, not " & quickjsLib.}
  when not fileExists(quickjsLib):
    {.error: "-d:quickjsLib: no such file: " & quickjsLib.}
  {.passL: quoteShell(quickjsLib).}
  # The library defines a symbol named after the package version it was
  # built from (quickjspkg/version.c), and this refers to the one of this
  # version. A library of another version therefore fails to link, with
  # "undefined symbol quickjs_nim_library_version_0_2_0", instead of
  # misbehaving with a header it was not compiled against.
  {.emit: "extern const int " & versionSymbol() & ";\n" &
    "const int *const quickjs_nim_version_check = &" & versionSymbol() & ";".}

when not defined(windows):
  {.passL: "-lm".}

type
  JSRuntime* {.importc, header: quickjs_h, incompleteStruct.} = object
  JSContext* {.importc, header: quickjs_h, incompleteStruct.} = object
  JSModuleDef* {.importc, header: quickjs_h, incompleteStruct.} = object
  JSValue* {.importc, header: quickjs_h, bycopy.} = object
  JSAtom* {.importc, header: quickjs_h.} = uint32
  JSClassID* {.importc, header: quickjs_h.} = uint32

  JSPropertyEnum* {.importc, header: quickjs_h, bycopy.} = object
    is_enumerable*: bool
    atom*: JSAtom

  JSPropertyDescriptor* {.importc, header: quickjs_h, bycopy.} = object
    flags*: cint
    value*, getter*, setter*: JSValue

  JSArguments* = ptr UncheckedArray[JSValue]
  # raises: [] on every callback is what keeps a Nim exception from being
  # carried through the engine's C frames: the compiler checks it.
  JSCFunction* = proc (ctx: ptr JSContext, this: JSValue, argc: cint,
                       argv: JSArguments): JSValue {.cdecl, raises: [].}
  JSClassFinalizer* = proc (rt: ptr JSRuntime, val: JSValue)
                           {.cdecl, raises: [].}
  JSRejectionTracker* = proc (ctx: ptr JSContext, promise, reason: JSValue,
                              is_handled: bool, opaque: pointer)
                             {.cdecl, raises: [].}

  JSClassDef* {.importc, header: quickjs_h, bycopy.} = object
    # Every field is listed, because one that is not would be left
    # uninitialized.
    class_name*: cstring
    finalizer*: JSClassFinalizer
    gc_mark*, call*, exotic*: pointer

const
  JS_EVAL_TYPE_GLOBAL* = 0.cint
  JS_EVAL_TYPE_MODULE* = 1.cint
  JS_EVAL_FLAG_COMPILE_ONLY* = (1 shl 5).cint
  JS_PROP_CONFIGURABLE* = 1.cint
  JS_PROP_WRITABLE* = 2.cint
  JS_PROP_ENUMERABLE* = 4.cint
  JS_PROP_C_W_E* = 7.cint
  JS_GPN_STRING_MASK* = 1.cint
  JS_GPN_ENUM_ONLY* = (1 shl 4).cint
  JS_PROMISE_NOT_A_PROMISE* = -1.cint
  JS_PROMISE_PENDING* = 0.cint
  JS_PROMISE_FULFILLED* = 1.cint
  JS_PROMISE_REJECTED* = 2.cint
  JS_ABORT_ON_LEAKS* = 0x10C000'u64

let
  JS_UNDEFINED* {.importc, header: quickjs_h, nodecl.}: JSValue
  JS_NULL* {.importc, header: quickjs_h, nodecl.}: JSValue
  JS_EXCEPTION* {.importc, header: quickjs_h, nodecl.}: JSValue

{.push importc, header: quickjs_h, cdecl, raises: [].}

# The runtime and its contexts
proc JS_NewRuntime*(): ptr JSRuntime
proc JS_FreeRuntime*(rt: ptr JSRuntime)
proc JS_UpdateStackTop*(rt: ptr JSRuntime)
proc JS_SetDumpFlags*(rt: ptr JSRuntime, flags: uint64)
proc JS_NewContext*(rt: ptr JSRuntime): ptr JSContext
proc JS_FreeContext*(ctx: ptr JSContext)
proc JS_GetContextOpaque*(ctx: ptr JSContext): pointer
proc JS_SetContextOpaque*(ctx: ptr JSContext, opaque: pointer)
proc JS_GetGlobalObject*(ctx: ptr JSContext): JSValue

# Values. One that is returned is owned by the caller; one that is passed
# is borrowed, except where a comment says it is taken.
proc JS_FreeValue*(ctx: ptr JSContext, v: JSValue)
proc JS_DupValue*(ctx: ptr JSContext, v: JSValue): JSValue
proc JS_VALUE_GET_PTR*(v: JSValue): pointer
proc JS_NewBool*(ctx: ptr JSContext, v: bool): JSValue
proc JS_NewInt32*(ctx: ptr JSContext, v: int32): JSValue
proc JS_NewInt64*(ctx: ptr JSContext, v: int64): JSValue
proc JS_NewFloat64*(ctx: ptr JSContext, v: cdouble): JSValue
proc JS_NewStringLen*(ctx: ptr JSContext, s: pointer, len: csize_t): JSValue
proc JS_IsNumber*(v: JSValue): bool
proc JS_IsBigInt*(v: JSValue): bool
proc JS_IsBool*(v: JSValue): bool
proc JS_IsNull*(v: JSValue): bool
proc JS_IsUndefined*(v: JSValue): bool
proc JS_IsException*(v: JSValue): bool
proc JS_IsString*(v: JSValue): bool
proc JS_IsSymbol*(v: JSValue): bool
proc JS_IsObject*(v: JSValue): bool
proc JS_IsArray*(v: JSValue): bool
proc JS_IsError*(v: JSValue): bool
proc JS_IsFunction*(ctx: ptr JSContext, v: JSValue): bool
proc JS_IsStrictEqual*(ctx: ptr JSContext, a, b: JSValue): bool
proc JS_IsSameValue*(ctx: ptr JSContext, a, b: JSValue): bool
proc JS_ToBool*(ctx: ptr JSContext, v: JSValue): cint
proc JS_ToFloat64*(ctx: ptr JSContext, res: ptr cdouble, v: JSValue): cint
proc JS_ToCStringLen*(ctx: ptr JSContext, len: ptr csize_t,
                      v: JSValue): cstring
proc JS_FreeCString*(ctx: ptr JSContext, s: cstring)
proc JS_JSONStringify*(ctx: ptr JSContext, v, replacer, space: JSValue): JSValue

# Objects
proc JS_NewAtomLen*(ctx: ptr JSContext, s: cstring, len: csize_t): JSAtom
proc JS_NewAtomUInt32*(ctx: ptr JSContext, n: uint32): JSAtom
proc JS_ValueToAtom*(ctx: ptr JSContext, v: JSValue): JSAtom
proc JS_FreeAtom*(ctx: ptr JSContext, atom: JSAtom)
proc JS_AtomToString*(ctx: ptr JSContext, atom: JSAtom): JSValue
proc JS_NewObject*(ctx: ptr JSContext): JSValue
proc JS_NewObjectClass*(ctx: ptr JSContext, class: JSClassID): JSValue
proc JS_NewArrayFrom*(ctx: ptr JSContext, count: cint,
                      values: ptr JSValue): JSValue ## takes the values
proc JS_SetLength*(ctx: ptr JSContext, obj: JSValue, len: int64): cint
proc JS_GetLength*(ctx: ptr JSContext, obj: JSValue, res: ptr int64): cint
proc JS_GetProperty*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom): JSValue
proc JS_GetPropertyStr*(ctx: ptr JSContext, obj: JSValue,
                        name: cstring): JSValue
proc JS_GetPropertyInt64*(ctx: ptr JSContext, obj: JSValue,
                          index: int64): JSValue
proc JS_SetPropertyStr*(ctx: ptr JSContext, obj: JSValue, name: cstring,
                        val: JSValue): cint ## takes val
proc JS_SetProperty*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom,
                     val: JSValue): cint ## takes val
proc JS_DefinePropertyValue*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom,
                             val: JSValue, flags: cint): cint ## takes val
proc JS_DefinePropertyValueStr*(ctx: ptr JSContext, obj: JSValue,
                                name: cstring, val: JSValue,
                                flags: cint): cint ## takes val
proc JS_DefinePropertyGetSet*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom,
                              getter, setter: JSValue,
                              flags: cint): cint ## takes both
proc JS_HasProperty*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom): cint
proc JS_DeleteProperty*(ctx: ptr JSContext, obj: JSValue, atom: JSAtom,
                        flags: cint): cint
proc JS_GetPrototype*(ctx: ptr JSContext, obj: JSValue): JSValue
proc JS_GetOwnProperty*(ctx: ptr JSContext, desc: ptr JSPropertyDescriptor,
                        obj: JSValue, atom: JSAtom): cint
proc JS_GetOwnPropertyNames*(ctx: ptr JSContext,
                             tab: ptr ptr UncheckedArray[JSPropertyEnum],
                             len: ptr uint32, obj: JSValue, flags: cint): cint
proc JS_FreePropertyEnum*(ctx: ptr JSContext,
                          tab: ptr UncheckedArray[JSPropertyEnum], len: uint32)
proc JS_PreventExtensions*(ctx: ptr JSContext, obj: JSValue): cint
proc JS_FreezeObject*(ctx: ptr JSContext, obj: JSValue): cint
proc JS_NewCFunction*(ctx: ptr JSContext, fn: JSCFunction, name: cstring,
                      length: cint): JSValue
proc JS_NewProxy*(ctx: ptr JSContext, target, handler: JSValue): JSValue
proc JS_IsProxy*(v: JSValue): bool
proc JS_GetProxyTarget*(ctx: ptr JSContext, proxy: JSValue): JSValue
proc JS_GetProxyHandler*(ctx: ptr JSContext, proxy: JSValue): JSValue

# Classes
proc JS_NewClassID*(rt: ptr JSRuntime, id: ptr JSClassID): JSClassID
proc JS_NewClass*(rt: ptr JSRuntime, id: JSClassID, def: ptr JSClassDef): cint
proc JS_SetClassProto*(ctx: ptr JSContext, id: JSClassID,
                       proto: JSValue) ## takes proto
proc JS_GetOpaque*(obj: JSValue, id: JSClassID): pointer
proc JS_GetAnyOpaque*(obj: JSValue, id: ptr JSClassID): pointer
proc JS_SetOpaque*(obj: JSValue, opaque: pointer): cint
proc js_malloc*(ctx: ptr JSContext, size: csize_t): pointer
proc js_free_rt*(rt: ptr JSRuntime, p: pointer)

# Running code
proc JS_Eval*(ctx: ptr JSContext, input: cstring, len: csize_t,
              filename: cstring, flags: cint): JSValue
proc JS_EvalFunction*(ctx: ptr JSContext, fn: JSValue): JSValue ## takes fn
proc JS_Call*(ctx: ptr JSContext, fn, this: JSValue, argc: cint,
              argv: ptr JSValue): JSValue
proc JS_GetModuleNamespace*(ctx: ptr JSContext, m: ptr JSModuleDef): JSValue

# Exceptions, promises and jobs
proc JS_Throw*(ctx: ptr JSContext, v: JSValue): JSValue ## takes v
proc JS_ThrowTypeError*(ctx: ptr JSContext, format: cstring): JSValue {.varargs.}
proc JS_GetException*(ctx: ptr JSContext): JSValue
proc JS_NewError*(ctx: ptr JSContext): JSValue
proc JS_PromiseResult*(ctx: ptr JSContext, promise: JSValue): JSValue
proc JS_SetHostPromiseRejectionTracker*(rt: ptr JSRuntime,
                                        cb: JSRejectionTracker,
                                        opaque: pointer)
proc JS_ExecutePendingJob*(rt: ptr JSRuntime, ctx: ptr ptr JSContext): cint

{.pop.}

proc promise_state(ctx: ptr JSContext, promise: JSValue): cint
  {.importc: "(int)JS_PromiseState", header: quickjs_h, cdecl, raises: [].}

proc JS_PromiseState*(ctx: ptr JSContext, promise: JSValue): cint =
  promise_state(ctx, promise)
