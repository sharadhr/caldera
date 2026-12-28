include_guard(GLOBAL)

string(JOIN " " CXXINIT_CLANG_ASAN_COMPILE_FLAGS
	"-O1"                         # Light optimization: keeps sanitizer speed reasonable without hiding stack frames/UB.
	"-fno-omit-frame-pointer"     # Preserve frame pointers for fast, accurate sanitizer stack unwinding.
	"-fno-optimize-sibling-calls" # Disable tail-call optimization so call stacks aren't truncated in reports.
	"-fsanitize=address,undefined" # Enable AddressSanitizer + UndefinedBehaviorSanitizer.
	"-fno-sanitize-recover=all"   # Terminate immediately with non-zero exit code on any UBSan error (never silently pass).
)
string(JOIN " " CXXINIT_CLANG_ASAN_LINK_FLAGS
	"-fsanitize=address,undefined" # Link the ASan + UBSan runtime libraries.
	"-fno-sanitize-recover=all"
)

string(JOIN " " CXXINIT_CLANG_TSAN_COMPILE_FLAGS
	"-O1"                         # Light optimization for TSan throughput with accurate call stacks.
	"-fno-omit-frame-pointer"     # Preserve frame pointers for TSan race stack traces.
	"-fno-optimize-sibling-calls" # Keep full call stacks in race reports.
	"-fsanitize=thread,undefined" # Enable ThreadSanitizer (data races) + UndefinedBehaviorSanitizer.
	"-fno-sanitize-recover=all"   # Abort on any UBSan error instead of continuing.
)
string(JOIN " " CXXINIT_CLANG_TSAN_LINK_FLAGS
	"-fsanitize=thread,undefined" # Link the TSan + UBSan runtime libraries.
	"-fno-sanitize-recover=all"
)

# Whole-program ThinLTO with fat LTO objects:
#   -flto=thin         : Fast parallel ThinLTO bitcode generation.
#   -ffat-lto-objects  : Embed BOTH LLVM bitcode (.llvm.lto) and native machine code in .obj/.o/.lib/.a files.
#                        Release links pass /fat-lto-objects or --fat-lto-objects to run whole-program ThinLTO
#                        across all static libs; ASan/TSan omit it so LLD seamlessly links the native code sections.
string(APPEND CMAKE_C_FLAGS_RELEASE_INIT " -flto=thin -ffat-lto-objects")
string(APPEND CMAKE_CXX_FLAGS_RELEASE_INIT " -flto=thin -ffat-lto-objects")

foreach (CONFIG "ASAN" "TSAN")
	set(CMAKE_C_FLAGS_${CONFIG} "${CXXINIT_CLANG_${CONFIG}_COMPILE_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_CXX_FLAGS_${CONFIG} "${CXXINIT_CLANG_${CONFIG}_COMPILE_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_EXE_LINKER_FLAGS_${CONFIG} "${CXXINIT_CLANG_${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_SHARED_LINKER_FLAGS_${CONFIG} "${CXXINIT_CLANG_${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_MODULE_LINKER_FLAGS_${CONFIG} "${CXXINIT_CLANG_${CONFIG}_LINK_FLAGS}" CACHE STRING "" FORCE)
	set(CMAKE_MAP_IMPORTED_CONFIG_${CONFIG} "Release" "RelWithDebInfo" "MinSizeRel" "")
endforeach ()
