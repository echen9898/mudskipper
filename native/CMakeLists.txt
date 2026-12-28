cmake_minimum_required(VERSION 3.17)
project(yacht_native LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# release bindings for every build: the solver needs speed, not Godot's
# debug checks
set(GODOTCPP_TARGET template_release CACHE STRING "" FORCE)
add_subdirectory(godot-cpp)

add_library(yacht_native SHARED src/solver_core.cpp src/night_core.cpp src/register_types.cpp)
target_link_libraries(yacht_native PRIVATE godot::cpp)
# no fused multiply-add: round as GDScript does, so values match it exactly
target_compile_options(yacht_native PRIVATE -ffp-contract=off)
set_target_properties(yacht_native PROPERTIES
	PREFIX "lib"
	SUFFIX ".dylib"
	LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/bin"
)
