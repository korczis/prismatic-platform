# Changelog

All notable changes to the Prismatic Platform will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased] - 2025-10-12

### Added - LLM Subsystem Completion

#### Provider Adapters
- **Ollama Adapter** (586 lines) - Complete with NDJSON streaming, retry logic, health checks
  - Exponential backoff with jitter (3 attempts)
  - Zero-cost calculation for local models
  - Telemetry events for streaming lifecycle
  - Configuration via `OLLAMA_BASE_URL` environment variable
  
- **LM Studio Adapter** (573 lines) - OpenAI-compatible with SSE streaming
  - Optional API key support for authenticated instances
  - Dynamic model discovery from local server
  - Proper error handling and retry mechanisms
  - Configuration via `LMSTUDIO_BASE_URL` and `LMSTUDIO_API_KEY`

#### Core Infrastructure
- **ProviderManager** (429 lines) - Centralized provider coordination
  - Unified interface for all 4 providers (OpenAI, Anthropic, Ollama, LM Studio)
  - Dynamic cost calculation based on provider/model
  - Configuration merging from multiple sources
  - Health check validation for connectivity
  - Comprehensive error handling

#### Integration & Fixes
- **ChatSession Integration** - Refactored to use ProviderManager
  - Removed duplicate adapter routing code
  - Integrated dynamic cost calculation
  - Proper streaming callback support
  - Per-turn persistence to database

- **Schema Alignment** - Fixed critical mismatches
  - Updated `LlmRuns` schema to match migration (conversation_id, status, timestamps)
  - Added `started_at` and `finished_at` to `LlmTurns` schema
  - Replaced `agent_id`/`society_id` with `agent_ref` in `LlmConversations`
  - Added `status` and `order_idx` to `LlmThreads` schema

#### Configuration
- **Runtime Configuration** - Production-ready LLM setup
  - Environment-based provider configuration
  - Sensible defaults for local servers
  - Health check interval (30s)
  - Documented in `.env.example` with setup links

### Technical Details
- **Retry Logic**: Exponential backoff (1s, 2s, 4s) with 0-500ms jitter
- **Telemetry**: Comprehensive events for start/chunk/complete/error across all providers
- **Cost Tracking**: Provider-specific pricing with zero cost for local models
- **Streaming**: Real-time SSE/NDJSON parsing with proper buffering
- **Error Handling**: Distinct retry strategies for transient vs permanent errors

### Documentation
- Added LLM provider setup instructions to `.env.example`
- Links to API key registration (OpenAI, Anthropic)
- Links to local server downloads (Ollama, LM Studio)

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

