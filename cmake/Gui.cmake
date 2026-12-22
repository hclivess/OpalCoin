# Qt5 wallet GUI (opalcoin-qt).
#
# Included from the top-level CMakeLists.txt when -DWITH_QT_GUI=ON.  The GUI is a
# separate compilation of the core sources (defined with QT_GUI) plus the
# src/qt/* sources; it therefore cannot reuse the daemon's opalcoin_core object
# library (which is built without QT_GUI).

find_package(Qt5 5.9 REQUIRED COMPONENTS Core Gui Widgets Network)
find_package(Qt5 QUIET COMPONENTS DBus LinguistTools)

# bitcoin.qrc embeds compiled Qt translation catalogues (locale/*.qm), but the
# repo ships only the .ts sources.  Compile them with lrelease into the locale
# dir (next to the qrc, where AUTORCC resolves the relative paths) at configure
# time, so the .qm physically exist when AUTORCC scans the qrc resource.
if(TARGET Qt5::lrelease)
    get_target_property(LRELEASE_EXECUTABLE Qt5::lrelease IMPORTED_LOCATION)
endif()
if(NOT LRELEASE_EXECUTABLE)
    find_program(LRELEASE_EXECUTABLE NAMES lrelease lrelease-qt5
                 HINTS /usr/lib/qt5/bin /usr/lib/x86_64-linux-gnu/qt5/bin)
endif()
file(GLOB TS_FILES ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/locale/*.ts)
if(LRELEASE_EXECUTABLE AND TS_FILES)
    execute_process(COMMAND ${LRELEASE_EXECUTABLE} ${TS_FILES}
                    OUTPUT_QUIET ERROR_QUIET)
else()
    message(WARNING "lrelease not found; GUI translation .qm files cannot be "
                    "compiled and the resource step will fail. Install Qt5 "
                    "LinguistTools (qttools5-dev-tools).")
endif()

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
# NOTE: AUTOUIC is intentionally OFF. The project ships its own non-uic header
# src/ui_interface.h, whose name matches AUTOUIC's "ui_*.h" detection and makes
# it look for a bogus "interface.ui". Drive uic explicitly instead.
file(GLOB UI_FORMS CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/forms/*.ui)
qt5_wrap_ui(UI_HEADERS ${UI_FORMS})

# GUI-side .cpp: the src/qt/* widgets/models.  qrcodedialog.cpp is gated behind
# USE_QRCODE (libqrencode); the Objective-C++ mac shims (*.mm) and the Qt test
# harness (src/qt/test) are excluded on this build (the non-recursive glob below
# already skips the subdirectories and the .mm files).
file(GLOB QT_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/*.cpp)
list(REMOVE_ITEM QT_SOURCES
     # gated behind USE_QRCODE (libqrencode)
     ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/qrcodedialog.cpp
     # dead code: the legacy boost::interprocess URI relay; superseded by
     # PaymentServer (paymentserver.cpp), unreferenced, and its header was
     # dropped, so it no longer compiles.
     ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/qtipcserver.cpp)

# The GUI links the core sources directly (compiled with QT_GUI), plus init.cpp
# (AppInit2) and noui.cpp — the same extra units the daemon's opalcoin_core adds
# on top of CORE_SOURCES.  Opalcoin's GUI entry point (main) is src/qt/bitcoin.cpp.
set(GUI_SOURCES
    ${CORE_SOURCES}
    src/init.cpp
    src/noui.cpp
    ${QT_SOURCES}
    ${UI_HEADERS}
    src/qt/bitcoin.qrc)

option(USE_QRCODE "Build the GUI with QR-code support (libqrencode)" OFF)
if(USE_QRCODE)
    find_library(QRENCODE_LIBRARY NAMES qrencode REQUIRED)
    list(APPEND GUI_SOURCES src/qt/qrcodedialog.cpp)
endif()

add_executable(opalcoin-qt WIN32 ${GUI_SOURCES})
add_dependencies(opalcoin-qt leveldb_ext)

target_include_directories(opalcoin-qt PRIVATE
    ${COMMON_INCLUDE_DIRS}
    ${BDBXX_INCLUDE_DIR}
    ${CMAKE_CURRENT_SOURCE_DIR}/src/qt
    ${CMAKE_CURRENT_SOURCE_DIR}/src/qt/forms
    ${CMAKE_CURRENT_BINARY_DIR})   # generated ui_*.h from qt5_wrap_ui

target_compile_definitions(opalcoin-qt PRIVATE ${COMMON_DEFINES} QT_GUI)

target_link_libraries(opalcoin-qt PRIVATE
    leveldb
    Qt5::Core Qt5::Gui Qt5::Widgets Qt5::Network
    Boost::system Boost::filesystem Boost::program_options Boost::thread Boost::chrono
    OpenSSL::SSL OpenSSL::Crypto
    ${BDBXX_LIBRARY}
    Threads::Threads
    ${CMAKE_DL_LIBS})

if(Qt5DBus_FOUND)
    target_compile_definitions(opalcoin-qt PRIVATE USE_DBUS)
    target_link_libraries(opalcoin-qt PRIVATE Qt5::DBus)
endif()

if(ENABLE_UPNP)
    target_compile_definitions(opalcoin-qt PRIVATE USE_UPNP=1)
    target_include_directories(opalcoin-qt PRIVATE ${MINIUPNPC_INCLUDE_DIR})
    target_link_libraries(opalcoin-qt PRIVATE ${MINIUPNPC_LIBRARY})
endif()

if(USE_QRCODE)
    target_compile_definitions(opalcoin-qt PRIVATE USE_QRCODE)
    target_link_libraries(opalcoin-qt PRIVATE ${QRENCODE_LIBRARY})
endif()

install(TARGETS opalcoin-qt RUNTIME DESTINATION bin)
