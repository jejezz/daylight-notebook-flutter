#include "system_fonts.h"

#include <pango/pangocairo.h>

static constexpr char kFontsChannel[] = "art.zoomon.daylightnotebook/fonts";

// Pango's own aliases, not installed fonts.
static gboolean is_alias(const gchar* name) {
  return g_ascii_strcasecmp(name, "Sans") == 0 ||
         g_ascii_strcasecmp(name, "Serif") == 0 ||
         g_ascii_strcasecmp(name, "Monospace") == 0 ||
         g_ascii_strcasecmp(name, "System-ui") == 0;
}

static FlValue* list_system_fonts() {
  PangoFontMap* map = pango_cairo_font_map_get_default();
  PangoFontFamily** families = nullptr;
  int count = 0;
  pango_font_map_list_families(map, &families, &count);
  FlValue* list = fl_value_new_list();
  for (int i = 0; i < count; i++) {
    const gchar* name = pango_font_family_get_name(families[i]);
    if (name == nullptr || is_alias(name)) continue;
    FlValue* font = fl_value_new_map();
    fl_value_set_string_take(font, "family", fl_value_new_string(name));
    fl_value_set_string_take(
        font, "mono",
        fl_value_new_bool(pango_font_family_is_monospace(families[i])));
    fl_value_append_take(list, font);
  }
  g_free(families);
  return list;
}

static void fonts_method_call_cb(FlMethodChannel* channel,
                                 FlMethodCall* method_call,
                                 gpointer user_data) {
  if (g_strcmp0(fl_method_call_get_name(method_call), "list") == 0) {
    g_autoptr(FlValue) fonts = list_system_fonts();
    fl_method_call_respond_success(method_call, fonts, nullptr);
  } else {
    fl_method_call_respond_not_implemented(method_call, nullptr);
  }
}

FlMethodChannel* system_fonts_channel_new(FlBinaryMessenger* messenger) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(messenger, kFontsChannel,
                                                   FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, fonts_method_call_cb,
                                            nullptr, nullptr);
  return channel;
}
