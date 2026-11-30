#ifndef RUNNER_SYSTEM_FONTS_H_
#define RUNNER_SYSTEM_FONTS_H_

#include <flutter_linux/flutter_linux.h>

// Answers "list" on art.zoomon.daylightnotebook/fonts with the installed font
// families (lib/core/platform/system_fonts.dart): maps with "family" and
// "mono", read from Pango. The caller owns the returned channel and keeps it
// for as long as the view lives.
FlMethodChannel* system_fonts_channel_new(FlBinaryMessenger* messenger);

#endif  // RUNNER_SYSTEM_FONTS_H_
