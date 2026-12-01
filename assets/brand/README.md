# Mosix branding

The Mosix logo is the steel **M** mark from [`logo.svg`](../../logo.svg) with
the word **Mosix** set in Google Sans Flex (weight 600), the app's own font.

- Black: `#030304` (icon tile and dark marks)
- Steel gradient: `#F7F8FA`, `#969BA1`, `#F4F6F8`, `#656B72`, `#E0E3E7`, `#81878E`, `#F6F7F9`
- Mist: `#C9CDD2`
- Ink: `#111214` (wordmark on light backgrounds)
- Paper: `#FFFFFF`

`logo/` holds the mark, wordmark, horizontal and stacked lockups and the app
badge as SVG (with outlined text) and as PNG at 1x, 2x and 4x. The `teal`
mark name is kept for compatibility and now holds the steel mark.

Every logo and platform icon is generated from the M mark:

```sh
pip install pillow fonttools
python3 scripts/generate_brand_assets.py
```

That rewrites `assets/brand/logo`, the iOS and macOS app icon sets, the Windows
`.ico`, the Linux packaging icons and the Android TV wordmark. The Android
launcher icons come from `icon_android.png`, `icon_foreground_android.png` and
`icon.png` through `dart run flutter_launcher_icons`.
