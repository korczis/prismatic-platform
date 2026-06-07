# Sparkline — Platforma pro analýzu obsahu (Content Analysis Platform)

## 🇨🇿 Manažerské shrnutí

Sparkline je samostatná SaaS aplikace běžící na portu 4002 (vedle hlavního Prismatic webu na 4000). Specializuje se na sofistikovanou analýzu obsahu — virality scoring, engagement analysis, security risk assessment, business intelligence. Slouží jako standalone servis pro klienty, kteří potřebují content analytics bez plné Prismatic suite.

Architektonicky Sparkline využívá Phoenix Umbrella umbrella + LiveView, multi-tenant architekturu s workspace isolation a RBAC, multi-provider billing (Stripe, LemonSqueezy, Dodo), a security perimeter pro risk assessment a CVE tracking. Klíčové funkce: epistemická virality engine s Monte Carlo confidence intervaly (90/95/99% CI), vision analysis pipeline s multi-provider image classification, a comprehensive security middleware (API auth, JWT, rate limiting, quota enforcement, audit logging).

## Abstract

Content virality analysis platform providing sophisticated scoring, engagement prediction, and multi-tenant business intelligence.



**Version**: 0.1.0
**Status**: PRODUCTION READY (Phase 1 Complete)
**Migration**: COMPLETED 2026-01-27

## Overview

Sparkline is a Phoenix-based content analysis platform integrated into the Prismatic Platform umbrella. It provides sophisticated content virality analysis, engagement scoring, and business intelligence capabilities.

## Migration Status

**Phase 1: Move As-Is** - COMPLETED
- Full migration from standalone `/sparkline` to `apps/sparkline/` umbrella app
- All dependencies converted to `in_umbrella: true` pattern
- Compilation verified and operational
- 569 modules compiled successfully

**Phase 2: Future Refactoring** - NOT STARTED (Not in MVP scope)
- Consider splitting into multiple apps if needed
- Extract shared components to separate umbrella apps
- Improve module boundaries and dependencies

## Core Features

### Analysis Engine
- Content virality scoring (algorithmic + ML hybrid)
- Engagement prediction and interpretation
- Multi-platform content analysis (social media, web)
- Monte Carlo simulation for confidence intervals
- Epistemic framework with uncertainty quantification

### Business Logic
- User accounts and workspaces
- API key management and rate limiting
- Billing integration (Stripe, Dodo, LemonSqueezy)
- Credit-based usage accounting
- Subscription management

### Security & Perimeter
- Risk assessment engine with evidence caching
- Continuous monitoring system
- CVE inference and breach detection
- Compliance reporting

## Architecture

```elixir
apps/sparkline/
|-- lib/
|   |-- sparkline/              # Business logic (569 modules)
|   |   |-- accounts/           # User/workspace management
|   |   |-- analysis/           # Core analysis engine
|   |   |-- auth/               # Authentication (Guardian JWT)
|   |   |-- billing/            # Payment providers
|   |   |-- perimeter/          # Security monitoring
|   |   `-- services/           # Core services
|   |-- sparkline_web/          # Phoenix web layer
|   |   |-- controllers/        # API controllers
|   |   |-- live/               # LiveView components
|   |   |-- plugs/              # Request pipeline
|   |   `-- views/              # JSON views
|   `-- mix/tasks/              # Mix tasks
|-- priv/
|   |-- repo/                   # Migrations and seeds
|   `-- static/                 # Static assets
|-- assets/                     # Frontend (TailwindCSS + esbuild)
|-- config/                     # App-specific configs
|-- benchmarks/                 # Performance benchmarks
|-- docs/                       # Documentation
|-- load_tests/                 # Load testing scripts
`-- test/                       # Tests
```text

## Infrastructure

### Core Services
- **Sparkline.Repo**: PostgreSQL database
- **SparklineWeb.Endpoint**: Phoenix endpoint (port 4000)
- **Sparkline.PubSub**: Phoenix PubSub
- **Sparkline.Registry**: Process registry
- **SparklineFinch**: HTTP client for external services

### Background Jobs
- **Oban**: Background job processing
- UsageAggregator: Usage metrics collection
- SubscriptionSync: Subscription state synchronization
- ProductMappingSeeder: Billing product synchronization

### Caching
- **Nebulex**: Distributed cache for risk assessments
- **ETS**: Local caching for performance data

## Configuration

### Environment Variables
```bash
PRISMATIC_MODE          # Runtime mode (hawkeye|sparkline|full)
DATABASE_URL            # PostgreSQL connection
GUARDIAN_SECRET_KEY     # JWT signing key
DODO_API_KEY           # Dodo payments
STRIPE_SECRET_KEY      # Stripe payments
LEMON_SQUEEZY_API_KEY  # LemonSqueezy payments
```text

### Config Files
- `config/config.exs` - Base configuration
- `config/dev.exs` - Development settings
- `config/test.exs` - Test settings
- `config/prod.exs` - Production settings
- `config/runtime.exs` - Runtime configuration
- `config/billing_providers.exs` - Payment provider config

## Development

### Setup
```bash
# From umbrella root
mix deps.get
mix ecto.setup --app sparkline
mix phx.server --app sparkline
```elixir

#
---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing
```bash
# Run all tests
mix test --app sparkline

# Run with coverage
mix test --app sparkline --cover

# Run specific test types
mix test --app sparkline --only unit
mix test --app sparkline --only integration
```text

### Quality
```bash
# Format check
mix format --check-formatted

# Credo analysis
mix credo --app sparkline

# Compile with warnings as errors
mix compile --app sparkline --warnings-as-errors
```elixir

### Benchmarking
```bash
mix benchmark                    # All benchmarks
mix benchmark.api               # API benchmarks
mix benchmark.analysis          # Analysis benchmarks
mix benchmark.db                # Database benchmarks
```

## API Documentation

OpenAPI spec generated at runtime:
- Development: http://localhost:4000/api/swagger
- Production: https://sparkline.fly.dev/api/swagger

## Integration with Prismatic Platform

Sparkline operates as an umbrella app with the following integrations:

### Dependencies (in_umbrella)
- `prismatic` - Main platform coordination

### Shared Services
- Authentication infrastructure
- OSINT data sources
- Agent coordination
- Telemetry and monitoring

### Mode-Aware Startup
The application adapts based on `PRISMATIC_MODE`:
- `hawkeye`: Skipped entirely (not needed)
- `sparkline`: Full startup with all services
- UI Preview: Minimal startup for landing page

## Performance Metrics

### Compilation
- 569 modules
- ~4,071 lines in core modules
- Full umbrella integration

### Runtime
- Sub-second analysis response time
- Concurrent analysis support (configurable)
- Rate limiting per API key

## Roadmap

### Current (MS-52: SPARKLINE NEXT)
- Contract lock implementation
- Enhanced billing features
- API versioning

### Future (Phase 2)
- Module splitting consideration
- Performance optimization
- Extended ML capabilities

## Documentation

- [Original README](README_original.md) - Pre-migration documentation
- [Migration Report](docs/MERGE_GATE_REPORT_FINAL.md) - Migration completion report
- [Tech Debt](TECH_DEBT.md) - Known technical debt items
- [API Spec](priv/static/openapi.json) - OpenAPI specification

## License

Proprietary - Prismatic Platform

---

*Sparkline - Making content intelligence accessible*
*Part of the Prismatic Platform umbrella*

---
---
---
---
---

**[Back to Apps Overview](../README.md)**

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_kernel`](../prismatic_kernel/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AccountLockedResponse`
- `AnalysisCreateRequest`
- `AnalysisCreateResponse`
- `AnalysisErrorResponse`
- `AnalysisHistoryItem`
- `AnalysisHistoryMeta`
- `AnalysisHistoryResponse`
- `AnalysisListResponse`
- `AnalysisResponse`
- `AnalysisResult`
- `AnalysisStatsResponse`
- `AnalysisTraits`
- `AnalyzeRequest`
- `AnalyzeResponse`
- `AssumptionChain`
- `Belief`
- `CancelSubscriptionRequest`
- `ChangePasswordRequest`
- `CheckoutSessionRequest`
- `CheckoutSessionResponse`
- `ComparisonMetrics`
- `ComparisonResult`
- `ConfirmationTokenResponse`
- `CoreAnalysisInput`
- `CoreAnalysisResult`
- `CreditBalanceResponse`
- `CreditError`
- `CreditGrantRequest`
- `CreditGrantResponse`
- `CreditHistoryResponse`
- `CreditPackage`
- `CreditTransaction`
- `DecisionGatesSummary`
- `DeleteAccountRequest`
- `DeleteResponse`
- `DodoWebhookRequest`
- `DualAnalysisErrorResponse`
- `DualAnalysisRequest`
- `DualAnalysisResponse`
- `DualHistoryItem`
- `DualHistoryResponse`
- `EpistemicAnalysis`
- `EpistemicSplit`
- `EpistemicState`
- `ErrorResponse`
- `ForbiddenResponse`
- `ForgotPasswordRequest`
- `HealthCheck`
- `InvoiceData`
- `InvoicesResponse`
- `JwtTokenResponse`
- `ListQueryParams`
- `LoginRequest`
- `LoginResponse`
- `LogoutRequest`
- `LogoutResponse`
- `MessageResponse`
- `Metrics`
- `Mix.Tasks.Api.Version.Check`
- `Mix.Tasks.Billing.SeedProductMappings`
- `Mix.Tasks.Billing.UpdateStagingPackages`
- `Mix.Tasks.Credits.Add`
- `Mix.Tasks.SeedStaging`
- `Mix.Tasks.Sparkline.Contracts.Validate`
- `Mix.Tasks.Sparkline.Openapi.Generate`
- `Mix.Tasks.TestBehavioralV16`
- `Modality`
- `NotFoundResponse`
- `PasswordChangedResponse`
- `PaymentMethodData`
- `PaymentMethodRequest`
- `PaymentMethodsResponse`
- `PaymentRequiredResponse`
- `PlanData`
- `PlansResponse`
- `PlatformIntelligence`
- `PortalSessionRequest`
- `PortalSessionResponse`
- `ProvisionCreatedResponse`
- `ProvisionExistsResponse`
- `ProvisionRequest`
- `PurchaseData`
- `PurchaseRequest`
- `PurchaseResponse`
- `PurchasesResponse`
- `QuotaCheckRequest`
- `QuotaPathParams`
- `QuotaResponse`
- `ReconciliationReportResponse`
- `RefreshRequest`
- `RefreshResponse`
- `RegisterRequest`
- `RegisterResponse`
- `RequestConfirmationRequest`
- `ResetPasswordRequest`
- `ResetTokenResponse`
- `Signal`
- `SimulationResult`
- `Sparkline`
- `Sparkline.AIAD.Facade`
- `Sparkline.Accounts`
- `Sparkline.Accounts.Authentication`
- `Sparkline.Accounts.PostgresUserRepository`
- `Sparkline.Accounts.PostgresWorkspaceRepository`
- `Sparkline.Accounts.User`
- `Sparkline.Accounts.UserRepository`
- `Sparkline.Accounts.Workspace`
- `Sparkline.Accounts.WorkspaceRepository`
- `Sparkline.Analysis`
- `Sparkline.Analysis.AlgorithmicLens`
- `Sparkline.Analysis.AlgorithmicLensThresholds`
- `Sparkline.Analysis.Analysis`
- `Sparkline.Analysis.Analyzer`
- `Sparkline.Analysis.ClaudeIntegration`
- `Sparkline.Analysis.ContentModeClassifier`
- `Sparkline.Analysis.ContentValidator`
- `Sparkline.Analysis.ContractEnforcer`
- `Sparkline.Analysis.CoreContract`
- `Sparkline.Analysis.CoreContractDocs`
- `Sparkline.Analysis.CoreEngine`
- `Sparkline.Analysis.CounterfactualContractFixer`
- `Sparkline.Analysis.CounterfactualSanitizer`
- `Sparkline.Analysis.Decision`
- `Sparkline.Analysis.DecisionBrief`
- `Sparkline.Analysis.DecisionInterpretationV2`
- `Sparkline.Analysis.DecisionInterpreter`
- `Sparkline.Analysis.DecisionLayer`
- `Sparkline.Analysis.DecisionLayerV2`
- `Sparkline.Analysis.DualComparison`
- `Sparkline.Analysis.DualComparisonEngine`
- `Sparkline.Analysis.EmojiInterpreter`
- `Sparkline.Analysis.EngagementConfidence`
- `Sparkline.Analysis.EngagementLabels`
- `Sparkline.Analysis.EpistemicFramework`
- `Sparkline.Analysis.Input`
- `Sparkline.Analysis.InterpretationBridge`
- `Sparkline.Analysis.InterpretationLLM`
- `Sparkline.Analysis.InterpretationLayer`
- `Sparkline.Analysis.InterpretationTemplates`
- `Sparkline.Analysis.LLMJudgeV1`
- `Sparkline.Analysis.LLMTextClassifier`
- `Sparkline.Analysis.MonteCarloEngine`
- `Sparkline.Analysis.NonsenseDetector`
- `Sparkline.Analysis.OutputRewriteLLM`
- `Sparkline.Analysis.PlatformAdapter`
- `Sparkline.Analysis.ResponseFormatter`
- `Sparkline.Analysis.TraitProfileBuilder`
- `Sparkline.Analysis.ValidityGate`
- `Sparkline.Analysis.ValidityGateIntegration`
- `Sparkline.Analysis.ViralityScorer`
- `Sparkline.Analysis.ViralityScorerConfig`
- `Sparkline.Analysis.ViralityScorerV2`
- `Sparkline.Analysis.ViralityScorerVersioned`
- `Sparkline.Analysis.WeakSignalDetector`
- `Sparkline.Api.BreakingChangeDetector`
- `Sparkline.Application`
- `Sparkline.Auth`
- `Sparkline.Auth.ApiKey`
- `Sparkline.Auth.ApiKeyLog`
- `Sparkline.Auth.Guardian`
- `Sparkline.Auth.RateLimiter`
- `Sparkline.Auth.RevokedRefreshToken`
- `Sparkline.Auth.TechnicalRejectRateLimiter`
- `Sparkline.Auth.User`
- `Sparkline.Auth.UserToken`
- `Sparkline.Benchmarks.GoldenContractBenchmark`
- `Sparkline.Billing`
- `Sparkline.Billing.AIADContracts`
- `Sparkline.Billing.BillingAudit`
- `Sparkline.Billing.CreditLedger`
- `Sparkline.Billing.CreditLedgerRepository`
- `Sparkline.Billing.InsufficientCreditsError`
- `Sparkline.Billing.Invoice`
- `Sparkline.Billing.LedgerIntegration`
- `Sparkline.Billing.PaymentIntent`
- `Sparkline.Billing.PaymentMethod`
- `Sparkline.Billing.Plan`
- `Sparkline.Billing.ProductMappingSeeder`
- `Sparkline.Billing.ProductMappingSeederWorker`
- `Sparkline.Billing.Provider`
- `Sparkline.Billing.ProviderManager`
- `Sparkline.Billing.ProviderProductMapping`
- `Sparkline.Billing.Providers.Dodo`
- `Sparkline.Billing.Providers.Dodo.ProductMapping`
- `Sparkline.Billing.Providers.Dodo.WebhookVerification`
- `Sparkline.Billing.Providers.DodoClient`
- `Sparkline.Billing.Providers.LemonSqueezy`
- `Sparkline.Billing.Providers.Stripe`
- `Sparkline.Billing.QuotaExceededError`
- `Sparkline.Billing.Schemas.CreditTransaction`
- `Sparkline.Billing.StartupValidator`
- `Sparkline.Billing.Subscription`
- `Sparkline.Billing.SubscriptionRepository`
- `Sparkline.Billing.Telemetry.PaymentMetrics`
- `Sparkline.Billing.UsageAccounting`
- `Sparkline.Billing.UsageEvent`
- `Sparkline.Billing.WelcomeCredits`
- `Sparkline.BillingDomain`
- `Sparkline.BusinessMetrics`
- `Sparkline.Contracts.SchemaValidator`
- `Sparkline.Core.AudienceResonance`
- `Sparkline.Core.CounterfactualEngine`
- `Sparkline.Core.CounterfactualPsychological`
- `Sparkline.Core.DistributionSimulator`
- `Sparkline.Core.EpistemicConfidence`
- `Sparkline.Core.EpistemicSafety`
- `Sparkline.Core.Orchestrator`
- `Sparkline.Core.PlatformGates`
- `Sparkline.Core.PlatformLimits`
- `Sparkline.Core.ResponseFormatter`
- `Sparkline.Decision.EmotionFirstPolicy`
- `Sparkline.Email.PurchaseConfirmation`
- `Sparkline.Email.StagingWrapper`
- `Sparkline.Examples.DecisionLayerUsage`
- `Sparkline.FeatureFlags`
- `Sparkline.HealthCheck`
- `Sparkline.HealthMonitor`
- `Sparkline.Image.CloudinaryGateway`
- `Sparkline.Image.CloudinaryUploader`
- `Sparkline.Image.Ingestor`
- `Sparkline.Image.Security`
- `Sparkline.Intelligence.CrossPlatformStrategy`
- `Sparkline.Intelligence.PlatformIntelligence`
- `Sparkline.Intelligence.PlatformOptimizer`
- `Sparkline.Jobs.SubscriptionSync`
- `Sparkline.Jobs.UsageAggregator`
- `Sparkline.Mailer`
- `Sparkline.Perimeter.Compliance.GapAnalyzer`
- `Sparkline.Perimeter.Compliance.ZKBMapper`
- `Sparkline.Perimeter.DefaultRiskProvider`
- `Sparkline.Perimeter.Evidence`
- `Sparkline.Perimeter.Evidence.Types`
- `Sparkline.Perimeter.ExternalRiskProvider`
- `Sparkline.Perimeter.Monitoring.AlertingEngine`
- `Sparkline.Perimeter.Monitoring.ChangeDetector`
- `Sparkline.Perimeter.Monitoring.ContinuousMonitor`
- `Sparkline.Perimeter.Monitoring.Jobs.AlertProcessorJob`
- `Sparkline.Perimeter.Monitoring.Jobs.ConfigSyncJob`
- `Sparkline.Perimeter.Monitoring.Jobs.PerimeterScanJob`
- `Sparkline.Perimeter.Monitoring.Performance.Benchmark`
- `Sparkline.Perimeter.Monitoring.Performance.BloomFilter`
- `Sparkline.Perimeter.Monitoring.Performance.ChangeCache`
- `Sparkline.Perimeter.Monitoring.Performance.ChangeDetector`
- `Sparkline.Perimeter.Monitoring.Performance.DiffEngine`
- `Sparkline.Perimeter.Monitoring.Performance.MerkleTree`
- `Sparkline.Perimeter.Monitoring.Supervisor`
- `Sparkline.Perimeter.Risk.AssessmentJob`
- `Sparkline.Perimeter.Risk.Benchmark`
- `Sparkline.Perimeter.Risk.CircuitBreaker`
- `Sparkline.Perimeter.Risk.EvidenceCache`
- `Sparkline.Perimeter.Risk.Performance`
- `Sparkline.Perimeter.Risk.PoolManager`
- `Sparkline.Perimeter.Risk.UnifiedScorer`
- `Sparkline.Perimeter.Risk.Worker`
- `Sparkline.Perimeter.Risk.WorkerPool`
- `Sparkline.Perimeter.RiskAssessment`
- `Sparkline.Perimeter.RiskCache`
- `Sparkline.Perimeter.RiskMetric`
- `Sparkline.Perimeter.UnifiedScorer`
- `Sparkline.PlatformIntelligence.Builder`
- `Sparkline.Quality.CoherenceValidator`
- `Sparkline.Release`
- `Sparkline.Repo`
- `Sparkline.Services.HealthCheck`
- `Sparkline.Services.Telemetry`
- `Sparkline.Telemetry.VisionReporter`
- `Sparkline.Util.Coerce`
- `Sparkline.Utils.StringSanitizer`
- `Sparkline.Vision.Algorithmic.Lens`
- `Sparkline.Vision.AnalysisResult`
- `Sparkline.Vision.Analyzer`
- `Sparkline.Vision.ConsoleHelper`
- `Sparkline.Vision.Debug`
- `Sparkline.Vision.FeatureFlags`
- `Sparkline.Vision.ImageFetcher`
- `Sparkline.Vision.ImagePreflight`
- `Sparkline.Vision.Integration.ConfidenceFusion`
- `Sparkline.Vision.Limits`
- `Sparkline.Vision.Perception`
- `Sparkline.Vision.PerceptionResult`
- `Sparkline.Vision.ProviderEnforcement`
- `Sparkline.Vision.ProviderResolver`
- `Sparkline.Vision.Providers.Anthropic`
- `Sparkline.Vision.Providers.Mock`
- `Sparkline.Vision.Providers.OpenAI`
- `Sparkline.Vision.Providers.Tesseract`
- `Sparkline.Vision.RejectionReason`
- `Sparkline.Vision.Safety.HallucinationGuard`
- `Sparkline.Vision.Safety.TruthLauncher`
- `Sparkline.Vision.Safety.TruthLaundering`
- `Sparkline.WebhookEvent`
- `Sparkline.Workspace`
- `Sparkline.Workspace.Membership`
- `Sparkline.Workspace.Workspace`
- `SparklineWeb`
- `SparklineWeb.Admin.PaymentMonitoringLive`
- `SparklineWeb.Api.V1.AnalysisController`
- `SparklineWeb.Api.V1.AnalysisHistoryController`
- `SparklineWeb.Api.V1.AnalysisJSON`
- `SparklineWeb.Api.V1.AnalysisView`
- `SparklineWeb.Api.V1.ApiKeyController`
- `SparklineWeb.Api.V1.ApiKeyJSON`
- `SparklineWeb.Api.V1.AuthController`
- `SparklineWeb.Api.V1.AuthHTML`
- `SparklineWeb.Api.V1.AuthJSON`
- `SparklineWeb.Api.V1.BillingController`
- `SparklineWeb.Api.V1.BillingJSON`
- `SparklineWeb.Api.V1.BillingView`
- `SparklineWeb.Api.V1.CreditsController`
- `SparklineWeb.Api.V1.Dev.BillingSandboxController`
- `SparklineWeb.Api.V1.Dev.CreditsController`
- `SparklineWeb.Api.V1.DevController`
- `SparklineWeb.Api.V1.DodoTestController`
- `SparklineWeb.Api.V1.SparklineApiKeyController`
- `SparklineWeb.Api.V1.SparklineApiKeyJSON`
- `SparklineWeb.Api.V1.StagingMintController`
- `SparklineWeb.Api.V1.UserController`
- `SparklineWeb.Api.V1.UserJSON`
- `SparklineWeb.Api.V1.WorkspaceController`
- `SparklineWeb.Api.V1.WorkspaceJSON`
- `SparklineWeb.Api.V1.WorkspaceMemberController`
- `SparklineWeb.ApiServer`
- `SparklineWeb.ApiSpec`
- `SparklineWeb.App.BusinessDashboardLive`
- `SparklineWeb.App.HomeLiveSimple`
- `SparklineWeb.App.SettingsLive`
- `SparklineWeb.App.SubscriptionLive`
- `SparklineWeb.App.UsageLive`
- `SparklineWeb.AppAnalyzeController`
- `SparklineWeb.AppHomeController`
- `SparklineWeb.AppHomeHTML`
- `SparklineWeb.Auth.LogInLive`
- `SparklineWeb.Auth.SignUpLive`
- `SparklineWeb.AuthErrorHandler`
- `SparklineWeb.ChangesetJSON`
- `SparklineWeb.Components.VisionResults`
- `SparklineWeb.CoreComponents`
- `SparklineWeb.DevSparklineConsoleController`
- `SparklineWeb.DevSparklineConsoleHTML`
- `SparklineWeb.DevUIController`
- `SparklineWeb.DevUIHTML`
- `SparklineWeb.EmailTestController`
- `SparklineWeb.Endpoint`
- `SparklineWeb.ErrorHTML`
- `SparklineWeb.ErrorJSON`
- `SparklineWeb.FallbackController`
- `SparklineWeb.Gettext`
- `SparklineWeb.Guards.DevEndpointGuard`
- `SparklineWeb.HealthController`
- `SparklineWeb.JsonUtils`
- `SparklineWeb.LandingLive`
- `SparklineWeb.Layouts`
- `SparklineWeb.OpenApiHelpers`
- `SparklineWeb.PageController`
- `SparklineWeb.PageHTML`
- `SparklineWeb.PerimeterLive.AlertManager`
- `SparklineWeb.PerimeterLive.ChangeAnalysis`
- `SparklineWeb.PerimeterLive.MonitoringDashboard`
- `SparklineWeb.PerimeterLive.RiskScorecard`
- `SparklineWeb.PerimeterTestController`
- `SparklineWeb.Plugs.ApiAuth`
- `SparklineWeb.Plugs.AuditLogger`
- `SparklineWeb.Plugs.CORS`
- `SparklineWeb.Plugs.CacheBodyReader`
- `SparklineWeb.Plugs.CaptureRawBody`
- `SparklineWeb.Plugs.DynamicApiSpec`
- `SparklineWeb.Plugs.JWTContractGuard`
- `SparklineWeb.Plugs.JwtAuth`
- `SparklineWeb.Plugs.JwtAuthWithCORS`
- `SparklineWeb.Plugs.LoadWorkspace`
- `SparklineWeb.Plugs.LoadWorkspaceWithCORS`
- `SparklineWeb.Plugs.QuotaEnforcer`
- `SparklineWeb.Plugs.RateLimiterPlug`
- `SparklineWeb.Plugs.ReleaseHeaders`
- `SparklineWeb.Plugs.RequestValidator`
- `SparklineWeb.Plugs.SafeParsers`
- `SparklineWeb.Plugs.StagingTestAuth`
- `SparklineWeb.Plugs.SwaggerAuthInjector`
- `SparklineWeb.Plugs.SwaggerBasicAuth`
- `SparklineWeb.Presenters.AnalysisResultPresenter`
- `SparklineWeb.PrismaticComponents`
- `SparklineWeb.RemoteIP`
- `SparklineWeb.Router`
- `SparklineWeb.Schemas.AnalysisApi`
- `SparklineWeb.Schemas.Api.V1.AnalysisHistory`
- `SparklineWeb.Schemas.AuthApi`
- `SparklineWeb.Schemas.BillingApi`
- `SparklineWeb.Schemas.Common`
- `SparklineWeb.Schemas.CreditApi`
- `SparklineWeb.Schemas.Dev`
- `SparklineWeb.Schemas.DevApi`
- `SparklineWeb.Schemas.DualAnalysisApi`
- `SparklineWeb.Schemas.EmailTestApi`
- `SparklineWeb.Schemas.SparklineAnalyzeApi`
- `SparklineWeb.Schemas.SparklineApiKey`
- `SparklineWeb.Schemas.UserApi`
- `SparklineWeb.SparklineAnalyzeController`
- `SparklineWeb.StagingDebugController`
- `SparklineWeb.SwaggerUIController`
- `SparklineWeb.Telemetry`
- `SparklineWeb.TestAppController`
- `SparklineWeb.UIAppController`
- `SparklineWeb.UIAppHTML`
- `SparklineWeb.UIMapper`
- `SparklineWeb.UserAuth`
- `SparklineWeb.UserSessionController`
- `SparklineWeb.VersionController`
- `SparklineWeb.VisionDemoLive`
- `SparklineWeb.VisionUploadLive`
- `SparklineWeb.WebhookController`
- `State`
- `SubscriptionData`
- `SubscriptionResponse`
- `TestEmailRequest`
- `TestEmailResponse`
- `TokenData`
- `TraitAnalysis`
- `UnauthorizedResponse`
- `UpdateProfileRequest`
- `UpdateProfileResponse`
- `UpdateSubscriptionRequest`
- `UsageQueryParams`
- `UsageResponse`
- `UserData`
- `UserDataDetailed`
- `UserDetails`
- `UserListResponse`
- `UserProfileResponse`
- `UserResponse`
- `ValidationErrorResponse`
- `VisionAnalysis`
- `WebhookRequest`
- `WebhookResponse`
- `WorkspaceData`
- `WorkspaceWithRole`
<!-- /RDME:MODULE-INDEX -->
