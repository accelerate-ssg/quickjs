## Builds the engine as a static library, from the sources next to this
## file, for the platform it runs on, with the flags of flags.nim: the ones
## the binding uses when it compiles the engine into a program, and the ones
## Nim adds to them.
##
##   nim e --hints:off build_library.nims [--release] [--cc:gcc|clang] \
##     [--ar:ar] <output.a>
##   nim e --hints:off build_library.nims [--release] --name
##
## `--release` builds the variant for `-d:release` and `-d:danger`; without
## it, the one for development builds. `--name` prints the name of the
## release asset for this platform and variant instead of building.
## The compiler defaults to Nim's own default: clang on macOS, gcc elsewhere.
## Link the result with `-d:quickjsLib=<output.a>`.

import std/[os, strutils]
import flags

let here = currentSourcePath().parentDir
let sources = here.parentDir / "quickjs"

var
  release = false
  printName = false
  cc = when defined(macosx): "clang" else: "gcc"
  ar = "ar"
  output = ""
  seenScript = false

# paramStr holds Nim's own arguments too: ours are those after the script.
for i in 1 .. paramCount():
  let arg = paramStr(i)
  if not seenScript:
    seenScript = arg.endsWith("build_library.nims")
  elif arg == "--release": release = true
  elif arg == "--name": printName = true
  elif arg.startsWith("--cc:"): cc = arg[5 .. ^1]
  elif arg.startsWith("--ar:"): ar = arg[5 .. ^1]
  elif arg.startsWith("-"): quit "unknown option: " & arg
  else: output = arg

let
  platform = when defined(macosx): "macos" else: hostOS
  variant = if release: "release" else: "dev"

if printName:
  echo "libquickjs-", packageVersion, "-", platform, "-", hostCPU, "-",
    variant, ".a"
  quit 0

if output == "":
  quit "usage: nim e build_library.nims [--release] [--cc:..] [--ar:..] <output.a>"
if not fileExists(sources / "quickjs.c"):
  quit "no engine sources in " & sources

output = absolutePath(output)
# Next to the output, so that two builds at once do not share it.
let objects = output & ".objs"
mkDir objects

let cflags = nimFlags(cc, defined(windows), release) & " " &
  engineFlags(defined(windows), release)
var objs: seq[string]
var units: seq[(string, string)]
for name in engineSources: units.add (sources / name, "")
units.add (here / "version.c", " -DQUICKJS_NIM_VERSION_SYMBOL=" & versionSymbol())
for (src, extra) in units:
  let obj = objects / src.extractFilename.changeFileExt("o")
  echo "CC ", src.extractFilename, ": ", cflags, extra
  exec cc & " -c " & cflags & extra & " -o " & quoteShell(obj) & " " &
    quoteShell(src)
  objs.add quoteShell(obj)

if fileExists(output): rmFile output
exec ar & " rcs " & quoteShell(output) & " " & objs.join(" ")
rmDir objects
echo "built ", output, " (", variant, ", ", versionSymbol(), ")"
