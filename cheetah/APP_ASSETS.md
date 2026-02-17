# App Assets Guide

## App Icon Requirements

The Cheetah app needs app icons for various sizes. Place them in `Cheatah/Cheatah/Assets.xcassets/AppIcon.appiconset/`.

### Required Sizes (iOS)
- **iPhone**
  - 60x60 @2x (120x120) - iPhone Notification
  - 60x60 @3x (180x180) - iPhone Notification
  - 29x29 @2x (58x58) - iPhone Settings
  - 29x29 @3x (87x87) - iPhone Settings
  - 40x40 @2x (80x80) - iPhone Spotlight
  - 40x40 @3x (120x120) - iPhone Spotlight
  - 60x60 @2x (120x120) - iPhone App
  - 60x60 @3x (180x180) - iPhone App

- **iPad**
  - 20x20 @1x (20x20) - iPad Notification
  - 20x20 @2x (40x40) - iPad Notification
  - 29x29 @1x (29x29) - iPad Settings
  - 29x29 @2x (58x58) - iPad Settings
  - 40x40 @1x (40x40) - iPad Spotlight
  - 40x40 @2x (80x80) - iPad Spotlight
  - 76x76 @1x (76x76) - iPad App
  - 76x76 @2x (152x152) - iPad App
  - 83.5x83.5 @2x (167x167) - iPad Pro

- **App Store**
  - 1024x1024 @1x - App Store icon (no transparency)

### Design Recommendations

**Cheetah App Icon Concept:**
- Primary color: Blue (#007AFF - iOS system blue)
- Icon: Stylized cheetah or folder with security shield
- Style: Modern, minimal, professional
- Format: PNG with transparency (except App Store icon)

**Suggested Tools:**
- [SF Symbols](https://developer.apple.com/sf-symbols/) - Use system icons as base
- [Figma](https://www.figma.com) - Design tool
- [App Icon Generator](https://www.appicon.co/) - Generate all sizes from 1024x1024

### Quick Setup

1. **Design 1024x1024 master icon**
2. **Use App Icon Generator:**
   ```
   https://www.appicon.co/
   Upload your 1024x1024 PNG
   Download iOS icon set
   ```
3. **Add to Xcode:**
   - Open `Cheatah.xcodeproj`
   - Navigate to Assets.xcassets → AppIcon
   - Drag and drop generated icons

## Launch Screen

The app uses a system-generated launch screen. To customize:

1. Edit `Info.plist`:
   ```xml
   <key>UILaunchScreen</key>
   <dict>
       <key>UIColorName</key>
       <string>LaunchScreenBackground</string>
       <key>UIImageName</key>
       <string>LaunchIcon</string>
   </dict>
   ```

2. Add color to Assets:
   - Create Color Set named "LaunchScreenBackground"
   - Set to app primary color (blue)

3. Add launch icon:
   - Create Image Set named "LaunchIcon"
   - Use simplified version of app icon

## Current Status

- ✅ App builds successfully
- ⚠️ Using default app icon (need custom design)
- ✅ System launch screen (adequate for MVP)
- ✅ All UI components use consistent theming

## Next Steps

1. Design custom app icon (1024x1024)
2. Generate all required sizes
3. Add to Assets.xcassets
4. Optional: Create custom launch screen
5. Test on device to verify appearance

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
