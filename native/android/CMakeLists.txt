# Whisper speech recognition for 64-bit Android phones.
# Run through tool/build_whisper_android.ps1.
cmake_minimum_required(VERSION 3.22)
project(omnicalc_speech LANGUAGES C CXX)

# ggml picks the fastest code the phone's processor supports, so it is built
# once per processor generation.
set(BUILD_SHARED_LIBS ON CACHE BOOL "" FORCE)
set(GGML_BACKEND_DL ON CACHE BOOL "" FORCE)
set(GGML_CPU_ALL_VARIANTS ON CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_CCACHE OFF CACHE BOOL "" FORCE)
add_subdirectory("${WHISPER_SOURCE}" whisper EXCLUDE_FROM_ALL)

set(SHARED_SPEECH "${CMAKE_CURRENT_SOURCE_DIR}/../speech")
add_library(omnicalc_speech SHARED "speech_jni.cpp"
  "${SHARED_SPEECH}/whisper_api.cpp" "${SHARED_SPEECH}/speech_gate.cpp")
target_compile_features(omnicalc_speech PRIVATE cxx_std_17)
target_compile_options(omnicalc_speech PRIVATE -Wall -Wextra -fvisibility=hidden)
target_include_directories(omnicalc_speech PRIVATE "${SHARED_SPEECH}")
target_link_libraries(omnicalc_speech PRIVATE whisper ggml)
