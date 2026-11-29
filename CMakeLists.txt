cmake_minimum_required(VERSION 3.20)
project(COSMOSv5)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED YES)
set(CMAKE_CXX_EXTENSIONS OFF)
# Default to Debug only when no build type is given, so IDE kits (Qt Creator Release,
# RelWithDebInfo, ...) and -DCMAKE_BUILD_TYPE=... are respected. Multi-config
# generators (Visual Studio, Ninja Multi-Config) pick the configuration at build time.
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Debug CACHE STRING "Build type" FORCE)
endif()
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# Workspace root is COSMOS_SOURCE — all layer cmake chain files resolve siblings from here
set(COSMOS_SOURCE "${CMAKE_SOURCE_DIR}" CACHE PATH "COSMOSv5 workspace root")
set(COSMOS_LIBS pthread)

# Default install prefix follows the order set_cosmosroot() (micro-agent datalib.cpp) searches at
# runtime: $COSMOS, then $HOME/cosmos, then c:/cosmos (Windows) or /cosmos. On Windows HOME is
# often unset (e.g. Qt Creator not started from Git Bash), which used to give a bare "/cosmos".
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    if(DEFINED ENV{COSMOS} AND NOT "$ENV{COSMOS}" STREQUAL "")
        set(_cosmos_prefix "$ENV{COSMOS}")
    elseif(DEFINED ENV{HOME} AND NOT "$ENV{HOME}" STREQUAL "")
        set(_cosmos_prefix "$ENV{HOME}/cosmos")
    elseif(WIN32)
        set(_cosmos_prefix "c:/cosmos")
    else()
        set(_cosmos_prefix "/cosmos")
    endif()
    file(TO_CMAKE_PATH "${_cosmos_prefix}" _cosmos_prefix)
    set(CMAKE_INSTALL_PREFIX "${_cosmos_prefix}" CACHE PATH "Install prefix" FORCE)
endif()

# COSMOS_TOP_LAYER — highest layer to build from this workspace.
# Only the selected layer and everything below it will be compiled.
# cmake auto-initializes required submodules during configure.
# Resources are not included automatically; initialize with:
#   git -c submodule.resources.update=checkout submodule update --init resources
# (plain --init resources is skipped because .gitmodules sets update = none)
# Default "auto" picks the highest layer that is checked out (re-evaluated on every configure,
# so running setup.sh/setup.bat for a higher layer is picked up). An explicit layer that is not
# checked out yet is initialized here, like the lower layers are by the chain files.
set(COSMOS_TOP_LAYER "auto" CACHE STRING
    "Highest layer to build (auto|kernel|micro-agent|simulator|agent|modules|ground-station)")
set_property(CACHE COSMOS_TOP_LAYER PROPERTY STRINGS
    auto kernel micro-agent simulator agent modules ground-station)

set(_cosmos_layers kernel micro-agent simulator agent modules ground-station)
if(COSMOS_TOP_LAYER STREQUAL "auto")
    set(_cosmos_top "")
    foreach(_layer IN LISTS _cosmos_layers)
        if(EXISTS "${CMAKE_SOURCE_DIR}/${_layer}/cmake/use_cosmos_from_source.cmake")
            set(_cosmos_top "${_layer}")
        endif()
    endforeach()
    if(_cosmos_top STREQUAL "")
        message(FATAL_ERROR
            "cosmosv5: no layer is checked out. From the workspace root run\n"
            "  ./setup.sh agent      (Windows: setup.bat agent)\n"
            "or pass -DCOSMOS_TOP_LAYER=<layer> to initialize one during configure.")
    endif()
    message(STATUS "cosmosv5: COSMOS_TOP_LAYER=auto -> ${_cosmos_top} (highest checked-out layer)")
else()
    set(_cosmos_top "${COSMOS_TOP_LAYER}")
    if(_cosmos_top IN_LIST _cosmos_layers
            AND NOT EXISTS "${CMAKE_SOURCE_DIR}/${_cosmos_top}/cmake/use_cosmos_from_source.cmake")
        message(STATUS "cosmosv5: initializing ${_cosmos_top} submodule...")
        execute_process(
            COMMAND git submodule update --init ${_cosmos_top}
            WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
            RESULT_VARIABLE _cosmos_git_result
        )
        if(NOT _cosmos_git_result EQUAL 0)
            message(FATAL_ERROR
                "cosmosv5: ${_cosmos_top} submodule is not initialized and auto-init failed.\n"
                "Run from the cosmosv5 workspace root:\n"
                "  git submodule update --init ${_cosmos_top}")
        endif()
    endif()
endif()

# Include the cmake chain for the selected top layer.
# Each chain file automatically includes everything below it.
if(_cosmos_top STREQUAL "ground-station")
    include(ground-station/cmake/use_cosmos_from_source.cmake)
elseif(_cosmos_top STREQUAL "modules")
    include(modules/cmake/use_cosmos_from_source.cmake)
elseif(_cosmos_top STREQUAL "agent")
    include(agent/cmake/use_cosmos_from_source.cmake)
elseif(_cosmos_top STREQUAL "simulator")
    include(simulator/cmake/use_cosmos_from_source.cmake)
elseif(_cosmos_top STREQUAL "micro-agent")
    include(micro-agent/cmake/use_cosmos_from_source.cmake)
elseif(_cosmos_top STREQUAL "kernel")
    include(kernel/cmake/use_cosmos_from_source.cmake)
else()
    message(FATAL_ERROR
        "Unknown COSMOS_TOP_LAYER '${COSMOS_TOP_LAYER}'.\n"
        "Valid values: auto | kernel | micro-agent | simulator | agent | modules | ground-station")
endif()

# Add programs for each layer that was included.
# COSMOS_<LAYER>_INCLUDED is set by each chain file, so only initialized layers are built.
if(COSMOS_KERNEL_INCLUDED)
    add_subdirectory(kernel/programs          ${CMAKE_BINARY_DIR}/kernel/programs)
endif()
if(COSMOS_MICRO_AGENT_INCLUDED)
    add_subdirectory(micro-agent/programs     ${CMAKE_BINARY_DIR}/micro-agent/programs)
endif()
if(COSMOS_SIMULATOR_INCLUDED)
    add_subdirectory(simulator/programs       ${CMAKE_BINARY_DIR}/simulator/programs)
endif()
if(COSMOS_AGENT_INCLUDED)
    add_subdirectory(agent/programs           ${CMAKE_BINARY_DIR}/agent/programs)
endif()
if(COSMOS_MODULES_INCLUDED)
    add_subdirectory(modules/programs         ${CMAKE_BINARY_DIR}/modules/programs)
endif()
if(COSMOS_GROUND_STATION_INCLUDED)
    add_subdirectory(ground-station/programs  ${CMAKE_BINARY_DIR}/ground-station/programs)
endif()

# Install resource files (general/, logo/, ...) to ${CMAKE_INSTALL_PREFIX}/resources/
# if the submodule is present.
if(EXISTS "${CMAKE_SOURCE_DIR}/resources/general")
    install(DIRECTORY resources/ DESTINATION resources PATTERN ".git*" EXCLUDE)
endif()

# Install example realms (realms/<realm>/) to ${CMAKE_INSTALL_PREFIX}/realms/<realm>/ if the
# submodule is present. A realm that already exists at the destination is left untouched, so
# local edits to an installed realm are never overwritten.
if(EXISTS "${CMAKE_SOURCE_DIR}/realms")
    file(GLOB COSMOS_EXAMPLE_REALMS LIST_DIRECTORIES true RELATIVE "${CMAKE_SOURCE_DIR}/realms"
        "${CMAKE_SOURCE_DIR}/realms/*")
    foreach(realm IN LISTS COSMOS_EXAMPLE_REALMS)
        if(IS_DIRECTORY "${CMAKE_SOURCE_DIR}/realms/${realm}" AND NOT realm MATCHES "^\\.")
            install(CODE "
                set(_realmdst \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/realms\")
                if(EXISTS \"\${_realmdst}/${realm}\")
                    message(STATUS \"Kept existing realm: \${_realmdst}/${realm}\")
                else()
                    message(STATUS \"Installing realm: \${_realmdst}/${realm}\")
                    file(COPY \"${CMAKE_SOURCE_DIR}/realms/${realm}\" DESTINATION \"\${_realmdst}\")
                endif()
            ")
        endif()
    endforeach()
endif()
