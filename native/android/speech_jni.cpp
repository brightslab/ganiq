// Connects WhisperListener.kt to the shared speech code.
#include <dlfcn.h>
#include <ggml-backend.h>
#include <jni.h>
#include <unistd.h>
#include <whisper.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <memory>
#include <string>
#include <vector>

#include "speech_gate.h"
#include "whisper_api.h"

namespace {
std::atomic<bool> g_cancelled{false};

// Newer kinds exist, but these cover every phone and are the best tested.
constexpr const char* kProcessorLibraries[] = {
    "libggml-cpu-android_armv8.0_1.so", "libggml-cpu-android_armv8.2_1.so",
    "libggml-cpu-android_armv8.2_2.so", "libggml-cpu-android_armv8.6_1.so"};

// Loads the fastest code this phone can run. Each library scores itself: 0 when
// the processor lacks something it needs.
bool LoadProcessorCode() {
  static const bool loaded = [] {
    const char* best = nullptr;
    int best_score = 0;
    for (const char* name : kProcessorLibraries) {
      void* library = dlopen(name, RTLD_NOW | RTLD_LOCAL);
      if (!library) continue;
      auto score =
          reinterpret_cast<int (*)()>(dlsym(library, "ggml_backend_score"));
      const int s = score ? score() : 0;
      if (s > best_score) {
        best_score = s;
        best = name;
      }
      dlclose(library);
    }
    return best && ggml_backend_load(best) != nullptr;
  }();
  return loaded;
}

// The model sits uncompressed inside the APK, so it is read from there.
struct ModelFile {
  std::FILE* file;
  std::int64_t left;
  bool ended;
};

std::size_t ReadModel(void* context, void* out, std::size_t size) {
  auto* m = static_cast<ModelFile*>(context);
  const auto ask = static_cast<std::size_t>(
      std::min<std::int64_t>(static_cast<std::int64_t>(size), m->left));
  const std::size_t got = std::fread(out, 1, ask, m->file);
  m->left -= static_cast<std::int64_t>(got);
  if (got < size) m->ended = true;
  return got;
}

void* OpenModel(int fd, std::int64_t offset, std::int64_t length) {
  if (!LoadProcessorCode()) return nullptr;
  const int own = dup(fd);
  if (own < 0) return nullptr;
  std::unique_ptr<std::FILE, int (*)(std::FILE*)> file(fdopen(own, "rb"),
                                                      std::fclose);
  if (!file) {
    close(own);
    return nullptr;
  }
  if (fseeko(file.get(), offset, SEEK_SET) != 0) return nullptr;
  ModelFile model{file.get(), length, false};
  whisper_model_loader loader{};
  loader.context = &model;
  loader.read = ReadModel;
  loader.eof = [](void* c) { return static_cast<ModelFile*>(c)->ended; };
  loader.close = [](void*) {};
  whisper_log_set([](ggml_log_level, const char*, void*) {}, nullptr);
  auto params = whisper_context_default_params();
  params.use_gpu = false;
  return whisper_init_with_params(&loader, params);
}

SpeechGate* Gate(jlong p) { return reinterpret_cast<SpeechGate*>(p); }
}  // namespace

#define JNI(type, name) \
  extern "C" JNIEXPORT type JNICALL Java_com_omnicalc_omnicalc_Whisper_##name

JNI(jlong, open)
(JNIEnv*, jobject, jint fd, jlong offset, jlong length) {
  return reinterpret_cast<jlong>(OpenModel(fd, offset, length));
}

JNI(void, close)(JNIEnv*, jobject, jlong model) {
  OmniSpeechClose(reinterpret_cast<void*>(model));
}

JNI(void, setCancelled)(JNIEnv*, jobject, jboolean cancelled) {
  g_cancelled = cancelled == JNI_TRUE;
}

// UTF-8 text; empty when nobody spoke, null on failure or when cancelled.
JNI(jbyteArray, read)
(JNIEnv* env, jobject, jlong model, jlong gate, jbyteArray hint) {
  std::string words(static_cast<std::size_t>(env->GetArrayLength(hint)), '\0');
  env->GetByteArrayRegion(hint, 0, static_cast<jsize>(words.size()),
                          reinterpret_cast<jbyte*>(words.data()));
  const std::vector<float> sentence = Gate(gate)->Sentence();
  std::array<char, 1024> text{};
  const int n = OmniSpeechRead(
      reinterpret_cast<void*>(model), sentence.data(),
      static_cast<int>(sentence.size()), words.c_str(),
      [](void*) { return g_cancelled.load(); }, nullptr, text.data(),
      static_cast<int>(text.size()));
  if (n < 0) return nullptr;
  jbyteArray out = env->NewByteArray(n);
  if (out) {
    env->SetByteArrayRegion(out, 0, n, reinterpret_cast<jbyte*>(text.data()));
  }
  return out;
}

JNI(jlong, newGate)(JNIEnv*, jobject) {
  return reinterpret_cast<jlong>(new SpeechGate());
}

JNI(void, freeGate)(JNIEnv*, jobject, jlong gate) { delete Gate(gate); }

// Takes exactly 480 samples. Returns SpeechGate::State.
JNI(jint, addFrame)(JNIEnv* env, jobject, jlong gate, jshortArray samples) {
  std::array<jshort, SpeechGate::kFrame> pcm{};
  env->GetShortArrayRegion(samples, 0, SpeechGate::kFrame, pcm.data());
  if (env->ExceptionCheck()) return 0;
  std::array<float, SpeechGate::kFrame> frame{};
  for (int i = 0; i < SpeechGate::kFrame; i++) frame[i] = pcm[i] / 32768.0f;
  return static_cast<jint>(Gate(gate)->Add(frame.data()));
}

JNI(jboolean, blocked)(JNIEnv*, jobject, jlong gate) {
  return Gate(gate)->blocked() ? JNI_TRUE : JNI_FALSE;
}
