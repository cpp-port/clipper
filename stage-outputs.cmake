set(headers "${SDK_DIR}/include/clipper")
if(NOT EXISTS "${headers}/clipper.hpp" OR NOT EXISTS "${IMPLIB}" OR
        NOT EXISTS "${SDK_DIR}/bin/clipper.dll")
    message(FATAL_ERROR "Incomplete Clipper SDK: ${SDK_DIR}")
endif()
file(MAKE_DIRECTORY "${STORAGE_PROFILE_DIR}/include"
    "${STORAGE_PROFILE_DIR}/binary" "${STORAGE_PROFILE_DIR}/library")
file(COPY "${headers}" DESTINATION "${STORAGE_PROFILE_DIR}/include")
file(COPY "${IMPLIB}" DESTINATION "${STORAGE_PROFILE_DIR}/library")
file(COPY "${SDK_DIR}/bin/clipper.dll" DESTINATION "${STORAGE_PROFILE_DIR}/binary")
if(MSVC AND BUILD_TYPE STREQUAL "Debug")
    file(COPY "${SDK_DIR}/bin/clipper.pdb" DESTINATION "${STORAGE_PROFILE_DIR}/binary")
endif()
