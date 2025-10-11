# Changelog

All notable changes to the Prismatic Platform will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.1] - 2025-10-11

### Added
- **Modern Flowbite Login Screen** with SSO support
  - Professional card-based layout with proper spacing and shadows
  - SSO authentication buttons for Google, GitHub, and Microsoft
  - OAuth integration via Ueberauth with complete callback handling
  - Loading states and animated spinners for all interactions
  - Password visibility toggle with eye icon
  - Remember me checkbox with Flowbite styling
  - Forgot password link
  - Responsive design for mobile, tablet, and desktop
  - Full dark mode support with Flowbite dark theme classes
  - ARIA labels and accessibility compliance (WCAG)
  - Account lockout display with live countdown timer
  - Professional branded header with logo
  - Clean divider between SSO and email login options
  - Sign up link with consistent styling

### Changed
- Upgraded login screen from basic design to modern Flowbite UI
- Enhanced authentication flow with OAuth provider support
- Improved mobile responsiveness with proper breakpoints
- Enhanced accessibility with comprehensive ARIA labels

### Security
- Maintained rate limiting and IP-based brute force protection
- Maintained account lockout mechanism with countdown display
- Added OAuth provider authentication (Google, GitHub, Microsoft)
- Secure token-based SSO authentication flow

## [0.2.0] - 2025-10-11

### Added
- Comprehensive Analytics telemetry testing (12 test cases) covering:
  - Telemetry events with/without adapter key
  - Graceful handling of pre-resolution failures
  - Error metrics tracking
  - High-volume mixed event stability
- McpLive helper function test scaffolding (33 test cases, authentication required for full testing)
- MCP Enforcement module with comprehensive testing (263 test cases) for agent coordination:
  - Agent deployment registration and lifecycle
  - Progress broadcasting via PubSub
  - Cross-agent coordination messaging
  - Artifact sharing infrastructure
  - Health check mechanisms
  - Concurrent deployment handling

### Fixed
- **[CRITICAL]** PrismaticStorage.Analytics crashes when telemetry events missing `:adapter` key
  - Added defensive pattern matching for events with/without adapter metadata
  - Prevents crashes when operations fail before adapter resolution
  - File: `apps/prismatic_storage/lib/prismatic_storage/analytics.ex` (lines 469-519)

### Changed
- Analytics module now silently ignores telemetry events without adapter metadata (expected for pre-resolution failures)
- Test coverage improved for storage telemetry and MCP coordination workflows

## [0.1.0] - 2025-10-11

### Added
- Initial project structure
- Multi-domain architecture (LLM, OSINT, Storage, MCP, Agents)
- Phoenix LiveView web interface with real-time dashboards
- MCP (Model Context Protocol) coordination infrastructure
- 180+ specialized AI agents for various domains
- Comprehensive test suites across multiple apps

