include_guard(GLOBAL)

# CMake policy CMP0083 requires check_pie_supported() so CMAKE_POSITION_INDEPENDENT_CODE=ON
# actually passes -pie when linking Linux executables (full ASLR).
if (CMAKE_SYSTEM_NAME STREQUAL "Linux")
	include(CheckPIESupported)
	check_pie_supported(OUTPUT_VARIABLE _cxxinit_pie_output LANGUAGES CXX)
endif ()

# Target-scoped interface libraries (avoid global add_compile_options leaking into third-party targets):
#   project_warnings  : Strict compiler diagnostics.
#   project_hardening : Project-scoped security mitigations & strict standard conformance.
#   project_options   : Umbrella target combining both (link PRIVATE on project targets).
add_library(project_warnings INTERFACE)
add_library(project_hardening INTERFACE)
add_library(project_options INTERFACE)
target_link_libraries(project_options INTERFACE project_warnings project_hardening)

if (CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
	target_compile_options(project_warnings INTERFACE
		"-Wall"
		"-Walloca"                    # Warn on alloca() stack allocations.
		"-Wcast-align"                # Warn on pointer casts that increase alignment requirements.
		"-Wcast-qual"                 # Warn when casting away const/volatile qualifiers.
		"-Wconversion"                # Warn on implicit narrowing/value-altering conversions.
		"-Wdeprecated-copy-dtor"      # Warn on deprecated implicit copy ops when a user destructor exists.
		"-Wdouble-promotion"          # Warn on implicit float -> double promotion.
		"-Wenum-conversion"           # Warn on implicit conversions between distinct enum types.
		"-Wextra"
		"-Wextra-semi"                # Warn on redundant semicolons.
		"-Wfloat-equal"               # Warn on exact == / != comparisons of floating-point values.
		"-Wformat=2"                  # Strict printf/scanf format string security checks.
		"-Wframe-larger-than=1048576" # Flag functions with >1 MiB stack frames.
		"-Wimplicit-fallthrough"      # Require [[fallthrough]] on non-empty switch case fallthroughs.
		"-Wmismatched-tags"           # Warn on struct/class forward-declaration mismatches.
		"-Wmissing-braces"            # Warn on partially-braced aggregate initializers.
		"-Wmultichar"                 # Warn on multi-character literals like 'ABCD'.
		"-Wno-unused-parameter"       # Allow intentionally unused parameters (common in callbacks/interfaces).
		"-Wnon-virtual-dtor"          # Warn on polymorphic classes with non-virtual destructors.
		"-Wnull-dereference"          # Warn on statically detectable null pointer dereferences.
		"-Wold-style-cast"            # Disallow C-style casts in favor of C++ casts.
		"-Woverloaded-virtual"        # Warn when a derived method hides rather than overrides a base virtual.
		"-Wpedantic"                  # Enforce strict ISO C++ compliance.
		"-Wpointer-arith"             # Warn on void*/function pointer arithmetic extensions.
		"-Wrange-loop-construct"      # Warn on accidental copies in range-based for loops.
		"-Wshadow"                    # Warn when a local declaration shadows an outer variable.
		"-Wsign-conversion"           # Warn on implicit signed <-> unsigned conversions.
		"-Wundef"                     # Warn on undefined identifiers in #if expressions.
		"-Wuninitialized"             # Warn on reads of uninitialized variables.
		"-Wunused"                    # Warn on unused locals, functions, values, and labels.
		"-Wvla"                       # Disallow non-standard C99 variable-length arrays.
		"-Wwrite-strings"             # Treat string literals as const char[].
	)

	target_compile_options(project_hardening INTERFACE
		# Auto-initialize uninitialized stack variables:
		#   pattern (0xAA) in Debug/Sanitizers to expose missing initializers loudly;
		#   zero in Release to prevent uninitialized stack memory disclosure / UB.
		"$<$<CONFIG:Debug,ASan,TSan>:-ftrivial-auto-var-init=pattern>"
		"$<$<NOT:$<CONFIG:Debug,ASan,TSan>>:-ftrivial-auto-var-init=zero>"
		# Emit Intel CET endbr64 + shadow-stack instrumentation for hardware control-flow integrity.
		"-fcf-protection=full"
	)

	if (WIN32 AND NOT MINGW)
		# Enable Windows Control Flow Guard checks in Clang's GNU driver (paired with /guard:cf in lld-link).
		target_compile_options(project_hardening INTERFACE
			"-Xclang"
			"-cfguard"
		)
	elseif (MINGW)
		# Enable Windows Control Flow Guard on MinGW Clang when supported by the installed llvm-mingw.
		include(CheckCXXCompilerFlag)
		check_cxx_compiler_flag("-mguard=cf" CXXINIT_HAS_MGUARD_CF)
		if (CXXINIT_HAS_MGUARD_CF)
			target_compile_options(project_hardening INTERFACE "-mguard=cf")
			target_link_options(project_hardening INTERFACE "-Wl,--guard=cf")
		endif ()
	endif ()
elseif (CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
	target_compile_options(project_warnings INTERFACE
		"/diagnostics:caret" # Show column caret and source context in diagnostics.
		"/W4"                # Baseline high warning level.
		"/w14165"            # HRESULT compared to BOOL.
		"/w44242"            # Narrowing integer conversion (data loss).
		"/w44254"            # Bit-field narrowing conversion.
		"/w44263"            # Member function does not override any base virtual (signature mismatch).
		"/w34265"            # Class has virtual functions but non-virtual destructor.
		"/w34287"            # Unsigned/negative constant mismatch.
		"/w44296"            # Expression is always true/false (e.g. unsigned >= 0).
		"/w44365"            # Signed/unsigned mismatch in conversion.
		"/w44388"            # Signed/unsigned mismatch in comparison.
		"/w44464"            # Relative include path contains '..'.
		"/w14545"            # Expression before comma evaluates to a function missing an argument list.
		"/w14546"            # Function call before comma missing argument list.
		"/w14547"            # Operator before comma has no effect.
		"/w14549"            # Operator before comma has no effect (likely typo).
		"/w14555"            # Expression has no effect.
		"/w34619"            # #pragma warning refers to a non-existent warning number.
		"/w34640"            # Thread-unsafe local static initialization (legacy guard).
		"/w24826"            # Conversion is sign-extended (unexpected sign extension).
		"/w14905"            # Wide string literal cast to LPSTR.
		"/w14906"            # String literal cast to LPWSTR.
		"/w14928"            # Illegal copy-initialization (multiple user-defined conversions).
		"/w45038"            # Data member initialized out of declaration order.
		"/wd4324"            # Silence structure padded due to alignas() (expected for SIMD/DirectXMath/Vulkan structs).
	)

	target_compile_options(project_hardening INTERFACE
		"/sdl"                # Additional Security Development Lifecycle checks: zero-init pointers/locals & promote security warnings to errors.
		"/permissive-"        # Enforce strict standard C++ conformance (disable legacy MSVC extensions).
		"/volatile:iso"       # Standard ISO volatile semantics (do not treat volatile as atomic acquire/release).
		"/Zc:inline"          # Remove unreferenced COMDAT functions/data (standard conforming).
		"/Zc:preprocessor"    # Use the standards-conforming C99/C++20 preprocessor.
		"/Zc:enumTypes"       # Standards-conforming underlying enum types.
		"/Zc:lambda"          # Use the updated standards-conforming lambda processor.
		"/Zc:__cplusplus"     # Report the real C++ standard in __cplusplus (instead of 199711L).
		"/Zc:externConstexpr" # Enable external linkage for extern constexpr variables.
		"/Zc:throwingNew"     # Assume operator new throws std::bad_alloc (standard conforming; removes null checks).
	)
endif ()

# Link project_options into all project targets by default (suppress CMake 4.5's
# non-target-directive author diagnostic locally for this intentional global default).
cmake_diagnostic(PUSH)
cmake_diagnostic(SET CMD_NON_TARGET_DIRECTIVE IGNORE)
link_libraries(project_options)
cmake_diagnostic(POP)
