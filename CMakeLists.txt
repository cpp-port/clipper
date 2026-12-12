cmake_minimum_required(VERSION 3.24)
project(clipper_external LANGUAGES C CXX)
include(ExternalProject)
include(ProcessorCount)

if(NOT WIN32 OR CMAKE_CONFIGURATION_TYPES)
    message(FATAL_ERROR "Use Windows with a single-configuration generator (Ninja) and separate Debug/Release directories")
endif()
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "clipper configuration" FORCE)
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Debug|Release|RelWithDebInfo|MinSizeRel)$")
    message(FATAL_ERROR "Unsupported CMAKE_BUILD_TYPE: ${CMAKE_BUILD_TYPE}")
endif()

option(__REACTOS__ "Target Windows XP/ReactOS" OFF)
if(__REACTOS__)
    if(NOT MINGW OR NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
        message(FATAL_ERROR "XP requires 32-bit MinGW targeting MSVCRT, without UCRT")
    endif()
    include(CheckCSourceCompiles)
    check_c_source_compiles("#include <_mingw.h>\n#ifdef _UCRT\n#error UCRT is unavailable on XP\n#endif\nint main(void) { return 0; }" CLIPPER_XP_MSVCRT_TOOLCHAIN)
    if(NOT CLIPPER_XP_MSVCRT_TOOLCHAIN)
        message(FATAL_ERROR "The XP toolchain must use MSVCRT, not UCRT")
    endif()
    set(profile xp)
else()
    if(NOT MSVC AND NOT MINGW)
        message(FATAL_ERROR "Supported Windows compilers: MSVC and MinGW")
    endif()
    set(profile windows)
endif()

set(CLIPPER_VERSION "6.4.2" CACHE STRING "Pinned clipper release")
set(CLIPPER_SHA256 "" CACHE STRING "SHA256 for a custom release")
set(CLIPPER_URL "" CACHE STRING "Optional archive URL or local file")
set(CLIPPER_SOURCE_DIR "" CACHE PATH "Optional existing unmodified sources")
set(CLIPPER_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/install" CACHE PATH "Installed clipper SDK")

ProcessorCount(default_jobs)
if(NOT default_jobs)
    set(default_jobs 4)
endif()
set(CLIPPER_JOBS "${default_jobs}" CACHE STRING "Parallel build jobs")
if(NOT CLIPPER_JOBS MATCHES "^[1-9][0-9]*$")
    message(FATAL_ERROR "CLIPPER_JOBS must be positive")
endif()

get_filename_component(CLIPPER_INSTALL_DIR "${CLIPPER_INSTALL_DIR}" ABSOLUTE)

set(hash_6.4.2 a14320d82194807c4480ce59c98aa71cd4175a5156645c4e2b3edd330b930627)
if(CLIPPER_SHA256)
    set(archive_hash "${CLIPPER_SHA256}")
else()
    set(archive_hash "${hash_${CLIPPER_VERSION}}")
endif()
if(NOT archive_hash AND NOT CLIPPER_SOURCE_DIR)
    message(FATAL_ERROR "Supply CLIPPER_SHA256 for unlisted releases")
endif()

if(CMAKE_CXX_COMPILER_ARCHITECTURE_ID STREQUAL "ARM64")
    set(target_arch arm64)
elseif(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(target_arch x64)
else()
    set(target_arch Win32)
endif()

if(MSVC)
    set(toolchain_name msvc)
else()
    set(toolchain_name mingw)
endif()

get_filename_component(default_external_root
    "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/external_build" ABSOLUTE)
set(EXTERNAL_BUILD_ROOT "${default_external_root}" CACHE PATH "Shared external_build root")
get_filename_component(EXTERNAL_BUILD_ROOT "${EXTERNAL_BUILD_ROOT}" ABSOLUTE)

set(build_root "${EXTERNAL_BUILD_ROOT}/.build/clipper/${toolchain_name}/${target_arch}/${CMAKE_BUILD_TYPE}")
set(settings "${CMAKE_CURRENT_BINARY_DIR}/clipper-settings.cmake")
set(settings_content "# Generated clipper settings\n")
foreach(name IN ITEMS CMAKE_C_COMPILER CMAKE_CXX_COMPILER CMAKE_RC_COMPILER CMAKE_MAKE_PROGRAM
        CMAKE_SIZEOF_VOID_P CMAKE_CXX_COMPILER_ARCHITECTURE_ID CMAKE_BUILD_TYPE
        MSVC MINGW __REACTOS__ CLIPPER_VERSION CLIPPER_INSTALL_DIR CLIPPER_JOBS)
    string(APPEND settings_content "set(${name} [==[${${name}}]==])\n")
endforeach()
file(CONFIGURE OUTPUT "${settings}" CONTENT "${settings_content}" @ONLY)

if(CLIPPER_SOURCE_DIR)
    if(NOT EXISTS "${CLIPPER_SOURCE_DIR}/cpp/clipper.cpp" OR NOT EXISTS "${CLIPPER_SOURCE_DIR}/cpp/clipper.hpp")
        message(FATAL_ERROR "CLIPPER_SOURCE_DIR must contain clipper sources")
    endif()
    set(source_arguments SOURCE_DIR "${CLIPPER_SOURCE_DIR}" DOWNLOAD_COMMAND "")
else()
    if(CLIPPER_URL)
        set(download_url "${CLIPPER_URL}")
    else()
        set(download_url "https://downloads.sourceforge.net/project/polyclipping/clipper_ver${CLIPPER_VERSION}.zip")
    endif()
    set(source_arguments
        SOURCE_DIR "${EXTERNAL_BUILD_ROOT}/clipper/${CLIPPER_VERSION}"
        DOWNLOAD_DIR "${EXTERNAL_BUILD_ROOT}/.downloads/clipper"
        DOWNLOAD_NAME "clipper-${CLIPPER_VERSION}.zip"
        URL "${download_url}"
        URL_HASH "SHA256=${archive_hash}"
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
endif()

file(MAKE_DIRECTORY "${CLIPPER_INSTALL_DIR}/include")
if(MSVC)
    set(implib "${CLIPPER_INSTALL_DIR}/lib/clipper.lib")
else()
    set(implib "${CLIPPER_INSTALL_DIR}/lib/libclipper.dll.a")
endif()
set(dll "${CLIPPER_INSTALL_DIR}/bin/clipper.dll")

add_library(clipper SHARED IMPORTED GLOBAL)
set_target_properties(clipper PROPERTIES
    IMPORTED_IMPLIB "${implib}"
    IMPORTED_LOCATION "${dll}"
    INTERFACE_INCLUDE_DIRECTORIES "${CLIPPER_INSTALL_DIR}/include"
    IMPORTED_NO_SYSTEM TRUE)
add_library(clipper::clipper ALIAS clipper)

ExternalProject_Add(clipper_build ${source_arguments}
    PREFIX "${build_root}"
    BINARY_DIR "${build_root}/build"
    CONFIGURE_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DSOURCE_DIR=<SOURCE_DIR>" "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=configure
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=build
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    INSTALL_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=install
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_BYPRODUCTS "${implib}" "${dll}"
    LOG_DOWNLOAD ON LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)

ExternalProject_Add_StepDependencies(clipper_build configure "${settings}"
    "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake")

if(DEFINED EXTERNAL_BUILD_HEADER_STORAGE_ROOT)
    set(storage_root "${EXTERNAL_BUILD_HEADER_STORAGE_ROOT}")
else()
    get_filename_component(storage_root
        "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/storage-windows" ABSOLUTE)
endif()

ExternalProject_Add_Step(clipper_build stage_outputs
    COMMAND "${CMAKE_COMMAND}"
        "-DSDK_DIR=${CLIPPER_INSTALL_DIR}"
        "-DSTORAGE_PROFILE_DIR=${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}"
        "-DMSVC=${MSVC}" "-DBUILD_TYPE=${CMAKE_BUILD_TYPE}" "-DIMPLIB=${implib}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/stage-outputs.cmake"
    DEPENDEES install
    ALWAYS TRUE
    COMMENT "Staging clipper outputs into ${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}")

add_dependencies(clipper clipper_build)
message(STATUS "clipper ${CLIPPER_VERSION}: ${profile}, ${target_arch}, ${CMAKE_BUILD_TYPE}, install=${CLIPPER_INSTALL_DIR}")
