# The port's native scrypt (cryptoFramework has none) as a NAPI module: libscrypt.so.
cmake_minimum_required(VERSION 3.5.0)
project(aegis_scrypt)

set(CMAKE_C_STANDARD 99)
set(CMAKE_CXX_STANDARD 17)
add_compile_options(-O3 -fvisibility=hidden)

add_library(scrypt SHARED
    napi_scrypt.cpp
    scrypt.c)

# libace_napi.z.so is the Node-API the module registers itself with.
target_link_libraries(scrypt PUBLIC libace_napi.z.so)
