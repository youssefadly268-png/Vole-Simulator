cmake_minimum_required(VERSION 3.16)

project(Vole_Simulator VERSION 2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Quick QuickControls2)

qt_standard_project_setup(REQUIRES 6.10)

# Content of downloaded design from Figma to Qt or similar
if(EXISTS "${CMAKE_CURRENT_LIST_DIR}/importedcontent/CMakeLists.txt")
    add_subdirectory(${CMAKE_CURRENT_LIST_DIR}/importedcontent)
endif()

qt_add_executable(appVole_Simulator
    main.cpp
    VoleController.h
    VoleController.cpp
    library/ALU.h
    library/ALU.cpp
    library/Cell.h
    library/Cell.cpp
    library/CPU.h
    library/CPU.cpp
    library/Instructions.h
    library/Instructions.cpp
    library/Loader.h
    library/Loader.cpp
    library/Machine.h
    library/Machine.cpp
    library/Memory.h
    library/Memory.cpp
    library/Opcodes.h
    library/Register.h
    library/Register.cpp
    library/Vole_Exception.h
)

if(WIN32)
    target_sources(appVole_Simulator PRIVATE app.rc)
endif()

qt_add_resources(appVole_Simulator "app_assets"
    PREFIX "/"
    BASE "docs"
    FILES
        docs/icon.png
)

target_include_directories(appVole_Simulator
    PRIVATE
        ${CMAKE_CURRENT_LIST_DIR}
        ${CMAKE_CURRENT_LIST_DIR}/library
)

qt_add_qml_module(appVole_Simulator
    URI Vole_Simulator
    QML_FILES
        Main.qml
)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
set_target_properties(appVole_Simulator PROPERTIES
    #    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appVole_Simulator
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    QT_ANDROID_PACKAGE_NAME "org.vole.simulator"
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
    QT_ANDROID_VERSION_NAME "${PROJECT_VERSION}"
    QT_ANDROID_VERSION_CODE 1
)

if(WIN32)
    set_target_properties(appVole_Simulator PROPERTIES
        OUTPUT_NAME "Vole Simulator"
    )
endif()

target_link_libraries(appVole_Simulator
    PRIVATE
        Qt6::Quick
        Qt6::QuickControls2
)

install(TARGETS appVole_Simulator
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
