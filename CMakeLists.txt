# Opalcoin — modern CMake build
#
# Replaces the legacy macOS-hardcoded opalcoin-qt.pro / makefile.* build.
# Targets: the headless daemon (opalcoind) and, with -DWITH_QT_GUI=ON, the
# Qt5 wallet GUI (opalcoin-qt).
#
# The chain's consensus rules — X13 (Hash9) proof-of-work, the proof-of-stake
# kernel, signatures, addresses — are byte-for-byte unchanged and remain network
# compatible; only the build system and the host-toolchain glue were modernized
# (OpenSSL 3, Boost 1.83, Berkeley DB 5.x, GCC 13, C++17).

cmake_minimum_required(VERSION 3.16)

project(Opalcoin
    VERSION 1.3.2
    DESCRIPTION "Opalcoin (OPAL) X13 proof-of-work / proof-of-stake cryptocurrency"
    LANGUAGES C CXX)

# ---------------------------------------------------------------------------
# Options
# ---------------------------------------------------------------------------
option(ENABLE_UPNP "Build with UPnP support (libminiupnpc)"        OFF)
option(WITH_QT_GUI "Build the Qt5 wallet GUI (opalcoin-qt)"        OFF)
option(WITH_WALLET "Build with wallet support (Berkeley DB)"       ON)

# ---------------------------------------------------------------------------
# Language / global flags
# ---------------------------------------------------------------------------
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_C_STANDARD 11)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE RelWithDebInfo CACHE STRING "Build type" FORCE)
endif()

set(THREADS_PREFER_PTHREAD_FLAG ON)
find_package(Threads REQUIRED)

# This code keeps OpenSSL's low-level EC_KEY / ECDSA API: it produces
# byte-identical signatures and addresses, which is consensus-critical.  Those
# symbols are merely *deprecated* (not removed) in OpenSSL 3, so silence the
# deprecation noise rather than rewrite consensus code against EVP/secp256k1.
add_compile_options(-Wno-deprecated-declarations)

# Quiet warnings pervasive in this 2014-era code that are not worth the
# churn/risk in consensus paths; real cleanup happens incrementally.
add_compile_options(-Wno-unused-parameter -Wno-unused-variable -Wno-sign-compare
                    -Wno-unused-but-set-variable -Wno-class-memaccess
                    -Wno-deprecated-copy -Wno-format-truncation)
# 2014-era code freely narrows/relies on a few lax conversions; -fpermissive on
# the C++ side keeps those as warnings (matches the original .pro intent).
add_compile_options($<$<COMPILE_LANGUAGE:CXX>:-fpermissive>)

# ---------------------------------------------------------------------------
# Dependencies
# ---------------------------------------------------------------------------
find_package(OpenSSL REQUIRED)

set(Boost_USE_MULTITHREADED ON)
find_package(Boost 1.71 REQUIRED
    COMPONENTS system filesystem program_options thread chrono)

# Berkeley DB C++ binding (libdb_cxx). No standard CMake find module exists.
if(WITH_WALLET)
    find_path(BDBXX_INCLUDE_DIR db_cxx.h
        PATHS /usr/include /usr/local/include
        PATH_SUFFIXES db5.3 db5 db4.8 db)
    find_library(BDBXX_LIBRARY NAMES db_cxx db_cxx-5.3 db_cxx-5
        PATHS /usr/lib /usr/local/lib /usr/lib/x86_64-linux-gnu)
    if(NOT BDBXX_INCLUDE_DIR OR NOT BDBXX_LIBRARY)
        message(FATAL_ERROR "Berkeley DB C++ (libdb++-dev) not found; "
                            "install it or configure with -DWITH_WALLET=OFF")
    endif()
    message(STATUS "Berkeley DB: ${BDBXX_LIBRARY} (include: ${BDBXX_INCLUDE_DIR})")
endif()

if(ENABLE_UPNP)
    find_path(MINIUPNPC_INCLUDE_DIR miniupnpc/miniupnpc.h)
    find_library(MINIUPNPC_LIBRARY NAMES miniupnpc)
    if(NOT MINIUPNPC_INCLUDE_DIR OR NOT MINIUPNPC_LIBRARY)
        message(FATAL_ERROR "ENABLE_UPNP set but libminiupnpc-dev not found")
    endif()
endif()

# ---------------------------------------------------------------------------
# Bundled LevelDB (built via its own Makefile through ExternalProject)
# ---------------------------------------------------------------------------
include(ExternalProject)
set(LEVELDB_SRC    ${CMAKE_CURRENT_SOURCE_DIR}/src/leveldb)
set(LEVELDB_LIB    ${LEVELDB_SRC}/libleveldb.a)
set(LEVELDB_MEMENV ${LEVELDB_SRC}/libmemenv.a)

ExternalProject_Add(leveldb_ext
    SOURCE_DIR        ${LEVELDB_SRC}
    BUILD_IN_SOURCE   1
    CONFIGURE_COMMAND ""
    BUILD_COMMAND     $(MAKE) libleveldb.a libmemenv.a
    INSTALL_COMMAND   ""
    BUILD_BYPRODUCTS  ${LEVELDB_LIB} ${LEVELDB_MEMENV}
    LOG_BUILD         1)

add_library(leveldb STATIC IMPORTED GLOBAL)
set_target_properties(leveldb PROPERTIES IMPORTED_LOCATION ${LEVELDB_LIB})
add_dependencies(leveldb leveldb_ext)
set(LEVELDB_INCLUDE_DIRS ${LEVELDB_SRC}/include ${LEVELDB_SRC}/helpers)

# ---------------------------------------------------------------------------
# X13 hashing (Hash9): the sphlib algorithm cores, plus the AES helper.
# hamsi_helper.c / md_helper.c are #included by their consumers, not compiled.
# ---------------------------------------------------------------------------
set(X13_SOURCES
    src/aes_helper.c
    src/blake.c src/bmw.c src/groestl.c src/jh.c src/keccak.c src/skein.c
    src/luffa.c src/cubehash.c src/shavite.c src/simd.c src/echo.c
    src/hamsi.c src/fugue.c)

# ---------------------------------------------------------------------------
# Core / daemon sources.  The scrypt ASM (.S) is dropped: it is only selected
# under -DOPTIMIZED_SALSA, and the portable C scrypt_core in scrypt.cpp is
# byte-identical.  Secure messaging (smessage/rpcsmessage) has been removed.
# ---------------------------------------------------------------------------
set(CORE_SOURCES
    src/alert.cpp
    src/version.cpp
    src/sync.cpp
    src/util.cpp
    src/netbase.cpp
    src/key.cpp
    src/script.cpp
    src/main.cpp
    src/miner.cpp
    src/net.cpp
    src/checkpoints.cpp
    src/addrman.cpp
    src/db.cpp
    src/walletdb.cpp
    src/wallet.cpp
    src/keystore.cpp
    src/crypter.cpp
    src/secmsgcrypter.cpp
    src/protocol.cpp
    src/kernel.cpp
    src/scrypt.cpp
    src/pbkdf2.cpp
    src/stealth.cpp
    src/bloom.cpp
    src/hash.cpp
    src/txdb-leveldb.cpp
    src/bitcoinrpc.cpp
    src/rpcdump.cpp
    src/rpcnet.cpp
    src/rpcmining.cpp
    src/rpcwallet.cpp
    src/rpcblockchain.cpp
    src/rpcrawtransaction.cpp
    # bundled json_spirit
    src/json/json_spirit_reader.cpp
    src/json/json_spirit_value.cpp
    src/json/json_spirit_writer.cpp
    ${X13_SOURCES})

# scrypt is integer-only (no FP -> no determinism risk); -O3 keeps it fast and
# the output byte-identical.
set_source_files_properties(src/scrypt.cpp PROPERTIES COMPILE_OPTIONS "-O3")

set(COMMON_INCLUDE_DIRS
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${CMAKE_CURRENT_SOURCE_DIR}/src/json
    ${LEVELDB_INCLUDE_DIRS})

# BOOST_BIND_GLOBAL_PLACEHOLDERS keeps the bare _1/_2 boost::bind placeholders
# (used by boost::signals2 connections) in the global namespace; Boost 1.76+
# removed them from there by default.
set(COMMON_DEFINES USE_LEVELDB BOOST_SPIRIT_THREADSAFE __STDC_FORMAT_MACROS
    BOOST_BIND_GLOBAL_PLACEHOLDERS USE_IPV6=1)

# Shared core compiled once, reused by the daemon (and later the GUI).  init.cpp
# (AppInit2) and noui.cpp (no-UI signal stubs) live here; the daemon's main()
# is in bitcoind.cpp.
add_library(opalcoin_core OBJECT ${CORE_SOURCES} src/init.cpp src/noui.cpp)
add_dependencies(opalcoin_core leveldb_ext)
target_include_directories(opalcoin_core PUBLIC
    ${COMMON_INCLUDE_DIRS} ${BDBXX_INCLUDE_DIR})
target_compile_definitions(opalcoin_core PUBLIC ${COMMON_DEFINES})
target_link_libraries(opalcoin_core PUBLIC
    leveldb
    Boost::system Boost::filesystem Boost::program_options Boost::thread Boost::chrono
    OpenSSL::SSL OpenSSL::Crypto
    ${BDBXX_LIBRARY}
    Threads::Threads
    ${CMAKE_DL_LIBS})

if(ENABLE_UPNP)
    target_compile_definitions(opalcoin_core PUBLIC USE_UPNP=1)
    target_include_directories(opalcoin_core PUBLIC ${MINIUPNPC_INCLUDE_DIR})
    target_link_libraries(opalcoin_core PUBLIC ${MINIUPNPC_LIBRARY})
endif()

# ---------------------------------------------------------------------------
# Daemon: opalcoind
# ---------------------------------------------------------------------------
add_executable(opalcoind src/bitcoind.cpp)
target_link_libraries(opalcoind PRIVATE opalcoin_core)
install(TARGETS opalcoind RUNTIME DESTINATION bin)

# ---------------------------------------------------------------------------
# Qt5 GUI (opalcoin-qt) — included on demand.
# ---------------------------------------------------------------------------
if(WITH_QT_GUI)
    if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/cmake/Gui.cmake)
        include(${CMAKE_CURRENT_SOURCE_DIR}/cmake/Gui.cmake)
    else()
        message(WARNING "WITH_QT_GUI=ON but cmake/Gui.cmake is not present yet; "
                        "building the daemon only.")
    endif()
endif()

message(STATUS "")
message(STATUS "Opalcoin ${PROJECT_VERSION} configured:")
message(STATUS "  Build type   : ${CMAKE_BUILD_TYPE}")
message(STATUS "  Wallet (BDB) : ${WITH_WALLET}")
message(STATUS "  UPnP         : ${ENABLE_UPNP}")
message(STATUS "  Qt5 GUI      : ${WITH_QT_GUI}")
message(STATUS "")
