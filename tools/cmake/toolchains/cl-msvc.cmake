set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR AMD64)
if (CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
	set(CMAKE_CROSSCOMPILING OFF CACHE BOOL "")
	set(EXECUTABLE_SUFFIX ".exe")
endif ()

set(CMAKE_C_COMPILER_TARGET "x86_64-pc-windows-msvc")
set(CMAKE_CXX_COMPILER_TARGET "x86_64-pc-windows-msvc")

set(CMAKE_C_COMPILER "cl.exe")
set(CMAKE_CXX_COMPILER "cl.exe")
set(CMAKE_ASM_MASM_COMPILER "ml64.exe")
set(CMAKE_RC_COMPILER "rc.exe")

# Embed CodeView debug info in .obj/.lib files (/Z7): no mspdbsrv.exe lock contention in parallel Ninja builds,
# self-contained static vcpkg libs (no LNK4099), and still produces a separate .pdb via /DEBUG at link time.
set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT "Embedded")
# Dynamic CRT: /MDd in Debug (enables debug heap + _ITERATOR_DEBUG_LEVEL=2), /MD in Release/ASan.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

string(JOIN " " COMMON_COMPILER_FLAGS
	"/utf-8"        # Treat source and execution character sets as UTF-8.
	"/guard:cf"     # Control Flow Guard: validate indirect call targets at runtime.
	"/guard:ehcont" # Emit EH Continuation metadata (whole-binary requirement; hardens x64 EH with CET).
	"/ZH:SHA_256"   # Use SHA-256 (instead of legacy MD5) for source checksums embedded in PDBs.
)

string(JOIN " " COMMON_LINKER_FLAGS
	"/DEBUG"        # Generate PDB debug info even in Release for crash symbolication.
	"/guard:cf"     # Emit Control Flow Guard metadata table into the PE image.
	"/guard:ehcont" # Emit EH Continuation target table into the PE image.
	"/CETCOMPAT"    # Mark image compatible with Intel CET hardware Shadow Stack.
)

string(JOIN " " RELEASE_OPT_FLAGS
	"/GL" # Whole Program Optimization (LTO): emit CIL bitcode for cross-library /LTCG optimization.
	"/Gw" # Package global data in individual COMDAT sections so the linker can strip unused globals.
	"/Gy" # Function-level linking: package functions in individual COMDATs for /OPT:REF dead-code stripping.
)

string(JOIN " " RELEASE_LINKER_FLAGS
	"/OPT:REF"          # Strip unreferenced functions and data (dead-code elimination).
	"/OPT:NOICF"        # Disable Identical COMDAT Folding so distinct functions keep unique addresses and stack frames.
	"/INCREMENTAL:NO"   # Required when combining /OPT:REF and /LTCG cleanly without LNK4075 warnings.
	"/LTCG:INCREMENTAL" # Link-Time Code Generation across all /GL static libraries, with incremental cache.
)

string(JOIN " " ASAN_C_FLAGS
	"/O2"                # Optimize so ASan runs fast while preserving checks.
	"/Oy-"               # Keep frame pointers for accurate ASan stack traces.
	"/Z7"                # Ensure synthesized std.ixx BMIs in ASan also emit debug info (avoids C5072 without D9025 in Debug).
	"/fsanitize=address" # Enable AddressSanitizer (heap/stack/global OOB and use-after-free detection).
)

string(JOIN " " ASAN_CXX_FLAGS
	"${ASAN_C_FLAGS}"
	# Disable MSVC STL container-overflow annotations so ASan TUs link cleanly with non-ASan vcpkg static libs.
	"/D_DISABLE_VECTOR_ANNOTATION"
	"/D_DISABLE_STRING_ANNOTATION"
	# Overwrite destroyed STL objects with a sentinel value (19937) to turn use-after-destroy into deterministic crashes.
	"/D_MSVC_STL_DESTRUCTOR_TOMBSTONES=1"
)

set(CMAKE_C_FLAGS_INIT "${COMMON_COMPILER_FLAGS}")
# _MSVC_STL_HARDENING=1 enables ABI-compatible STL bounds and precondition checks in all configs (including Release).
set(CMAKE_CXX_FLAGS_INIT "${COMMON_COMPILER_FLAGS} /D_MSVC_STL_HARDENING=1")
set(CMAKE_CXX_FLAGS_DEBUG_INIT "/D_MSVC_STL_DESTRUCTOR_TOMBSTONES=1")
set(CMAKE_C_FLAGS_RELEASE_INIT "${RELEASE_OPT_FLAGS}")
set(CMAKE_CXX_FLAGS_RELEASE_INIT "${RELEASE_OPT_FLAGS}")

set(CMAKE_EXE_LINKER_FLAGS_INIT "${COMMON_LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${COMMON_LINKER_FLAGS}")
set(CMAKE_EXE_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")

set(CMAKE_C_FLAGS_ASAN "${ASAN_C_FLAGS}" CACHE STRING "" FORCE)
set(CMAKE_CXX_FLAGS_ASAN "${ASAN_CXX_FLAGS}" CACHE STRING "" FORCE)
set(CMAKE_EXE_LINKER_FLAGS_ASAN "${RELEASE_LINKER_FLAGS}" CACHE STRING "" FORCE)
set(CMAKE_SHARED_LINKER_FLAGS_ASAN "${RELEASE_LINKER_FLAGS}" CACHE STRING "" FORCE)
set(CMAKE_MODULE_LINKER_FLAGS_ASAN "${RELEASE_LINKER_FLAGS}" CACHE STRING "" FORCE)
set(CMAKE_MAP_IMPORTED_CONFIG_ASAN "Release" "RelWithDebInfo" "MinSizeRel" "")
