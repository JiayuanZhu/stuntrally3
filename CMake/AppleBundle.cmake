include_guard(GLOBAL)

function(sr_configure_apple_bundle target)
    set(identifier "${SR_APPLE_BUNDLE_PREFIX}.${target}")
    set_target_properties(${target} PROPERTIES
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
        MACOSX_BUNDLE TRUE
        MACOSX_BUNDLE_GUI_IDENTIFIER "${identifier}"
        XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "${identifier}")
    target_sources(${target} PRIVATE src/vdrift/paths_apple.mm)
    target_link_libraries(${target} PRIVATE "-framework Foundation" "-framework Metal")
    if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
        set(ios src/OgreCommon/System/iOS)
        set(storyboard "${ios}/Resources/Main.storyboard")
        set_source_files_properties(${storyboard} PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
        target_sources(${target} PRIVATE ${ios}/AppDelegate.mm ${ios}/GameViewController.mm
            ${ios}/iOSUtils.mm ${ios}/DrivingControls.mm ${storyboard})
        target_compile_definitions(${target} PRIVATE SDL_MAIN_HANDLED SR_IOS)
        target_compile_options(${target} PRIVATE "$<$<COMPILE_LANGUAGE:OBJCXX>:-fobjc-arc>")
        target_link_libraries(${target} PRIVATE "-framework UIKit" "-framework QuartzCore" "-framework CoreGraphics")
        set_target_properties(${target} PROPERTIES
            MACOSX_BUNDLE_INFO_PLIST "${CMAKE_SOURCE_DIR}/${ios}/Resources/Info.plist"
            XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2")
        set(resources "$<TARGET_BUNDLE_DIR:${target}>")
    else()
        target_sources(${target} PRIVATE src/OgreCommon/System/OSX/OSXUtils.mm)
        target_link_libraries(${target} PRIVATE "-framework AppKit")
        set(resources "$<TARGET_BUNDLE_CONTENT_DIR:${target}>/Resources")
    endif()

    if(SR_APPLE_CONTENT_DIR)
        if(NOT EXISTS "${SR_APPLE_CONTENT_DIR}/config/game-default.cfg" OR
           NOT IS_DIRECTORY "${SR_APPLE_CONTENT_DIR}/data/carsim")
            message(FATAL_ERROR "SR_APPLE_CONTENT_DIR must point to output from tools/apple/stage-content.py")
        endif()
        add_custom_command(TARGET ${target} POST_BUILD
            COMMAND "${CMAKE_COMMAND}" -E copy_directory "${SR_APPLE_CONTENT_DIR}" "${resources}"
            VERBATIM)
    endif()
endfunction()
