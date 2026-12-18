#ifndef STT_CORE_H
#define STT_CORE_H
#include <stddef.h>
#include <stdint.h>

typedef struct SttEngine SttEngine;

SttEngine *init_engine(const char *asr_path, const char *vad_path, uint32_t threads, char **error);
char *transcribe_audio(const SttEngine *engine, const float *pcm, size_t len, const char *langs);
void free_string(char *s);
void free_engine(SttEngine *engine);

#endif
