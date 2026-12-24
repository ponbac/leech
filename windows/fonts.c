// Draws a window with the faces in linux/fonts, which stand in for those of the Mac. They are part of
// the program, so nothing is installed or written to the disk.
#include <stdint.h>
#include <stdio.h>

// From the UI library. The faces 0, 1 and 2 are the regular, medium and semibold ones of the system.
extern uint32_t blood_win_register_font(uint64_t host, uint32_t face, uint32_t weight, const uint8_t *data, uint64_t len);

static const uint8_t sans_400[] = {
#embed "../linux/fonts/sans-400.ttf"
};
static const uint8_t sans_500[] = {
#embed "../linux/fonts/sans-500.ttf"
};
static const uint8_t sans_600[] = {
#embed "../linux/fonts/sans-600.ttf"
};
static const uint8_t serif[] = {
#embed "../linux/fonts/serif.ttf"
};

void leech_windows_fonts(uint64_t host, uint32_t serif_face) {
    if (!blood_win_register_font(host, 0, 0, sans_400, sizeof sans_400) || !blood_win_register_font(host, 1, 1, sans_500, sizeof sans_500)
        || !blood_win_register_font(host, 2, 2, sans_600, sizeof sans_600) || !blood_win_register_font(host, serif_face, 0, serif, sizeof serif))
        fputs("leech: its own fonts did not load, so the text looks different\n", stderr);
}
