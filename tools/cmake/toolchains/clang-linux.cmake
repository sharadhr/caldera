set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
if (CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
	set(CMAKE_CROSSCOMPILING OFF CACHE BOOL "")
endif ()

set(COMPILER_ARGS
	"-g"             # Emit DWARF debug symbols in all configs for crash/profiler symbolication.
	"-stdlib=libc++" # Use LLVM's libc++ (modern C++23/26 + import std support).
	"-ferror-limit=0" # Show all compiler errors instead of stopping after 20.
)

set(CMAKE_C_COMPILER
	"clang"
	${COMPILER_ARGS}
)
set(CMAKE_CXX_COMPILER
	"clang++"
	${COMPILER_ARGS}
)
set(CMAKE_ASM_COMPILER
	"clang"
	${COMPILER_ARGS}
)
set(CMAKE_RC_COMPILER
	"llvm-rc"
)

# Use LLVM's LLD (required for ThinLTO + --fat-lto-objects and fast ELF linking).
set(CMAKE_LINKER_TYPE LLD)
# Combined with CheckPIESupported in project-warnings.cmake, enables PIE (ASLR for executables).
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

string(JOIN " " COMMON_COMPILER_FLAGS
	"-fstack-protector-strong" # Stack canaries to detect stack buffer overflows.
	"-fstack-clash-protection" # Probe stack pages sequentially to prevent stack-clash attacks jumping guard pages.
)

string(JOIN " " RELEASE_HARDENING_FLAGS
	"-flto=thin"           # Fast parallel ThinLTO across all static libraries.
	"-ffat-lto-objects"    # Embed both LLVM bitcode and native code so ASan/TSan can link native sections directly.
	"-U_FORTIFY_SOURCE"    # Clear any distro-default _FORTIFY_SOURCE before raising to level 3.
	"-D_FORTIFY_SOURCE=3"  # glibc dynamic object-size bounds checks on libc calls (requires optimization; never in Debug/ASan).
)

string(JOIN " " LINKER_FLAGS
	"-stdlib=libc++"
	"-static-libstdc++"           # Statically link libc++ for self-contained Linux binaries.
	"--start-no-unused-arguments"
	"--rtlib=compiler-rt"         # Use LLVM's compiler-rt builtins instead of libgcc.
	"--unwindlib=libunwind"       # Use LLVM's libunwind for exception unwinding.
	"-static-libgcc"              # Statically link runtime support library.
	"--end-no-unused-arguments"
	"-Wl,-z,relro,-z,now"         # Full RELRO: resolve all symbols at startup and mark GOT read-only (blocks GOT overwrite).
)

string(JOIN " " ASAN_COMPILE_FLAGS
	"-O1"                         # Light optimization: keeps ASan fast without destroying stack frames.
	"-fno-omit-frame-pointer"     # Preserve frame pointers for accurate ASan stack unwinding.
	"-fno-optimize-sibling-calls" # Disable tail-call optimization so call stacks aren't truncated.
	"-fsanitize=address,undefined" # Enable AddressSanitizer + UndefinedBehaviorSanitizer.
	"-fno-sanitize-recover=all"   # Terminate immediately with non-zero exit code on any UBSan error.
)
string(JOIN " " ASAN_LINK_FLAGS
	"-fsanitize=address,undefined" # Link the ASan + UBSan runtime libraries.
	"-fno-sanitize-recover=all"
)

string(JOIN " " TSAN_COMPILE_FLAGS
	"-O1"                         # Light optimization for TSan throughput with accurate call stacks.
	"-fno-omit-frame-pointer"     # Preserve frame pointers for TSan race stack traces.
	"-fno-optimize-sibling-calls" # Keep full call stacks in race reports.
	"-fsanitize=thread,undefined" # Enable ThreadSanitizer (data races) + UndefinedBehaviorSanitizer.
	"-fno-sanitize-recover=all"   # Abort immediately on any UBSan error.
)
string(JOIN " " TSAN_LINK_FLAGS
	"-fsanitize=thread,undefined" # Link the TSan + UBSan runtime libraries.
	"-fno-sanitize-recover=all"
)

foreach (CONFIG "ASAN" "TSAN")
	set(CMAKE_C_FLAGS_${CONFIG} "${${CONFIG}_COMPILE_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_CXX_FLAGS_${CONFIG}
		"${${CONFIG}_COMPILE_FLAGS} -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG"
		CACHE STRING "" FORCE
	)
	set(CMAKE_EXE_LINKER_FLAGS_${CONFIG} "${${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_SHARED_LINKER_FLAGS_${CONFIG} "${${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_MODULE_LINKER_FLAGS_${CONFIG} "${${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_MAP_IMPORTED_CONFIG_${CONFIG} "Release" "RelWithDebInfo" "MinSizeRel" "")
endforeach ()

set(CMAKE_C_FLAGS_INIT "${COMMON_COMPILER_FLAGS}")
set(CMAKE_CXX_FLAGS_INIT "${COMMON_COMPILER_FLAGS}")
set(CMAKE_C_FLAGS_RELEASE_INIT "${RELEASE_HARDENING_FLAGS}")
# _LIBCPP_HARDENING_MODE_FAST: low-overhead production STL bounds/precondition checks in Release.
set(CMAKE_CXX_FLAGS_RELEASE_INIT "${RELEASE_HARDENING_FLAGS} -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST")
# _LIBCPP_HARDENING_MODE_DEBUG: comprehensive STL invariant/bounds checks in Debug.
set(CMAKE_CXX_FLAGS_DEBUG_INIT "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG")
set(CMAKE_EXE_LINKER_FLAGS_INIT "${LINKER_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${LINKER_FLAGS}")
# Consume .llvm.lto bitcode from fat-LTO static libs in Release (LLD ignores it by default in ASan/TSan).
set(CMAKE_EXE_LINKER_FLAGS_RELEASE_INIT "-flto=thin -Wl,--fat-lto-objects")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE_INIT "-flto=thin -Wl,--fat-lto-objects")
