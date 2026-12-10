cmake_minimum_required(VERSION 3.16)
project(othello_engine LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(othello_engine SHARED
  src/othello_engine.cpp
)

target_include_directories(othello_engine PUBLIC
  ${CMAKE_CURRENT_SOURCE_DIR}/include
)

target_compile_options(othello_engine PRIVATE -O3 -Wall -Wextra)

enable_testing()
add_executable(engine_test tests/engine_test.cpp)
target_link_libraries(engine_test PRIVATE othello_engine)
add_test(NAME engine_test COMMAND engine_test)
