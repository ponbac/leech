// Gives this process the faces in fonts/ without installing them. The UI library asks Fontconfig for
// `sans-serif` when a window opens, so call this before that.
#define _GNU_SOURCE 1
#include <stdint.h>

#if defined(LEECH_HEADLESS)
void leech_fonts(void) {}
#else
#include <fontconfig/fontconfig.h>
#include <stdio.h>
#include <sys/mman.h>
#include <unistd.h>

static const uint8_t sans_400[] = {
#embed "fonts/sans-400.ttf"
};
static const uint8_t sans_500[] = {
#embed "fonts/sans-500.ttf"
};
static const uint8_t sans_600[] = {
#embed "fonts/sans-600.ttf"
};
static const uint8_t serif[] = {
#embed "fonts/serif.ttf"
};

// Fontconfig and FreeType open a face by path. The descriptor stays open for as long as Leech runs.
static int add(FcConfig *cfg, const uint8_t *data, size_t len) {
    int fd = memfd_create("leech-font", MFD_CLOEXEC);
    if (fd < 0) return 0;
    for (size_t at = 0; at < len;) {
        ssize_t n = write(fd, data + at, len - at);
        if (n <= 0) { close(fd); return 0; }
        at += (size_t)n;
    }
    char path[32];
    snprintf(path, sizeof path, "/proc/self/fd/%d", fd);
    if (FcConfigAppFontAddFile(cfg, (const FcChar8 *)path)) return 1;
    close(fd);
    return 0;
}

// The system's rules add `sans-serif` to the end of most patterns, and the UI library looks for the
// letters that Leech Sans lacks with such a pattern. So the first rule, which goes before the
// system's, marks the patterns that ask for `sans-serif` itself, and the last one answers those.
#define RULE(body) "<?xml version=\"1.0\"?><!DOCTYPE fontconfig SYSTEM \"fonts.dtd\"><fontconfig><match target=\"pattern\">" body "</match></fontconfig>"
static const char mark[] = RULE(
    "<test qual=\"first\" name=\"family\"><string>sans-serif</string></test>"
    "<edit name=\"leech_sans\" mode=\"assign\"><string>yes</string></edit>");
static const char answer[] = RULE(
    "<test name=\"leech_sans\"><string>yes</string></test>"
    "<edit name=\"family\" mode=\"prepend_first\" binding=\"strong\"><string>Leech Sans</string></edit>");

void leech_fonts(void) {
    FcConfig *cfg = FcConfigCreate();
    int ok = cfg && FcConfigParseAndLoadFromMemory(cfg, (const FcChar8 *)mark, FcTrue) && FcConfigParseAndLoad(cfg, NULL, FcTrue)
        && FcConfigParseAndLoadFromMemory(cfg, (const FcChar8 *)answer, FcTrue) && FcConfigBuildFonts(cfg)
        && add(cfg, sans_400, sizeof sans_400) && add(cfg, sans_500, sizeof sans_500) && add(cfg, sans_600, sizeof sans_600) && add(cfg, serif, sizeof serif)
        && FcConfigSetCurrent(cfg);
    if (cfg) FcConfigDestroy(cfg);
    if (!ok) fputs("leech: its own fonts did not load, so the text looks different\n", stderr);
}
#endif
