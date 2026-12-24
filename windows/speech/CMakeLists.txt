# Whisper speech recognition, built as omnicalc_speech.dll.
#
# The source and model are too large for this repository. tool/get_whisper.ps1
# downloads and verifies them. Without them the app still builds and uses the
# recogniser that comes with Windows.
set(WHISPER_VERSION "1.9.6")
set(WHISPER_MODEL "ggml-small.en-q5_1.bin")
if(DEFINED ENV{OMNICALC_WHISPER_DIR})
  file(TO_CMAKE_PATH "$ENV{OMNICALC_WHISPER_DIR}" WHISPER_ROOT)
else()
  set(WHISPER_ROOT "C:/dev/whisper")
endif()
set(WHISPER_SOURCE "${WHISPER_ROOT}/whisper.cpp-${WHISPER_VERSION}")

if(NOT EXISTS "${WHISPER_SOURCE}/CMakeLists.txt" OR
   NOT EXISTS "${WHISPER_ROOT}/${WHISPER_MODEL}")
  message(WARNING "Whisper not found in ${WHISPER_ROOT}, so speech will use "
    "the Windows recogniser. Run tool/get_whisper.ps1 to add it.")
  return()
endif()

# One portable build for any PC with AVX2 (2013 onwards). The app checks the
# processor before loading the library.
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_CCACHE OFF CACHE BOOL "" FORCE)
foreach(feature AVX AVX2 BMI2 FMA F16C)
  set(GGML_${feature} ON CACHE BOOL "" FORCE)
endforeach()
add_subdirectory("${WHISPER_SOURCE}" "${CMAKE_BINARY_DIR}/whisper" EXCLUDE_FROM_ALL)

set(SHARED_SPEECH "${CMAKE_CURRENT_SOURCE_DIR}/../../native/speech")
add_library(omnicalc_speech SHARED "${SHARED_SPEECH}/whisper_api.cpp")
target_compile_features(omnicalc_speech PRIVATE cxx_std_17)
target_compile_options(omnicalc_speech PRIVATE /W4 /EHsc /utf-8)
target_link_libraries(omnicalc_speech PRIVATE whisper)

install(TARGETS omnicalc_speech RUNTIME DESTINATION "${SPEECH_LIB_DIR}"
  COMPONENT Runtime)
install(FILES "${WHISPER_ROOT}/${WHISPER_MODEL}"
  DESTINATION "${SPEECH_DATA_DIR}" COMPONENT Runtime)
install(FILES "${WHISPER_SOURCE}/LICENSE" DESTINATION "${SPEECH_DATA_DIR}"
  RENAME "LICENSE-whisper.txt" COMPONENT Runtime)

# Measures accuracy on .wav files: speech_check <model> <hint> <files...>
option(OMNICALC_SPEECH_CHECK "Build the speech accuracy checker" OFF)
if(OMNICALC_SPEECH_CHECK)
  add_executable(speech_check "${SHARED_SPEECH}/speech_check.cpp"
    "${SHARED_SPEECH}/speech_gate.cpp")
  target_compile_features(speech_check PRIVATE cxx_std_17)
  target_compile_options(speech_check PRIVATE /W4 /EHsc /utf-8)
  target_link_libraries(speech_check PRIVATE omnicalc_speech)
endif()
