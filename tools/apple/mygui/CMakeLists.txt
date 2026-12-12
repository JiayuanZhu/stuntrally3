cmake_minimum_required(VERSION 3.20)
project(MyGUIApple LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(MYGUI_SOURCE "" CACHE PATH "Pinned mygui-next source checkout")
set(OGRE_PREFIX "" CACHE PATH "Installation from build-ogre.sh for this SDK")
set(core "${MYGUI_SOURCE}/MyGUIEngine")
set(platform "${MYGUI_SOURCE}/Platforms/Ogre2/Ogre2Platform")

# Use the game's upstream fork and its two official source lists.
include("${core}/MyGUIEngine.list")
list(TRANSFORM SOURCE_FILES PREPEND "${core}/")
list(TRANSFORM HEADER_FILES PREPEND "${core}/")
add_library(MyGUIEngine STATIC ${SOURCE_FILES})
target_include_directories(MyGUIEngine PUBLIC "${core}/include" PRIVATE "${OGRE_PREFIX}/include/freetype2")
target_compile_definitions(MyGUIEngine PUBLIC MYGUI_STATIC PRIVATE MYGUI_BUILD MYGUI_USE_FREETYPE)
target_precompile_headers(MyGUIEngine PRIVATE "${core}/include/MyGUI_Precompiled.h")
install(FILES ${HEADER_FILES} DESTINATION include/MYGUI)

include("${platform}/MyGUI.Ogre2Platform.list")
list(TRANSFORM SOURCE_FILES PREPEND "${platform}/")
list(TRANSFORM HEADER_FILES PREPEND "${platform}/")
add_library(MyGUI.Ogre2Platform STATIC ${SOURCE_FILES})
target_link_libraries(MyGUI.Ogre2Platform PRIVATE MyGUIEngine)
target_include_directories(MyGUI.Ogre2Platform PRIVATE "${platform}/include"
    "${OGRE_PREFIX}/include/OGRE" "${OGRE_PREFIX}/include/OGRE/Hlms/Unlit"
    "${OGRE_PREFIX}/include/OGRE/Hlms/Common")
install(FILES ${HEADER_FILES} DESTINATION include/MYGUI)
install(TARGETS MyGUIEngine MyGUI.Ogre2Platform ARCHIVE DESTINATION lib)
