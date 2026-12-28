set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR AMD64)
if (CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
	set(CMAKE_CROSSCOMPILING OFF CACHE BOOL "")
	set(EXECUTABLE_SUFFIX ".exe")
endif ()

set(CMAKE_C_COMPILER_TARGET "x86_64-pc-windows-msvc")
set(CMAKE_CXX_COMPILER_TARGET "x86_64-pc-windows-msvc")

set(_CXXINIT_LLVM_HINTS "C:/Program Files/LLVM/bin")
if (DEFINED ENV{LLVM_ROOT} AND NOT "$ENV{LLVM_ROOT}" STREQUAL "")
	list(PREPEND _CXXINIT_LLVM_HINTS "$ENV{LLVM_ROOT}/bin")
endif ()

find_program(CXXINIT_LLVM_CLANG
	NAMES "clang${EXECUTABLE_SUFFIX}"
	HINTS ${_CXXINIT_LLVM_HINTS}
	REQUIRED
)
find_program(CXXINIT_LLVM_CLANGXX
	NAMES "clang++${EXECUTABLE_SUFFIX}"
	HINTS ${_CXXINIT_LLVM_HINTS}
	REQUIRED
)
find_program(CXXINIT_LLVM_RC
	NAMES "llvm-rc${EXECUTABLE_SUFFIX}"
	HINTS ${_CXXINIT_LLVM_HINTS}
	REQUIRED
)
unset(_CXXINIT_LLVM_HINTS)

set(COMPILER_ARGS
	"-g"             # Emit debug info in all configs so Release/ASan crashes can be symbolicated.
	"-ferror-limit=0" # Show all compiler errors instead of stopping after 20.
)

set(CMAKE_C_COMPILER
	"${CXXINIT_LLVM_CLANG}"
	${COMPILER_ARGS}
)
set(CMAKE_CXX_COMPILER
	"${CXXINIT_LLVM_CLANGXX}"
	${COMPILER_ARGS}
)
set(CMAKE_ASM_COMPILER
	"${CXXINIT_LLVM_CLANG}"
	${COMPILER_ARGS}
)
set(CMAKE_RC_COMPILER "${CXXINIT_LLVM_RC}")

# Use LLVM's lld-link (required for ThinLTO + /fat-lto-objects and faster linking).
set(CMAKE_LINKER_TYPE LLD)
# Embed CodeView debug info in object files (/Z7 equivalent, avoids mspdbsrv contention).
set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT "Embedded")
# Dynamic MSVC CRT: /MDd in Debug (debug heap + _ITERATOR_DEBUG_LEVEL=2), /MD in Release/ASan.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# -fstack-protector-strong: insert stack canaries in functions with buffers/address-taken locals.
# _MSVC_STL_HARDENING=1: ABI-compatible MSVC STL bounds/precondition checks in all configs.
# _MSVC_STL_DESTRUCTOR_TOMBSTONES=1: poison destroyed STL objects (19937) to catch use-after-destroy.
set(CMAKE_C_FLAGS_INIT "-fstack-protector-strong")
set(CMAKE_CXX_FLAGS_INIT "-fstack-protector-strong -D_MSVC_STL_HARDENING=1")
set(CMAKE_CXX_FLAGS_DEBUG_INIT "-D_MSVC_STL_DESTRUCTOR_TOMBSTONES=1")

# lld-link flags forwarded via -Wl,... (/DYNAMICBASE, /HIGHENTROPYVA, /NXCOMPAT are on by default for x64):
#   /DEBUG     : Generate PDB debug symbols.
#   /guard:cf  : Emit Control Flow Guard table (paired with -Xclang -cfguard).
#   /CETCOMPAT : Mark image compatible with Intel CET hardware Shadow Stack.
set(COMMON_LINKER_FLAGS "-Wl,/DEBUG,/guard:cf,/CETCOMPAT")

# Release linker flags:
#   -flto=thin       : Enable ThinLTO code generation in lld-link.
#   /OPT:REF         : Strip unreferenced functions/data.
#   /OPT:NOICF       : Keep unique addresses/frames for distinct functions.
#   /fat-lto-objects : Instruct lld-link to consume .llvm.lto bitcode from fat-LTO static libs (ignored by default).
set(RELEASE_LINKER_FLAGS "-flto=thin -Wl,/OPT:REF,/OPT:NOICF,/fat-lto-objects")

# ASan intentionally omits /fat-lto-objects so lld-link consumes the native COFF code from fat-LTO vcpkg libs.
set(ASAN_EXTRA_LINKER_FLAGS "-Wl,/OPT:REF,/OPT:NOICF")

set(CMAKE_EXE_LINKER_FLAGS_INIT "${COMMON_LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${COMMON_LINKER_FLAGS}")
set(CMAKE_EXE_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE_INIT "${RELEASE_LINKER_FLAGS}")

include("${CMAKE_CURRENT_LIST_DIR}/clang-windows-common.cmake")

# Disable MSVC STL ASan container annotations so ASan TUs link cleanly against non-ASan vcpkg static libs.
set(CMAKE_CXX_FLAGS_ASAN
	"${CMAKE_CXX_FLAGS_ASAN} -D_DISABLE_VECTOR_ANNOTATION -D_DISABLE_STRING_ANNOTATION -D_MSVC_STL_DESTRUCTOR_TOMBSTONES=1"
	CACHE STRING "" FORCE
)
foreach (LINKER_TYPE "EXE_LINKER" "SHARED_LINKER" "MODULE_LINKER")
	set(CMAKE_${LINKER_TYPE}_FLAGS_ASAN
		"${CMAKE_${LINKER_TYPE}_FLAGS_ASAN} ${ASAN_EXTRA_LINKER_FLAGS}"
		CACHE STRING "" FORCE
	)
endforeach ()
