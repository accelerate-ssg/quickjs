/* Compiled into the prebuilt library only, by build_library.nims, which
   defines QUICKJS_NIM_VERSION_SYMBOL as versionSymbol() from flags.nim, for
   example quickjs_nim_library_version_0_1_0. In library mode quickjs.nim
   refers to the symbol of its own version, so a library from another
   version of the package is an undefined symbol at link time, not a crash
   at run time. */
const int QUICKJS_NIM_VERSION_SYMBOL = 1;
