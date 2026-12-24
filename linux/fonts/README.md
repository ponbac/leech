# Faces for the Linux window

On a Mac, Leech draws in San Francisco and New York, which Apple licenses for Apple systems only. These two take their place and have the same widths and line heights:

- `sans-*.ttf`, "Leech Sans", is [Inter](https://github.com/rsms/inter) at its text size.
- `serif.ttf`, "Leech Serif", is [Source Serif 4](https://github.com/adobe-fonts/source-serif) at a display size, 6% larger.

Both are cut down to the letters that Leech can show, renamed, and under the SIL Open Font License: see `OFL-Inter.txt` and `OFL-SourceSerif4.txt`. `uv run linux/fonts/make.py` builds them again.
