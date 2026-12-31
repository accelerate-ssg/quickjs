## The C flags of the engine, in one place. `quickjs.nim` reads them when it
## compiles the engine into a program, and `build_library.nims` reads them
## when it builds the engine as a static library, so the two cannot drift.
##
## Pure Nim with no imports, so that it works at compile time, in the
## binding, and in NimScript, in the tool.

const
  ## The version of this package. It must be the one in quickjs.nimble: the
  ## tests check that. It is stamped into the library (see version.c), and
  ## the binding asks for that stamp, so a library built from other sources
  ## fails to link.
  packageVersion* = "0.2.0"

proc versionSymbol*(version = packageVersion): string =
  ## The C symbol that version.c defines in the library:
  ## quickjs_nim_library_version_0_2_0.
  result = "quickjs_nim_library_version_"
  for c in version:
    result.add(if c in {'0'..'9', 'a'..'z', 'A'..'Z'}: c else: '_')

proc engineFlags*(windows, release: bool): string =
  ## The flags the binding gives the engine's C files in `{.compile.}`.
  # The flags upstream's own build sets.
  result = "-std=gnu11 -funsigned-char -w -D_GNU_SOURCE"
  if windows:
    result.add " -DWIN32_LEAN_AND_MEAN -D_WIN32_WINNT=0x0601"
  # In a development build the engine is still optimized, or every test
  # crawls, and its assertions are left in. A release build gets Nim's own
  # optimization flags (below) and no assertions.
  if release: result.add " -DNDEBUG"
  else: result.add " -O2"

proc nimFlags*(cc: string, windows, release: bool): string =
  ## What Nim 2.4 itself puts before `engineFlags` when it compiles a
  ## `{.compile.}` file with the gcc or clang of its default config
  ## (config/nim.cfg and compiler/extccomp.nim), for `-d:release` or
  ## `-d:danger` and for a plain build with the default `--threads:on`.
  ## Only flags that change the code are here: not -ferror-limit and
  ## -fmax-errors. Not matched: --debuginfo (-g), --opt:size, --cc:vcc and
  ## other compilers, and -flto from -d:lto.
  result = "-fno-strict-aliasing"
  if windows:
    # The layout of bit-fields: it must agree with the program's.
    if cc == "gcc": result.add " -mno-ms-bitfields"
  else:
    # From std/private/threadtypes, with threads on (the default).
    result.add " -pthread"
  if release:
    result.add(if cc == "gcc": " -O3 -fno-ident -fno-math-errno" else: " -O3")

const
  ## The engine's C files, relative to the quickjs/ directory.
  engineSources* = ["quickjs.c", "dtoa.c", "libregexp.c", "libunicode.c"]
