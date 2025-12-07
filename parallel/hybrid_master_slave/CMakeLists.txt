cmake_minimum_required(VERSION 3.15)
project(gto_hybrid_master_slave C)
set(CMAKE_C_STANDARD 17)

find_package(MPI REQUIRED)
find_package(OpenMP REQUIRED)

include_directories(${CMAKE_CURRENT_SOURCE_DIR}/include)

file(GLOB_RECURSE SRCS CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/src/*.c")

add_executable(gto_hybrid_master_slave ${SRCS})

target_include_directories(gto_hybrid_master_slave PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/include)

# Link math and MPI libraries and OpenMP
target_link_libraries(gto_hybrid_master_slave PRIVATE MPI::MPI_C m OpenMP::OpenMP_C)

file(MAKE_DIRECTORY "${CMAKE_SOURCE_DIR}/bin")
set_target_properties(gto_hybrid_master_slave PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/bin")