#include "system_fonts.h"

#include <dwrite_1.h>
#include <windows.h>
#include <wrl/client.h>

#include <string>

#include "utils.h"

namespace {

using Microsoft::WRL::ComPtr;

std::wstring StringAt(IDWriteLocalizedStrings* strings, UINT32 index) {
  UINT32 length = 0;
  if (FAILED(strings->GetStringLength(index, &length))) return std::wstring();
  std::wstring value(static_cast<size_t>(length) + 1, L'\0');
  if (FAILED(strings->GetString(index, &value[0], length + 1))) {
    return std::wstring();
  }
  value.resize(length);
  return value;
}

std::wstring StringFor(IDWriteLocalizedStrings* strings,
                       const wchar_t* locale) {
  UINT32 index = 0;
  BOOL exists = FALSE;
  if (FAILED(strings->FindLocaleName(locale, &index, &exists)) || !exists) {
    return std::wstring();
  }
  return StringAt(strings, index);
}

// Narrow and wide Latin letters have the same advance. Some fixed-width fonts
// (Korean and Chinese ones whose own letters are twice as wide) do not set the
// monospace flag DirectWrite reads.
bool SameLatinWidths(IDWriteFontFace* face) {
  constexpr UINT32 kCount = 5;
  const UINT32 samples[kCount] = {'i', 'W', 'm', '.', '0'};
  UINT16 glyphs[kCount] = {};
  if (FAILED(face->GetGlyphIndices(samples, kCount, glyphs))) return false;
  for (UINT16 glyph : glyphs) {
    if (glyph == 0) return false;
  }
  DWRITE_GLYPH_METRICS metrics[kCount] = {};
  if (FAILED(face->GetDesignGlyphMetrics(glyphs, kCount, metrics))) {
    return false;
  }
  for (const auto& metric : metrics) {
    if (metric.advanceWidth != metrics[0].advanceWidth) return false;
  }
  return true;
}

}  // namespace

flutter::EncodableList ListSystemFonts() {
  flutter::EncodableList list;
  ComPtr<IDWriteFactory> factory;
  if (FAILED(::DWriteCreateFactory(
          DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory),
          reinterpret_cast<IUnknown**>(factory.GetAddressOf())))) {
    return list;
  }
  ComPtr<IDWriteFontCollection> collection;
  // TRUE: include fonts installed since the last call.
  if (FAILED(factory->GetSystemFontCollection(&collection, TRUE))) return list;

  wchar_t locale[LOCALE_NAME_MAX_LENGTH] = L"en-us";
  ::GetUserDefaultLocaleName(locale, LOCALE_NAME_MAX_LENGTH);

  const UINT32 count = collection->GetFontFamilyCount();
  for (UINT32 i = 0; i < count; i++) {
    ComPtr<IDWriteFontFamily> family;
    ComPtr<IDWriteLocalizedStrings> names;
    if (FAILED(collection->GetFontFamily(i, &family)) ||
        FAILED(family->GetFamilyNames(&names))) {
      continue;
    }
    std::wstring english = StringFor(names.Get(), L"en-us");
    if (english.empty()) english = StringAt(names.Get(), 0);
    if (english.empty()) continue;
    std::wstring localized = StringFor(names.Get(), locale);
    if (localized.empty()) localized = english;

    bool mono = false;
    bool symbol = false;
    ComPtr<IDWriteFont> font;
    if (SUCCEEDED(family->GetFirstMatchingFont(
            DWRITE_FONT_WEIGHT_NORMAL, DWRITE_FONT_STRETCH_NORMAL,
            DWRITE_FONT_STYLE_NORMAL, &font))) {
      symbol = font->IsSymbolFont() != FALSE;
      ComPtr<IDWriteFont1> font1;
      if (SUCCEEDED(font.As(&font1))) {
        mono = font1->IsMonospacedFont() != FALSE;
      }
      ComPtr<IDWriteFontFace> face;
      if (!mono && !symbol && SUCCEEDED(font->CreateFontFace(&face))) {
        mono = SameLatinWidths(face.Get());
      }
    }

    flutter::EncodableMap item;
    item[flutter::EncodableValue("family")] =
        flutter::EncodableValue(Utf8FromUtf16(english.c_str()));
    item[flutter::EncodableValue("name")] =
        flutter::EncodableValue(Utf8FromUtf16(localized.c_str()));
    item[flutter::EncodableValue("mono")] = flutter::EncodableValue(mono);
    item[flutter::EncodableValue("symbol")] = flutter::EncodableValue(symbol);
    list.emplace_back(std::move(item));
  }
  return list;
}
