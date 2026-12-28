set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
if (CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
	set(CMAKE_CROSSCOMPILING OFF CACHE BOOL "")
endif ()

set(TARGET "x86_64-w64-mingw32")
set(CMAKE_C_COMPILER_TARGET ${TARGET})
set(CMAKE_CXX_COMPILER_TARGET ${TARGET})

include("${CMAKE_CURRENT_LIST_DIR}/clang-mingw-discovery.cmake")
cxxinit_resolve_mingw_toolchain(
	"${TARGET}"
	CXXINIT_MINGW_CLANG
	CXXINIT_MINGW_CLANGXX
	CXXINIT_MINGW_LLVM_RC
)

set(COMPILER_ARGS
	# Silence unused-argument warnings when clang acts as a linker driver for compile-only flags.
	"--start-no-unused-arguments"
	"-gcodeview"    # Emit Windows CodeView debug info (PDB-compatible) instead of DWARF.
	"--end-no-unused-arguments"
	"-ferror-limit=0" # Show all compiler errors instead of stopping after 20.
	"-fms-extensions" # Accept Microsoft language extensions used by Windows SDK headers.
	"-fms-hotpatch"   # Ensure functions can be hotpatched (required by some Windows hooks/debuggers).
)

set(CMAKE_C_COMPILER
	"${CXXINIT_MINGW_CLANG}"
	${COMPILER_ARGS}
)
set(CMAKE_CXX_COMPILER
	"${CXXINIT_MINGW_CLANGXX}"
	${COMPILER_ARGS}
)
set(CMAKE_ASM_COMPILER
	"${CXXINIT_MINGW_CLANG}"
	${COMPILER_ARGS}
)
set(CMAKE_RC_COMPILER "${CXXINIT_MINGW_LLVM_RC}")

# Use LLVM's LLD (required for ThinLTO + --fat-lto-objects and faster PE/COFF linking).
set(CMAKE_LINKER_TYPE LLD)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# -fstack-protector-strong: stack canaries against stack buffer overflows.
# _LIBCPP_HARDENING_MODE: llvm-mingw uses libc++; DEBUG enables comprehensive checks, FAST enables low-overhead checks.
set(CMAKE_C_FLAGS_INIT "-fstack-protector-strong")
set(CMAKE_CXX_FLAGS_INIT "-fstack-protector-strong")
set(CMAKE_CXX_FLAGS_DEBUG_INIT "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG")
set(CMAKE_CXX_FLAGS_RELEASE_INIT "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST")

# Consume .llvm.lto bitcode from fat-LTO static libs in Release (LLD ignores it by default in ASan/TSan).
# (--dynamicbase, --high-entropy-va, and --nxcompat are enabled by default in LLD.)
set(RELEASE_LINKER_FLAGS "-flto=thin -Wl,--fat-lto-objects")
set(CMAKE_EXE_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")

include("${CMAKE_CURRENT_LIST_DIR}/clang-windows-common.cmake")

foreach (CONFIG "ASAN" "TSAN")
	set(CMAKE_CXX_FLAGS_${CONFIG}
		"${CMAKE_CXX_FLAGS_${CONFIG}} -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG"
		CACHE STRING "" FORCE
	)
endforeach ()
