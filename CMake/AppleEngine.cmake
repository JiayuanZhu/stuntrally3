# Targets for the relocatable SDK prefix produced by tools/apple/build-ogre.sh.
include_guard(GLOBAL)
set(SR_APPLE_ENGINE_PREFIX "" CACHE PATH "Ogre/MyGUI Apple SDK prefix")
function(sr_import_engine_archive name)
    find_library(${name}_ARCHIVE NAMES ${name} PATHS "${SR_APPLE_ENGINE_PREFIX}/lib"
        PATH_SUFFIXES Release NO_DEFAULT_PATH NO_CMAKE_FIND_ROOT_PATH REQUIRED)
    add_library(SR::${name} STATIC IMPORTED)
    set_target_properties(SR::${name} PROPERTIES IMPORTED_LOCATION "${${name}_ARCHIVE}")
endfunction()

foreach(component IN ITEMS OgreMainStatic OgreHlmsPbsStatic OgreHlmsUnlitStatic OgreOverlayStatic
        OgrePlanarReflectionsStatic OgreAtmosphereStatic RenderSystem_MetalStatic Plugin_ParticleFXStatic freetype FreeImage)
    sr_import_engine_archive(${component})
endforeach()
add_library(OGRE::OGRE INTERFACE IMPORTED)
set(ogre_headers "${SR_APPLE_ENGINE_PREFIX}/include/OGRE")
target_include_directories(OGRE::OGRE INTERFACE "${SR_APPLE_ENGINE_PREFIX}/include"
    "${ogre_headers}" "${ogre_headers}/Atmosphere" "${ogre_headers}/Hlms/Common"
    "${ogre_headers}/Hlms/Pbs" "${ogre_headers}/Hlms/Unlit" "${ogre_headers}/Overlay"
    "${ogre_headers}/PlanarReflections" "${ogre_headers}/Plugins/ParticleFX" "${ogre_headers}/RenderSystems/Metal")
target_link_libraries(OGRE::OGRE INTERFACE SR::RenderSystem_MetalStatic SR::Plugin_ParticleFXStatic
    SR::OgrePlanarReflectionsStatic SR::OgreHlmsPbsStatic SR::OgreHlmsUnlitStatic
    SR::OgreAtmosphereStatic SR::OgreOverlayStatic SR::OgreMainStatic SR::freetype SR::FreeImage z
    "-framework Metal" "-framework QuartzCore" "-framework CoreFoundation" "-framework Foundation"
    "-framework CoreGraphics")
if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
    target_link_libraries(OGRE::OGRE INTERFACE "-framework UIKit")
else()
    target_link_libraries(OGRE::OGRE INTERFACE "-framework AppKit" "-framework IOKit" "-framework CoreVideo")
endif()
