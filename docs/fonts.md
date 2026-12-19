# Fonts

Design fonts: **Lora Bold** (headings) and **DM Sans** (body), both
SIL Open Font License 1.1. License notices:
`app/assets/fonts/OFL-Lora.txt`, `app/assets/fonts/OFL-DMSans.txt`.

The font files themselves (`Lora.ttf`, `DMSans.ttf`) are binary and
are added to `app/assets/fonts/` through the repository web upload.
After adding them, restore this declaration in `app/pubspec.yaml`
under `flutter:` and rebuild:

```yaml
  fonts:
    - family: Lora
      fonts:
        - asset: assets/fonts/Lora.ttf
          weight: 700
    - family: DM Sans
      fonts:
        - asset: assets/fonts/DMSans.ttf
```

Until then the app uses the platform fallback fonts; layout, sizes,
and contrast are unchanged. No remote font fetching is used.
