include("${SETTINGS_FILE}")

if(PHASE STREQUAL "configure")
    set(driver "${BINARY_DIR}/driver")
    file(MAKE_DIRECTORY "${driver}")
    file(CONFIGURE OUTPUT "${driver}/CMakeLists.txt" CONTENT [=[
cmake_minimum_required(VERSION 3.24)
project(clipper LANGUAGES CXX)

add_library(clipper SHARED "${UPSTREAM_DIR}/cpp/clipper.cpp")
set_target_properties(clipper PROPERTIES PREFIX "" PDB_NAME "clipper"
    WINDOWS_EXPORT_ALL_SYMBOLS ON)
if(MINGW)
    set_target_properties(clipper PROPERTIES IMPORT_PREFIX "lib")
    target_link_options(clipper PRIVATE -static "LINKER:--exclude-libs,ALL")
endif()
install(TARGETS clipper RUNTIME DESTINATION bin ARCHIVE DESTINATION lib)
install(FILES "${UPSTREAM_DIR}/cpp/clipper.hpp" DESTINATION include/clipper)
if(MSVC AND CMAKE_BUILD_TYPE STREQUAL "Debug")
    install(FILES "$<TARGET_PDB_FILE:clipper>" DESTINATION bin)
endif()
]=] @ONLY)
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${driver}" -B "${BINARY_DIR}" -G Ninja
        "-DUPSTREAM_DIR=${SOURCE_DIR}"
        "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}"
        "-DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}"
        "-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}"
        "-DCMAKE_INSTALL_PREFIX=${CLIPPER_INSTALL_DIR}"
        COMMAND_ERROR_IS_FATAL ANY)
elseif(PHASE STREQUAL "build")
    execute_process(COMMAND "${CMAKE_COMMAND}" --build "${BINARY_DIR}"
        --parallel "${CLIPPER_JOBS}" COMMAND_ERROR_IS_FATAL ANY)
elseif(PHASE STREQUAL "install")
    execute_process(COMMAND "${CMAKE_COMMAND}" --install "${BINARY_DIR}"
        COMMAND_ERROR_IS_FATAL ANY)
else()
    message(FATAL_ERROR "Unknown PHASE: ${PHASE}")
endif()
