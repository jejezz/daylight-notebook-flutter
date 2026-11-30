#ifndef RUNNER_SYSTEM_FONTS_H_
#define RUNNER_SYSTEM_FONTS_H_

#include <flutter/encodable_value.h>

// Installed font families for the editor font picker
// (lib/core/platform/system_fonts.dart): a list of maps with "family" (the
// en-us name), "name" (in the user's language), "mono" and "symbol". Read from
// DirectWrite, the collection Flutter itself looks families up in. Empty when
// DirectWrite fails.
flutter::EncodableList ListSystemFonts();

#endif  // RUNNER_SYSTEM_FONTS_H_
