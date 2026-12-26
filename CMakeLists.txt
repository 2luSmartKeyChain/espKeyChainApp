cmake_minimum_required(VERSION 3.16)

project(espKeyChain VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Quick QuickControls2 Bluetooth Positioning Location Multimedia Concurrent)
include(FetchContent)
set(ZXING_EXAMPLES OFF CACHE BOOL "" FORCE)
set(ZXING_TESTS OFF CACHE BOOL "" FORCE)
set(ZXING_WRITERS ON CACHE BOOL "" FORCE)

FetchContent_Declare(
    ZXing
    URL https://github.com/zxing-cpp/zxing-cpp/releases/download/v3.2.2/zxing-cpp-3.2.2.tar.gz
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
)
FetchContent_MakeAvailable(ZXing)
FetchContent_GetProperties(ZXing)

qt_standard_project_setup(REQUIRES 6.10)


qt_add_executable(appespKeyChain
    main.cpp
)

set_source_files_properties(
    qml/theme/Theme.qml
    qml/theme/AppSettings.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE
)

qt_add_qml_module(appespKeyChain
    URI espKeyChain
    QML_FILES
    qml/Main.qml
        qml/theme/Theme.qml
        qml/pages/HomePage.qml
        qml/pages/StudioPage.qml
        qml/pages/FinderPage.qml
        qml/pages/SyncOtaPage.qml
        qml/theme/AppSettings.qml
    SOURCES src/connectivity/bleclient.h src/connectivity/bleclient.cpp
    src/media/qrscanner.h src/media/qrscanner.cpp
    src/media/kgifencoder.h src/media/kgifencoder.cpp
    src/storage/storagemanager.h
    src/storage/storagemanager.cpp
)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(appespKeyChain PROPERTIES
    #    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appespKeyChain
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    QT_ANDROID_MIN_SDK_VERSION 26
    QT_ANDROID_TARGET_SDK_VERSION 34
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
)

target_include_directories(appespKeyChain
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/src
        ${CMAKE_CURRENT_SOURCE_DIR}/src/connectivity
        ${CMAKE_CURRENT_SOURCE_DIR}/src/media
        ${CMAKE_CURRENT_SOURCE_DIR}/src/storage
        # ${CMAKE_BINARY_DIR}/_deps/zxing-src/core/src
)


target_link_libraries(appespKeyChain
    PRIVATE Qt6::Quick
    Qt6::QuickControls2
    Qt6::Bluetooth
    Qt6::Positioning
    Qt6::Location
    Qt6::Multimedia
    ZXing
    Qt6::Concurrent
)

if(ANDROID)
    set(OPENSSL_DIR "/home/tulu/Android/Sdk/android_openssl/ssl_3/${ANDROID_ABI}")
    set_property(TARGET appespKeyChain APPEND PROPERTY
        QT_ANDROID_EXTRA_LIBS
        "${OPENSSL_DIR}/libcrypto_3.so"
        "${OPENSSL_DIR}/libssl_3.so"
    )
endif()

install(TARGETS appespKeyChain
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
