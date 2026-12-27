// The typefaces of Hades for this program only: "sans-serif" and "monospace" mean the files in the
// app's own folder, and everything else stays as the system has it. Call it before the first window.
#include <fontconfig/fontconfig.h>
#include <stdint.h>
#include <string.h>

// It comes before the system's rules, and only a search that starts with the plain name is changed,
// so a search for a certain typeface still finds that one.
static const char RULES[] =
    "<?xml version=\"1.0\"?><!DOCTYPE fontconfig SYSTEM \"urn:fontconfig:fonts.dtd\"><fontconfig>"
    "<match target=\"pattern\"><test name=\"family\" qual=\"first\"><string>sans-serif</string></test>"
    "<edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>Hades Text</string></edit></match>"
    "<match target=\"pattern\"><test name=\"family\" qual=\"first\"><string>monospace</string></test>"
    "<edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>Hades Mono</string></edit></match>"
    // The toolkit has one stand-in for letters that a typeface lacks, and asks for it as DejaVu Sans.
    // Where the large one for Chinese, Japanese and Korean is installed it takes that place, and
    // answers to the name. It holds the other common signs too.
    "<match target=\"pattern\"><test name=\"family\" qual=\"first\"><string>DejaVu Sans</string></test>"
    "<edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>Noto Sans CJK JP</string></edit></match>"
    "<match target=\"font\"><test name=\"family\"><string>Noto Sans CJK JP</string></test>"
    "<edit name=\"family\" mode=\"append\"><string>DejaVu Sans</string></edit></match>"
    "</fontconfig>";

// 1 when the typefaces in `folder` are in use, 0 when nothing was changed.
int32_t hades_fonts_use(const uint8_t *folder, uint64_t length) {
    char path[4096];
    if (!folder || length == 0 || length >= sizeof path || memchr(folder, 0, length)) return 0;
    memcpy(path, folder, length);
    path[length] = 0;
    FcConfig *config = FcConfigCreate();
    if (!config) return 0;
    if (FcConfigParseAndLoadFromMemory(config, (const FcChar8 *)RULES, FcTrue) &&
        FcConfigParseAndLoad(config, NULL, FcTrue) && FcConfigBuildFonts(config) &&
        FcConfigAppFontAddDir(config, (const FcChar8 *)path) && FcConfigSetCurrent(config)) {
        return 1;
    }
    FcConfigDestroy(config);
    return 0;
}
