# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Cheetah** is an iOS application for managing digital evidence collection and case management. Built with SwiftUI, it provides encrypted evidence storage, photo capture, and integrates with a backend API for secure case handling.

- **Platform**: iOS 18.5+
- **Language**: Swift 5.0
- **Framework**: SwiftUI with Combine
- **Architecture**: MVVM with declarative UI
- **Security**: CryptoKit for encryption (ChaCha20-Poly1305, SHA-256)

## Project Structure

```
Cheatah/
├── Cheatah.xcodeproj/          # Xcode project configuration
├── Cheatah/                     # Main application target
│   ├── CheatahApp.swift         # App entry point (stub)
│   ├── PrismaticCatchApp.swift  # Actual app entry point (active)
│   ├── ContentView.swift        # Placeholder view
│   ├── CasesListView.swift      # Main cases list
│   ├── CaseDetailView.swift     # Individual case details
│   ├── AddEvidenceView.swift    # Photo evidence upload
│   ├── Api.swift                # Backend API client
│   ├── CasesManager.swift       # Cases list view (duplicate)
│   └── CryptoManager.swift      # Encryption utilities
├── CheatahTests/                # Unit tests
└── CheatahUITests/              # UI tests
```

**Note**: There are two app entry points (`CheatahApp.swift` and `PrismaticCatchApp.swift`) - this should be consolidated.

## Building and Running

### Build the App
```bash
# Open in Xcode
open Cheatah/Cheatah.xcodeproj

# Build from command line
xcodebuild -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah \
  -configuration Debug \
  build

# Build for release
xcodebuild -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah \
  -configuration Release \
  build
```

### Run Tests
```bash
# Run unit tests
xcodebuild test \
  -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'

# Run UI tests only
xcodebuild test \
  -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:CheatahUITests

# Run specific test
xcodebuild test \
  -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:CheatahTests/CheatahTests/testExample
```

### Clean Build
```bash
# Clean build artifacts
xcodebuild clean \
  -project Cheatah/Cheatah.xcodeproj \
  -scheme Cheatah

# Clean derived data
rm -rf ~/Library/Developer/Xcode/DerivedData/Cheatah-*
```

## Architecture

### API Integration
- **Backend URL**: Configured in `Api.swift` via `APIConfig.baseURL`
- **Authentication**: JWT token stored in UserDefaults, sent as Bearer token
- **Networking**: Combine framework with `URLSession.dataTaskPublisher`
- **Error Handling**: Errors replaced with empty arrays (`.replaceError(with: [])`)

### Security & Encryption
All evidence is encrypted before upload using:
- **Algorithm**: ChaCha20-Poly1305 authenticated encryption
- **Key Size**: 256-bit symmetric keys
- **Integrity**: SHA-256 hashing for file verification
- **Key Generation**: Random keys (MVP) - production should use Secure Enclave

### Data Models
```swift
CaseItem:      id, title, status, consent, inserted_at
EvidenceItem:  id, type, source_url, meta
```

## Configuration Requirements

### Backend API Setup
1. Update `APIConfig.baseURL` in `Api.swift` with your backend URL
2. Ensure backend implements these endpoints:
   - `GET /api/cases` - List all cases
   - `GET /api/cases/:id/evidence` - Get case evidence
   - `POST /api/cases/:id/evidence` - Upload evidence
   - Case creation endpoint (referenced but not implemented)

### Development Team
- **Team ID**: `K6FP9N8XL7`
- **Bundle ID**: `Prismatic.Cheatah`
- Update in Xcode project settings if needed

## Recent Fixes & UI Enhancements (2025-10-22)

### ✅ All Issues Fixed

**Core Fixes:**
- ✅ **Memory Leak** - Fixed in `CaseDetailView.load()` - now uses `.store(in:)` correctly
- ✅ **Duplicate Files** - Removed `CasesManager.swift` and `ContentView.swift`
- ✅ **App Entry Points** - Consolidated to single entry point (`PrismaticCatchApp.swift`)
- ✅ **Error Handling** - Replaced `try!` with proper do-catch blocks and user feedback
- ✅ **Build Issues** - Added missing `import Foundation` to `CryptoManager.swift`
- ✅ **Type Conformance** - Added `Hashable` conformance to `CaseItem` and `EvidenceItem`
- ✅ **Button Syntax** - Fixed SwiftUI button syntax throughout

**Build Status:** ✅ **BUILD SUCCEEDED** - All code compiles cleanly

### 🎨 UI Enhancements

**New Design System:**
- Created `Theme.swift` with `AppColors`, `EmptyStateView`, `LoadingView`, `StatusBadge` components
- Consistent color scheme: Blue primary, green success, red danger
- Status badges with color coding (open/active/closed)
- Reusable empty state and loading components

**CasesListView:**
- 📱 Empty state with call-to-action button
- 🔄 Pull-to-refresh functionality
- 🎯 Loading state with spinner
- 💎 Custom case cards with icons, badges, and consent indicators
- 📊 Better spacing and inset grouped list style
- ✨ Folder icons with circular backgrounds

**CaseDetailView:**
- 📊 Stats card showing evidence counts by type (total, photos, links)
- 🎴 Evidence cards with type-specific icons and colors
- 📝 Empty state for no evidence
- 🔄 Loading state support
- 🎨 Card-based layout with shadows and rounded corners
- 📈 Better navigation with large title display

**CreateCaseView:**
- 🎯 Header icon with circular background
- 📝 Custom text field styling with focus state
- 🛡️ Enhanced consent toggle with shield icon and description
- ⚠️ Beautiful error message display
- 🔘 Large action button with loading spinner
- ⌨️ Auto-focus on title field
- 🎨 Card-based form layout

**AddEvidenceView:**
- 🖼️ Photo preview after selection (300px height)
- 📸 Large photo picker with dashed border
- 🔄 Change photo button
- 📊 Upload progress bar with percentage
- ⏱️ Multi-stage progress tracking (encrypt → upload)
- 💬 Detailed status messages
- ⚠️ Enhanced error display
- ✨ Header icon when no photo selected

**RAGChatView:**
- 👤 User and assistant avatars
- 💬 Custom bubble shapes (tail on correct side)
- 🎨 Different colors for user (blue) vs assistant (gray)
- ✨ Message animations (scale + opacity)
- 🕐 Timestamps with proper formatting
- 🧠 Brain icon for AI assistant
- 👥 Person icon for user
- 🌊 Shadows on message bubbles

### 📁 New Files Added
- `Theme.swift` - Design system with colors, empty states, badges, loading views
- `CreateCaseView.swift` - Case creation with polished form design
- `RAGChatView.swift` - Chat interface with avatars and custom bubbles
- `CombineExtensions.swift` - Async/await bridge for Combine publishers

### 💡 Remaining Considerations
- Silent error suppression with `.replaceError(with: [])` - consider showing errors to user
- Token storage uses UserDefaults - should migrate to Keychain for production
- Encryption keys are random (MVP) - implement Secure Enclave for production

## Development Guidelines

### SwiftUI Patterns
- Use `@State` for local view state
- Use `@StateObject` for observable objects (when needed)
- Prefer `NavigationStack` over deprecated `NavigationView` (iOS 16+)
- Use `.task` modifier instead of `.onAppear` for async operations

### Combine Best Practices
- Always store cancellables: `sink().store(in: &cancellables)`
- Use `@State private var cancellables = Set<AnyCancellable>()` pattern
- Prefer `.task` with async/await for new code

### Security Requirements
- Never commit API keys or tokens
- Use Keychain for token storage (currently using UserDefaults)
- Implement certificate pinning for production
- Use Secure Enclave for encryption keys in production

### Testing
- Write unit tests for all business logic
- Use XCTest framework
- Test encryption/decryption round-trips
- Mock API responses in tests

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
