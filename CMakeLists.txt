cmake_minimum_required(VERSION 3.15)
project(gto C)

set(CMAKE_C_STANDARD 17)

# Place executables in the repository ./bin directory
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_SOURCE_DIR}/bin)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_DEBUG ${CMAKE_SOURCE_DIR}/bin)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_RELEASE ${CMAKE_SOURCE_DIR}/bin)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_RELWITHDEBINFO ${CMAKE_SOURCE_DIR}/bin)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_MINSIZEREL ${CMAKE_SOURCE_DIR}/bin)

# Add the serial subdirectory if it exists
if(EXISTS ${CMAKE_SOURCE_DIR}/serial/CMakeLists.txt)
    add_subdirectory(serial)
else()
    message(STATUS "No `serial/CMakeLists.txt` found; skipping")
endif()

if (EXISTS ${CMAKE_SOURCE_DIR}/parallel/mpi_island/CMakeLists.txt)
    add_subdirectory(parallel/mpi_island)
else()
    message(STATUS "No `parallel/mpi_island/CMakeLists.txt` found; skipping")
endif()

if (EXISTS ${CMAKE_SOURCE_DIR}/parallel/mpi_master_slave/CMakeLists.txt)
    add_subdirectory(parallel/mpi_master_slave)
else()
    message(STATUS "No `parallel/mpi_master_slave/CMakeLists.txt` found; skipping")
endif()

if (EXISTS ${CMAKE_SOURCE_DIR}/parallel/hybrid_island/CMakeLists.txt)
    add_subdirectory(parallel/hybrid_island)
else()
    message(STATUS "No `parallel/hybrid_island/CMakeLists.txt` found; skipping")
endif()

if (EXISTS ${CMAKE_SOURCE_DIR}/parallel/mpi_multi_group_competition/CMakeLists.txt)
    add_subdirectory(parallel/mpi_multi_group_competition)
else()
    message(STATUS "No `parallel/mpi_multi_group_competition/CMakeLists.txt` found; skipping")
endif()
