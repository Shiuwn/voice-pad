// Private stdin: one byte of prompt length, UTF-8 prompt, then mono PCM16LE at 16 kHz.
// The parent controls the model path and deadline. Never write audio to disk.
#include "whisper.h"
#include <algorithm>
#include <cstdio>
#include <cstdint>
#include <cwchar>
#include <fcntl.h>
#include <io.h>
#include <thread>
#include <vector>

int wmain(int argc, wchar_t **argv) {
    if (argc != 3) return 1;
    FILE *model = _wfopen(argv[1], L"rb");
    if (!model) return 2;
    whisper_model_loader loader = {
        model,
        [](void *f, void *dst, size_t n) { return fread(dst, 1, n, static_cast<FILE *>(f)); },
        [](void *f) { return feof(static_cast<FILE *>(f)) != 0; },
        [](void *f) { fclose(static_cast<FILE *>(f)); }
    };
    auto config = whisper_context_default_params();
    config.use_gpu = false;
    auto ctx = whisper_init_with_params(&loader, config);
    if (!ctx) return 3;
    if (!wcscmp(argv[2], L"check")) {
        whisper_free(ctx);
        return 0;
    }
    _setmode(_fileno(stdin), _O_BINARY);
    _setmode(_fileno(stdout), _O_BINARY);
    const int length = fgetc(stdin);
    char prompt[202] = {' '};
    if (length < 0 || length > 200 || fread(prompt + 1, 1, length, stdin) != size_t(length)) return 4;
    std::vector<float> audio;
    int16_t chunk[4096];
    while (auto n = fread(chunk, sizeof(int16_t), 4096, stdin)) {
        if (audio.size()+n > 16000*120) return 4;
        for (size_t i=0; i<n; ++i) audio.push_back(chunk[i]/32768.0f);
    }
    if (audio.empty() || ferror(stdin)) return 4;
    audio.resize(std::max<size_t>(audio.size(), 16000), 0);
    auto p = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    p.n_threads = std::max(1u, std::min(6u, std::thread::hardware_concurrency()));
    p.language = !wcscmp(argv[2], L"en") ? "en" : "zh";
    p.print_progress = p.print_realtime = p.print_timestamps = false;
    p.no_context = true;
    p.initial_prompt = length ? prompt : nullptr;
    p.temperature_inc = 0;
    if (whisper_full(ctx, p, audio.data(), int(audio.size()))) return 5;
    for (int i=0; i<whisper_full_n_segments(ctx); ++i)
        fputs(whisper_full_get_segment_text(ctx,i),stdout);
    whisper_free(ctx);
    return 0;
}
