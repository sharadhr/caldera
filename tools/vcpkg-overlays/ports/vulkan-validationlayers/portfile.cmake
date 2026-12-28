set(VCPKG_LIBRARY_LINKAGE dynamic)
set(VCPKG_BUILD_TYPE release)

set(extracted_dir "${CURRENT_BUILDTREES_DIR}/extracted-${TARGET_TRIPLET}")
file(REMOVE_RECURSE "${extracted_dir}")

if (VCPKG_TARGET_IS_WINDOWS AND VCPKG_TARGET_ARCHITECTURE STREQUAL "x64")
	vcpkg_download_distfile(archive
		URLS "https://sdk.lunarg.com/sdk/download/${VERSION}/windows/vulkansdk-windows-X64-${VERSION}.exe"
		FILENAME "vulkansdk-windows-X64-${VERSION}.exe"
		SHA512 b0d7e91a1e9ca307c6848d0f3ff93ad3e012f4eef09bc9d0fb30fc276b31adb36a13c567c80de69ce29044d9e6466adad16724bd54d280ec6704e45df7d2a5fc
	)

	vcpkg_extract_archive(
		ARCHIVE "${archive}"
		DESTINATION "${extracted_dir}"
	)

	file(INSTALL
		"${extracted_dir}/Bin/VkLayer_khronos_validation.dll"
		"${extracted_dir}/Bin/VkLayer_khronos_validation.json"
		"${extracted_dir}/Bin/VkLayer_khronos_validation.pdb"
		DESTINATION "${CURRENT_PACKAGES_DIR}/bin"
	)

	vcpkg_install_copyright(FILE_LIST "${CMAKE_CURRENT_LIST_DIR}/copyright")
	set(layer_path "bin")
elseif (VCPKG_TARGET_IS_LINUX AND VCPKG_TARGET_ARCHITECTURE STREQUAL "x64")
	vcpkg_download_distfile(archive
		URLS "https://sdk.lunarg.com/sdk/download/${VERSION}/linux/vulkansdk-linux-x86_64-${VERSION}.tar.xz"
		FILENAME "vulkansdk-linux-x86_64-${VERSION}.tar.xz"
		SHA512 fdb6b0e490581f897e59bd90d5807cedaa3faa3522046861c63ef41d245ceeab282a50d489a4c8372d4d317bb497b32632afc1177345863ac44d34d79fdb81ad
	)

	vcpkg_extract_archive(
		ARCHIVE "${archive}"
		DESTINATION "${extracted_dir}"
	)

	file(INSTALL
		"${extracted_dir}/${VERSION}/x86_64/lib/libVkLayer_khronos_validation.so"
		DESTINATION "${CURRENT_PACKAGES_DIR}/lib"
	)
	file(INSTALL
		"${extracted_dir}/${VERSION}/x86_64/share/vulkan/explicit_layer.d/VkLayer_khronos_validation.json"
		DESTINATION "${CURRENT_PACKAGES_DIR}/share/vulkan/explicit_layer.d"
	)

	vcpkg_install_copyright(FILE_LIST "${extracted_dir}/${VERSION}/LICENSE.txt")
	set(layer_path "share/vulkan/explicit_layer.d")
else ()
	message(FATAL_ERROR "Prebuilt vulkan-validationlayers overlay only supports Windows x64 and Linux x64.")
endif ()

set(VCPKG_POLICY_DLLS_WITHOUT_LIBS enabled)
set(VCPKG_POLICY_EMPTY_INCLUDE_FOLDER enabled)
set(VCPKG_POLICY_SKIP_DUMPBIN_CHECKS enabled)

configure_file("${CMAKE_CURRENT_LIST_DIR}/usage" "${CURRENT_PACKAGES_DIR}/share/${PORT}/usage" @ONLY)
