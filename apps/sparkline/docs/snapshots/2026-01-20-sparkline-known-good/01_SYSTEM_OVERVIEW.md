# System Overview - Sparkline Known-Good Snapshot

**Evidence Source**: Repository analysis, configuration files, test suites
**Last Verified**: 2026-01-20

## What Sparkline IS

**Core Definition**: Sparkline is an AI-powered content analysis API that predicts viral potential of social media content with epistemic confidence.

**Evidence**:
- `lib/sparkline_web/router.ex:282-289` - Core API endpoints
- `lib/sparkline/analysis/analyzer.ex:1-23` - Main analysis entry point
- `config/runtime.exs:1-15` - System configuration

### Primary Functions

1. **Content Analysis** - Analyzes text + optional images for viral potential
   - **File**: `lib/sparkline/analysis/core_engine.ex` (1649 lines)
   - **Input**: Text content (max 10,000 chars) + optional image URL
   - **Output**: Viral score (0-100), confidence (0-1), platform recommendations

2. **Platform Intelligence** - Provides platform-specific optimization
   - **File**: `lib/sparkline/core/platform_intelligence.ex` (847 lines)
   - **Supported Platforms**: X, LinkedIn, Instagram, TikTok, Facebook
   - **Output**: Decision gates, optimization recommendations per platform

3. **Counterfactual Generation** - "What-if" scenarios with impact predictions
   - **File**: `lib/sparkline/core/counterfactual_engine.ex` (595 lines)
   - **Types**: 9 counterfactual categories (headline, timing, format, etc.)
   - **Output**: Alternative scenarios with predicted improvement deltas

4. **Vision Analysis** - Image + text combined analysis
   - **File**: `lib/sparkline/vision/analyzer.ex` (428 lines)
   - **Provider**: Anthropic Claude Vision only (OpenAI blocked)
   - **Capability**: Image understanding + text context integration

## What Sparkline IS NOT

❌ **Not a social media management platform** - No posting, scheduling, or account management
❌ **Not a content creation tool** - No content generation, only analysis
❌ **Not a metrics tracking dashboard** - No historical data tracking or analytics
❌ **Not a user-facing application** - API-first design for developers/integrations

**Evidence**: Router configuration shows pure API endpoints, no user dashboard routes except staging admin panel.

## High-Level System Components

### Backend API Layer
**Location**: `lib/sparkline_web/`
**Purpose**: HTTP API endpoints, authentication, request/response handling
**Key Files**:
- `router.ex:57-482` - Complete API routing definition
- `controllers/api/v1/analysis_controller.ex:1-186` - Main analysis endpoints
- `controllers/sparkline_analyze_controller.ex:1-89` - Legacy v1.0 endpoint

**API Structure**:
```
/api/sparkline/v1/analyze   → Legacy frozen endpoint (API key auth)
/api/v1/analyze            → Async analysis (API key auth)
/api/v1/analyze_jwt        → JWT-based analysis (frontend-friendly)
/api/v1/auth/*             → Authentication endpoints
/api/v1/billing/*          → Billing and credits management
```

### Analysis Engine
**Location**: `lib/sparkline/analysis/` + `lib/sparkline/core/`
**Purpose**: Core content analysis, scoring, and recommendation generation
**Key Files**:
- `analysis/core_engine.ex` (1649 lines) - Main CORE analysis implementation
- `analysis/analyzer.ex` (583 lines) - Analysis orchestration and mode selection
- `core/counterfactual_engine.ex` (595 lines) - Alternative scenario generation
- `core/platform_intelligence.ex` (847 lines) - Platform-specific optimization

**Processing Pipeline**:
```
Input Validation → Content Analysis → Platform Intelligence →
Counterfactual Generation → Response Formatting → Contract Validation
```

### Authentication Model
**Location**: `lib/sparkline/auth/` + `lib/sparkline_web/plugs/`
**Purpose**: User management, JWT tokens, API keys, workspace isolation
**Key Files**:
- `auth.ex:1-142` - User authentication context
- `plugs/jwt_auth_with_cors.ex:1-33` - JWT authentication plug
- `plugs/api_auth.ex:1-89` - API key authentication plug

**Auth Mechanisms**:
- **JWT Tokens**: For frontend applications, workspace-scoped
- **API Keys**: For server-to-server integration, workspace-scoped
- **Basic Auth**: For admin/staging access (SwaggerUI)

### Credits & Billing System
**Location**: `lib/sparkline/billing/`
**Purpose**: Credit management, payment processing, usage tracking
**Key Files**:
- `billing.ex:1-89` - Billing context and core functions
- `billing/ledger_integration.ex:1-234` - Credit transactions
- `billing/dodo_client.ex:1-156` - Dodo payment provider integration

**Multi-Provider Support**:
- **Stripe**: Credit card processing
- **LemonSqueezy**: Alternative payment processor
- **Dodo**: Primary staging/testing provider

### Staging Environment
**Location**: Configuration in `fly.toml`, `fly.staging.toml`
**Purpose**: Production-like testing environment
**Domain**: `api.viral.expert`
**Database**: Shared with production (separation recommended)

**Evidence**:
- `fly.staging.toml:1-45` - Staging deployment configuration
- `config/runtime.exs:89-108` - Environment-specific configuration

## System Architecture Diagram

```mermaid
graph TB
    %% External Layer
    Client[Client Applications]
    Staging[Staging: api.viral.expert]
    Production[Production Environment]

    %% API Layer
    Router[Phoenix Router<br/>lib/sparkline_web/router.ex]
    Auth[Authentication Layer<br/>JWT + API Keys]

    %% Core Analysis Components
    Analyzer[Analysis Orchestrator<br/>lib/sparkline/analysis/analyzer.ex]
    CoreEngine[CORE Engine<br/>lib/sparkline/analysis/core_engine.ex<br/>1649 lines]
    Vision[Vision Analysis<br/>lib/sparkline/vision/analyzer.ex]
    Platform[Platform Intelligence<br/>lib/sparkline/core/platform_intelligence.ex]
    Counterfactual[Counterfactual Engine<br/>lib/sparkline/core/counterfactual_engine.ex]

    %% Support Systems
    Billing[Billing System<br/>lib/sparkline/billing/]
    Credits[Credit Management<br/>Ledger Integration]
    Database[(PostgreSQL Database<br/>Shared staging/production)]

    %% External Services
    Anthropic[Anthropic Claude<br/>Vision + Text Analysis]
    Dodo[Dodo Payments<br/>Staging Provider]
    Stripe[Stripe Payments<br/>Production Provider]

    %% Request Flow
    Client --> Router
    Router --> Auth
    Auth --> Analyzer

    %% Analysis Pipeline
    Analyzer --> CoreEngine
    Analyzer --> Vision
    CoreEngine --> Platform
    CoreEngine --> Counterfactual
    Vision --> Anthropic

    %% Billing Flow
    Analyzer --> Credits
    Credits --> Billing
    Billing --> Dodo
    Billing --> Stripe

    %% Data Storage
    Auth --> Database
    Billing --> Database
    Analyzer --> Database

    %% Environment Deployment
    Router -.-> Staging
    Router -.-> Production

    %% Styling
    classDef coreEngine fill:#e1f5fe
    classDef apiLayer fill:#f3e5f5
    classDef external fill:#fff3e0
    classDef database fill:#e8f5e8

    class CoreEngine,Platform,Counterfactual,Vision coreEngine
    class Router,Auth,Analyzer apiLayer
    class Client,Anthropic,Dodo,Stripe external
    class Database database
```

## System Boundaries

### What's Included in This Snapshot
✅ **API Layer**: All HTTP endpoints and controllers
✅ **Analysis Engine**: Complete CORE + PRO analysis pipeline
✅ **Authentication**: JWT + API key systems
✅ **Billing**: Multi-provider payment integration
✅ **Configuration**: All environment and deployment configs
✅ **Tests**: 140+ test files covering critical paths
✅ **Staging Environment**: Complete staging deployment

### What's NOT Included
❌ **Production Secrets**: All sensitive values redacted
❌ **User Data**: No actual user content or PII
❌ **Historical Data**: Only current system state documented
❌ **External Dependencies**: Third-party service internals not covered
❌ **Infrastructure**: Fly.io platform internals not documented

## Key System Characteristics

### Performance Profile
- **CORE Analysis**: < 10 seconds (typically 2-5s)
- **PRO Analysis**: < 30 seconds (includes AI insights)
- **Vision Analysis**: + 3-8 seconds for image processing
- **Concurrent Requests**: Supported with workspace isolation

**Evidence**: `lib/sparkline/analysis/analyzer.ex:45-67` - Timeout configurations

### Reliability Features
- **Deterministic Output**: Same input always produces same result
- **Contract Enforcement**: 27 API invariants automatically validated
- **Graceful Degradation**: Fallback modes for service failures
- **Rate Limiting**: Per-workspace request throttling

**Evidence**:
- `lib/sparkline/analysis/contract_enforcer.ex:1-391` - Contract validation
- `lib/sparkline/analysis/core_engine.ex:89-112` - Deterministic seeding

### Security Measures
- **Input Validation**: Content length limits, format validation
- **Authentication**: Multi-layer auth with workspace isolation
- **Provider Restrictions**: Anthropic Claude only (OpenAI blocked for vision)
- **Audit Logging**: Request tracking and audit trails

**Evidence**: `lib/sparkline_web/plugs/audit_logger.ex:1-67` - Audit logging implementation

---

**Next Document**: [02_ANALYSIS_ENGINE.md](02_ANALYSIS_ENGINE.md) - Deep dive into the analysis engine architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
