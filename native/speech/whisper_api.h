#ifndef SPEECH_WHISPER_API_H_
#define SPEECH_WHISPER_API_H_

#ifdef _WIN32
#define OMNI_API __declspec(dllexport)
#else
#define OMNI_API
#endif

// What omnicalc_speech.dll exports. Plain C types, because the Windows app loads
// the library at run time.
extern "C" {

// Loads the model at a UTF-8 path. Null on failure.
OMNI_API void* OmniSpeechOpen(const char* model_path);

// Turns 16 kHz mono samples into UTF-8 text in |out|: the best guess, then a
// second guess on its own line if there is one. Returns the text length, 0 when
// nobody seems to have spoken, or -1 on failure or when |abort| asks.
OMNI_API int OmniSpeechRead(void* model, const float* samples, int count,
                            const char* hint, bool (*abort)(void*),
                            void* abort_data, char* out, int capacity);

OMNI_API void OmniSpeechClose(void* model);
}

#endif  // SPEECH_WHISPER_API_H_
