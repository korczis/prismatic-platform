# End-to-End Route Testing Task List

**Generated**: 2025-12-09
**Total Tasks**: 380+ (One task per route)
**Source**: `apps/prismatic_web/lib/prismatic_web/router.ex`
**Test Type**: End-to-End (E2E) Tests using Wallaby
**Status**: ✅ MAJOR PROGRESS (123 tests implemented)

---

## Testing Strategy

### Test Framework
- **Primary**: Wallaby (browser automation)
- **Secondary**: Phoenix.LiveViewTest (LiveView testing)
- **Authentication**: Session-based with test fixtures
- **Data Setup**: Test factories and fixtures

### Test Categories
- ✅ **Public Routes** (no auth required)
- ⚠️ **Authenticated Routes** (user session required)
- 🔒 **Admin Routes** (admin role required)
- 🔑 **API Routes** (API key/token required)
- 📞 **Webhook Routes** (signature verification)

### Test Approach per Route Type
- **LiveView Routes**: Mount test + basic interaction
- **Controller Routes**: HTTP response validation
- **API Routes**: JSON response validation
- **Webhook Routes**: Payload handling validation

---

## ✅ IMPLEMENTATION PROGRESS

### Status Summary (2025-12-09)
- **✅ Total Tests Implemented**: 123 tests/features
- **✅ File Size**: 959 lines
- **✅ File Location**: `test/prismatic_web/e2e/router_e2e_test.exs`
- **📊 Progress**: ~32% of 380+ routes covered

### ✅ Completed Categories (123 tests)
1. **✅ Public Landing Pages** (11 tests) - Tasks 1-11
2. **✅ Public OSINT Demo** (3 tests) - Tasks 12-14
3. **✅ Authentication Routes** (4 tests) - Tasks 15-18
4. **✅ Health & Monitoring** (3 tests) - Tasks 19-21
5. **✅ Additional Public Routes** (4 tests) - Tasks 22-25
6. **✅ Authenticated LiveView Routes** (26 tests) - Tasks 26-51
7. **✅ Blackboard Routes** (7 tests) - Tasks 52-58
8. **✅ LLM & Prompt Routes** (10 tests) - Tasks 59-68
9. **✅ System & Adapter Routes** (9 tests) - Tasks 69-77
10. **✅ Investigation Routes** (4 tests) - Tasks 78-81
11. **✅ Admin Routes** (10 tests) - Tasks 82-91
12. **✅ API Health Routes** (5 tests) - Tasks 92-96
13. **✅ API POST Routes** (7 tests) - Tasks 97-103
14. **✅ Webhook Routes** (1 test) - Tasks 104
15. **✅ Additional Investigation/Kernel Routes** (15 tests) - Tasks 105-119
16. **✅ Workflow Routes** (4 tests) - Tasks 120-123

### 🔧 Test Framework Features Implemented
- ✅ **Wallaby Browser Automation** - Feature tests for LiveView routes
- ✅ **Phoenix ConnCase** - API endpoint testing
- ✅ **Authentication Helpers** - User and admin authentication flows
- ✅ **Multiple Test Types**:
  - `feature` tests for browser automation (LiveView routes)
  - `test` functions for API endpoints (JSON responses)
- ✅ **Route Categories Coverage**:
  - Public routes (no auth)
  - Authenticated routes (user session)
  - Admin routes (admin role required)
  - API routes (API key authentication)
  - Webhook routes (signature verification)

### 🚧 Remaining Work (257+ routes)
- **LiveView Routes**: ~100+ additional authenticated routes
- **API Routes**: ~80+ REST endpoints
- **Admin Routes**: ~20+ admin-specific routes
- **MCP Routes**: ~30+ Model Context Protocol routes
- **CER Routes**: ~15+ Czech Entity Registry routes
- **Webhook Routes**: ~10+ webhook endpoints

### 📋 Implementation Quality
- **✅ Syntax Valid**: File compiles successfully
- **✅ Pattern Consistency**: Consistent test structure across all tests
- **✅ Authentication**: Both user and admin auth patterns
- **✅ Route Coverage**: Major route categories systematically covered
- **✅ Documentation**: Well-organized with clear section headers
- **✅ Extensibility**: Framework ready for additional route testing

---

## Task List by Pipeline

### 1. PUBLIC LANDING PAGES (`:browser` pipeline) - 11 tasks

#### Landing Live Session
- [ ] **TASK-001**: Test `GET /` - HomeLive index page loads with Prismatic branding
- [ ] **TASK-002**: Test `GET /catch` - CatchLive index page renders without errors
- [ ] **TASK-003**: Test `GET /contact` - ContactLive index shows contact form
- [ ] **TASK-004**: Test `GET /landing-enhanced` - LandingLiveEnhanced shows Alpine-Mycelial Framework
- [ ] **TASK-005**: Test `GET /osint-dossier` - OsintDossierLive product landing page
- [ ] **TASK-006**: Test `GET /corporate-dd` - CorporateDdLive for PE firms and M&A
- [ ] **TASK-007**: Test `GET /hr-screening` - HrScreeningLive for HR departments

#### Default Live Session
- [ ] **TASK-008**: Test `GET /app` - InvestigationDashboardLive loads with sidebar
- [ ] **TASK-009**: Test `GET /revenue-dashboard` - RevenueDashboardLive shows metrics

#### CER Public Live Session
- [ ] **TASK-010**: Test `GET /cer` - CerDashboardLive public demo interface

#### Other Public Routes
- [ ] **TASK-011**: Test `GET /investigate` - GoldenPathInvestigationLive customer flow
- [ ] **TASK-012**: Test `POST /investigate/export/pdf` - GoldenPathExportController PDF generation
- [ ] **TASK-013**: Test `GET /_todo/not-implemented` - NotImplementedLive placeholder

---

### 2. PUBLIC OSINT DEMO (`:secure_browser` pipeline) - 3 tasks

- [ ] **TASK-014**: Test `GET /osint/public/email` - PublicEmailInvestigationLive index
- [ ] **TASK-015**: Test `GET /osint/public/email/:email` - Email investigation with parameter
- [ ] **TASK-016**: Test `GET /osint/demo` - PublicDemoLive OSINT showcase

---

### 3. AUTHENTICATION ROUTES (`:secure_browser` pipeline) - 10 tasks

- [ ] **TASK-017**: Test `GET /users/register` - RegisterLive shows registration form
- [ ] **TASK-018**: Test `GET /users/log_in` - LoginLive shows login form
- [ ] **TASK-019**: Test `POST /users/log_in` - AuthController processes login form
- [ ] **TASK-020**: Test `GET /login` - LoginLive backward compatibility route
- [ ] **TASK-021**: Test `DELETE /logout` - AuthController logout functionality
- [ ] **TASK-022**: Test `GET /auth/mfa/verify` - MfaVerifyLive shows MFA form
- [ ] **TASK-023**: Test `GET /auth/mfa/complete` - AuthController MFA completion
- [ ] **TASK-024**: Test `GET /health` - ApiController health check JSON response
- [ ] **TASK-025**: Test `GET /health.json` - HealthController health status
- [ ] **TASK-026**: Test `GET /metrics` - MetricsController Prometheus metrics

---

### 4. MONITORING ROUTES (`:secure_authenticated_browser` pipeline) - 2 tasks

- [ ] **TASK-027**: Test `GET /monitoring/dashboard` - RouteDashboardLive monitoring interface
- [ ] **TASK-028**: Test `GET /monitoring/performance` - PerformanceDashboardLive metrics

---

### 5. AUTHENTICATED BROWSER ROUTES (`:secure_authenticated_browser` pipeline) - 180+ tasks

#### Observability & Telemetry
- [ ] **TASK-029**: Test `GET /observability` - ObservabilityLive main dashboard
- [ ] **TASK-030**: Test `GET /telemetry/dashboard` - TelemetryDashboardLive metrics
- [ ] **TASK-031**: Test `GET /telemetry/metrics` - TelemetryMetricsLive detailed metrics

#### Mycelial System
- [ ] **TASK-032**: Test `GET /mycelial/dashboard` - MycelialDashboardLive orchestrator monitoring
- [ ] **TASK-033**: Test `GET /mycelial/network` - MycelialNetworkLive network visualization
- [ ] **TASK-034**: Test `GET /mycelial/bridge` - MycelialBridgeDashboardLive cross-editor sync

#### Orchestrator & Queue
- [ ] **TASK-035**: Test `GET /orchestrator/dashboard` - OrchestratorDashboardLive BRAVO SQUAD
- [ ] **TASK-036**: Test `GET /queue/dashboard` - PromptQueueDashboardLive queue management

#### Documentation & Health
- [ ] **TASK-037**: Test `GET /docs/health` - Docs.HealthLive documentation health
- [ ] **TASK-038**: Test `GET /system-health-panel` - SystemHealthPanelLive system status
- [ ] **TASK-039**: Test `GET /health-dashboard` - HealthLive comprehensive health

#### Dashboard & Legacy
- [ ] **TASK-040**: Test `GET /old-landing` - LandingLive legacy interface
- [ ] **TASK-041**: Test `GET /singularity` - SingularityLive special interface
- [ ] **TASK-042**: Test `GET /dashboard` - DashboardLive main dashboard
- [ ] **TASK-043**: Test `GET /intelligence` - IntelligenceDashboardLive real-time intel
- [ ] **TASK-044**: Test `GET /investigation-pipeline` - InvestigationPipelineLive ARCHER SUPREME

#### Analytics Suite
- [ ] **TASK-045**: Test `GET /analytics/dashboard` - AnalyticsDashboardLive STEROID 5 ML
- [ ] **TASK-046**: Test `GET /analytics/golden-path` - GoldenPathAnalyticsLive business intel
- [ ] **TASK-047**: Test `GET /analytics/operations` - AnalyticsLive operations metrics
- [ ] **TASK-048**: Test `GET /analytics/latency` - AnalyticsLive latency distribution
- [ ] **TASK-049**: Test `GET /analytics/ml` - AnalyticsLive machine learning
- [ ] **TASK-050**: Test `GET /analytics/datascience` - AnalyticsLive data science
- [ ] **TASK-051**: Test `GET /analytics/predictive` - AnalyticsLive predictive analytics
- [ ] **TASK-052**: Test `GET /analytics/bi` - AnalyticsLive business intelligence

#### CER & Customer Management
- [ ] **TASK-053**: Test `GET /cer/dashboard` - CerDashboardLive Critical Entity Resilience
- [ ] **TASK-054**: Test `GET /customer-discovery` - CustomerDiscoveryLive beta launch

#### Billing & Pricing
- [ ] **TASK-055**: Test `GET /billing` - Billing.DashboardLive subscription management
- [ ] **TASK-056**: Test `GET /billing/analytics` - Billing.AnalyticsLive billing metrics
- [ ] **TASK-057**: Test `GET /billing/success` - Billing.SuccessLive payment success
- [ ] **TASK-058**: Test `GET /pricing` - Billing.PricingLive pricing plans

#### Voice & Chat
- [ ] **TASK-059**: Test `GET /voice-test` - VoiceTestLive voice I/O testing
- [ ] **TASK-060**: Test `GET /chat` - LlmIrcDemoLive interactive chat demo

#### Demo Suite
- [ ] **TASK-061**: Test `GET /demo-run` - DemoRunLive 90-second time-to-value demo
- [ ] **TASK-062**: Test `GET /demo/end-to-end` - Demo.EndToEndStreamingLive LLM streaming

#### Blackboard System
- [ ] **TASK-063**: Test `GET /blackboard` - BlackboardLive main interface
- [ ] **TASK-064**: Test `GET /blackboard/frames` - BlackboardFramesLive frame management
- [ ] **TASK-065**: Test `GET /blackboard/docs` - BlackboardDocsLive documentation
- [ ] **TASK-066**: Test `GET /blackboard/knowledge_sources` - BlackboardLive knowledge sources
- [ ] **TASK-067**: Test `GET /blackboard/activations` - BlackboardLive activations
- [ ] **TASK-068**: Test `GET /blackboard/performance` - BlackboardLive performance metrics
- [ ] **TASK-069**: Test `GET /blackboard/playground` - BlackboardLive playground
- [ ] **TASK-070**: Test `GET /blackboard/:tab` - BlackboardLive dynamic tabs

#### Knowledge & Search
- [ ] **TASK-071**: Test `GET /knowledge/search` - KnowledgeSearchLive DuckDB search

#### LLM Management Suite (13 tasks)
- [ ] **TASK-072**: Test `GET /llm` - LlmPromptLibraryLive main interface
- [ ] **TASK-073**: Test `GET /llm/dashboard` - LLM.DashboardLive LLM overview
- [ ] **TASK-074**: Test `GET /llm/models` - LLM.ModelSelectorLive model selection
- [ ] **TASK-075**: Test `GET /llm/control` - LLM.RoutingControlLive routing control
- [ ] **TASK-076**: Test `GET /llm/prompts` - LlmPromptLibraryLive prompt management
- [ ] **TASK-077**: Test `GET /llm/manager` - PromptManagerLive prompt manager
- [ ] **TASK-078**: Test `GET /llm/manager/:id` - PromptManagerLive specific prompt
- [ ] **TASK-079**: Test `GET /llm/hub` - LlmHubLive LLM hub interface
- [ ] **TASK-080**: Test `GET /llm/society/:society_id` - LlmHubLive society view
- [ ] **TASK-081**: Test `GET /llm/agent/:agent_id` - LlmHubLive agent view
- [ ] **TASK-082**: Test `GET /llm/conversation/:conversation_id` - LlmHubLive conversation
- [ ] **TASK-083**: Test `GET /prompt-ide` - PromptIdeLiveSimple interactive IDE
- [ ] **TASK-084**: Test `GET /prompts` - PromptLibraryLive library interface
- [ ] **TASK-085**: Test `GET /prompts/new` - PromptEditorLive new prompt
- [ ] **TASK-086**: Test `GET /prompts/:id` - PromptEditorLive show prompt
- [ ] **TASK-087**: Test `GET /prompts/:id/edit` - PromptEditorLive edit prompt

#### IDE Suite
- [ ] **TASK-088**: Test `GET /ide` - IdeLive Smalltalk-like workspace
- [ ] **TASK-089**: Test `GET /ide/:pane` - IdeLive pane view
- [ ] **TASK-090**: Test `GET /ide-revamped` - IdeLiveRevamped production Flowbite IDE

#### Adapters Management (14 tasks)
- [ ] **TASK-091**: Test `GET /adapters` - AdapterLive main interface
- [ ] **TASK-092**: Test `GET /adapters/new` - AdapterCreationLive new adapter
- [ ] **TASK-093**: Test `GET /adapters/status` - AdapterLive status overview
- [ ] **TASK-094**: Test `GET /adapters/health` - AdapterLive health monitoring
- [ ] **TASK-095**: Test `GET /adapters/test` - AdapterLive connection testing
- [ ] **TASK-096**: Test `GET /adapters/deploy` - AdapterLive deployment
- [ ] **TASK-097**: Test `GET /adapters/ets` - AdapterLive ETS adapter
- [ ] **TASK-098**: Test `GET /adapters/postgresql` - AdapterLive PostgreSQL adapter
- [ ] **TASK-099**: Test `GET /adapters/meilisearch` - AdapterLive Meilisearch adapter
- [ ] **TASK-100**: Test `GET /adapters/kuzudb` - AdapterLive KuzuDB adapter
- [ ] **TASK-101**: Test `GET /adapters/redis` - AdapterLive Redis adapter
- [ ] **TASK-102**: Test `GET /adapters/:id` - AdapterLive show adapter
- [ ] **TASK-103**: Test `GET /adapters/:id/edit` - AdapterLive edit adapter
- [ ] **TASK-104**: Test `GET /migrations` - MigrationLive migration management
- [ ] **TASK-105**: Test `GET /migrations/:id` - MigrationLive migration detail

#### Collaboration & Sessions
- [ ] **TASK-106**: Test `GET /sessions/:session_id/collaborate` - SessionCollaborationLive multi-user
- [ ] **TASK-107**: Test `GET /flowbite-ai` - FlowbiteLive Flowbite AI integration

#### System Health & Monitoring
- [ ] **TASK-108**: Test `GET /system/cpu` - SystemHealthLive CPU monitoring
- [ ] **TASK-109**: Test `GET /system/memory` - SystemHealthLive memory monitoring
- [ ] **TASK-110**: Test `GET /system/storage` - SystemHealthLive storage monitoring
- [ ] **TASK-111**: Test `GET /system/chaos` - ChaosDashboardLive chaos engineering
- [ ] **TASK-112**: Test `GET /system/health` - System.HealthLive comprehensive health
- [ ] **TASK-113**: Test `GET /system/command-center` - SystemCommandCenterLive ops center
- [ ] **TASK-114**: Test `GET /system/mirror` - SystemMirrorLive system introspection

#### Development Tools
- [ ] **TASK-115**: Test `GET /adrs/run` - Adrs.RunLive ADR runner

#### Kernel Management Suite (17 tasks)
- [ ] **TASK-116**: Test `GET /kernel` - KernelOverviewLive kernel overview
- [ ] **TASK-117**: Test `GET /kernel/overview` - KernelOverviewLive overview
- [ ] **TASK-118**: Test `GET /kernel/blackboard` - KernelBlackboardLive kernel blackboard
- [ ] **TASK-119**: Test `GET /kernel/agents` - KernelAgentsLive agents management
- [ ] **TASK-120**: Test `GET /kernel/llm` - KernelLlmLive LLM management
- [ ] **TASK-121**: Test `GET /kernel/llm/comparison` - LlmComparisonLive model comparison
- [ ] **TASK-122**: Test `GET /kernel/llm/:backend` - KernelLlmDetailLive backend detail
- [ ] **TASK-123**: Test `GET /kernel/system` - KernelSystemLive system management
- [ ] **TASK-124**: Test `GET /kernel/routes` - RoutesDiagnosticsLive BEAM introspection
- [ ] **TASK-125**: Test `GET /kernel/operations` - KernelOperationsLive operations
- [ ] **TASK-126**: Test `GET /kernel/operations/:id` - KernelOperationsLive operation detail
- [ ] **TASK-127**: Test `GET /kernel/diagnostics` - KernelDiagnosticsLive diagnostics
- [ ] **TASK-128**: Test `GET /kernel/diagnostics/:id` - KernelDiagnosticsLive diagnostic detail
- [ ] **TASK-129**: Test `GET /kernel/adr` - KernelAdrLive ADR management
- [ ] **TASK-130**: Test `GET /kernel/adr/:id` - KernelAdrLive ADR detail
- [ ] **TASK-131**: Test `GET /kernel/settings` - KernelSettingsLive settings
- [ ] **TASK-132**: Test `GET /kernel/ai-platform` - KernelAiPlatformLive AI platform
- [ ] **TASK-133**: Test `GET /kernel/ai-platform/:tab` - KernelAiPlatformLive platform tabs

#### Biological Systems
- [ ] **TASK-134**: Test `GET /biological-systems` - BiologicalSystemsLive bio systems

#### Investigation Platform Suite (25+ tasks)
- [ ] **TASK-135**: Test `GET /investigations` - InvestigationLive main interface
- [ ] **TASK-136**: Test `GET /investigations/:investigation_id` - InvestigationLive detail
- [ ] **TASK-137**: Test `GET /investigations/cases` - Investigation.CasesLive cases
- [ ] **TASK-138**: Test `GET /investigations/cases/:id` - Investigation.CaseDetailLive case detail
- [ ] **TASK-139**: Test `GET /investigations/cases/:case_id/workflow` - InvestigationCaseDetailLive workflow
- [ ] **TASK-140**: Test `GET /investigations/cases/:case_id/sources` - InvestigationCaseDetailLive sources
- [ ] **TASK-141**: Test `GET /investigations/cases/:case_id/graph` - InvestigationCaseDetailLive graph
- [ ] **TASK-142**: Test `GET /investigations/cases/:case_id/evidence` - InvestigationCaseDetailLive evidence
- [ ] **TASK-143**: Test `GET /investigations/cases/:case_id/legal` - InvestigationCaseDetailLive legal
- [ ] **TASK-144**: Test `GET /investigations/console` - InvestigationConsoleLive OSINT console
- [ ] **TASK-145**: Test `GET /investigations/console/:case_id` - InvestigationConsoleLive case console
- [ ] **TASK-146**: Test `GET /investigations/runs` - RunOrchestratorLive run orchestrator
- [ ] **TASK-147**: Test `GET /investigations/runs/:id` - RunProgressLive run progress
- [ ] **TASK-148**: Test `GET /investigations/reports/:id` - Investigation.ReportDetailLive report
- [ ] **TASK-149**: Test `GET /investigations/:run_id/progress` - InvestigationProgressLive progress
- [ ] **TASK-150**: Test `GET /investigations/sources/templates` - SourceTemplateLibraryLive templates
- [ ] **TASK-151**: Test `GET /investigations/sources/templates/:template_id` - SourceTemplateDetailLive template
- [ ] **TASK-152**: Test `GET /investigations/export/case/:id` - InvestigationExportController case export
- [ ] **TASK-153**: Test `GET /investigations/export/report/:id` - InvestigationExportController report export

#### Workflows & Orchestration
- [ ] **TASK-154**: Test `GET /workflows/monitor` - WorkflowMonitorLive monitoring
- [ ] **TASK-155**: Test `GET /workflows/:session_id/monitor` - WorkflowMonitorLive session monitor
- [ ] **TASK-156**: Test `GET /orchestration/:session_id` - OrchestrationSessionLive session

#### MCP Dashboard Suite (11 tasks)
- [ ] **TASK-157**: Test `GET /mcp` - McpLive main MCP interface
- [ ] **TASK-158**: Test `GET /mcp/live-coordinator` - Mcp.LiveCoordinatorLive coordinator
- [ ] **TASK-159**: Test `GET /mcp/monitoring` - MCPMonitoringLive monitoring
- [ ] **TASK-160**: Test `GET /mcp/servers` - Mcp.ServersLive servers management
- [ ] **TASK-161**: Test `GET /mcp/servers/:id` - Mcp.ServerDetailLive server detail
- [ ] **TASK-162**: Test `GET /mcp/tools` - Mcp.ToolsLive tools management
- [ ] **TASK-163**: Test `GET /mcp/runs` - Mcp.RunsLive runs
- [ ] **TASK-164**: Test `GET /mcp/events` - Mcp.EventsLive events
- [ ] **TASK-165**: Test `GET /mcp/blackboard` - Mcp.BlackboardLive blackboard
- [ ] **TASK-166**: Test `GET /mcp/health` - Mcp.HealthLive health monitoring
- [ ] **TASK-167**: Test `GET /mcp/config` - Mcp.ConfigLive configuration

#### Cognition Management
- [ ] **TASK-168**: Test `GET /cognition` - CognitionDashboardLive main dashboard
- [ ] **TASK-169**: Test `GET /cognition/traits` - CognitionTraitsLive traits management
- [ ] **TASK-170**: Test `GET /cognition/modalities` - CognitionModalitiesLive modalities
- [ ] **TASK-171**: Test `GET /cognition/entities/:entity_type/:entity_id` - CognitionEntityLive entity

#### Specialized Systems
- [ ] **TASK-172**: Test `GET /prolog` - PrologLive SLD resolution interface
- [ ] **TASK-173**: Test `GET /validation` - ValidationOrchestratorLive tri-modal validation
- [ ] **TASK-174**: Test `GET /validation/sessions` - ValidationSessionsLive sessions
- [ ] **TASK-175**: Test `GET /validation/sessions/:id` - ValidationSessionLive session detail

---

### 6. OSINT ROUTES SUITE (`:secure_authenticated_browser` pipeline) - 50+ tasks

#### OSINT Analytics & Reports
- [ ] **TASK-176**: Test `GET /osint-analytics` - OsintAnalyticsLive operational metrics
- [ ] **TASK-177**: Test `GET /osint/reports` - OsintReportsLiveEnhanced reports interface
- [ ] **TASK-178**: Test `GET /osint/reports/new` - OsintReportsLiveEnhanced new report
- [ ] **TASK-179**: Test `GET /osint/reports/:id` - OsintReportsLiveEnhanced show report
- [ ] **TASK-180**: Test `GET /osint/reports/:id/edit` - OsintReportsLiveEnhanced edit report

#### OSINT Core Platform
- [ ] **TASK-181**: Test `GET /osint` - OsintLive main OSINT interface
- [ ] **TASK-182**: Test `GET /osint/investor-demo` - Osint.InvestorDemoLive ARCHER demo
- [ ] **TASK-183**: Test `GET /osint/graph` - OsintGraphLive graph visualization
- [ ] **TASK-184**: Test `GET /osint/graph/:investigation_id` - OsintGraphLive investigation graph
- [ ] **TASK-185**: Test `GET /osint/link-analysis` - LinkAnalysisLive Maltego-grade analysis
- [ ] **TASK-186**: Test `GET /osint/link-analysis/:case_id` - LinkAnalysisLive case analysis

#### OSINT Investigation Suite
- [ ] **TASK-187**: Test `GET /osint/investigate` - OsintInvestigateEnhancedLive AI orchestration
- [ ] **TASK-188**: Test `GET /osint/investigate/:id` - OsintInvestigateEnhancedLive investigation
- [ ] **TASK-189**: Test `GET /osint/person/:id` - OsintPersonProfileLive person profile
- [ ] **TASK-190**: Test `GET /osint/relationships/:id` - OsintRelationshipsLive relationships
- [ ] **TASK-191**: Test `GET /osint/timeline/:id` - OsintTimelineLive timeline analysis

#### OSINT Cases & Runs
- [ ] **TASK-192**: Test `GET /osint/cases` - OsintCasesLive epistemic cases
- [ ] **TASK-193**: Test `GET /osint/cases/:id` - OsintCaseDetailLive case detail
- [ ] **TASK-194**: Test `GET /osint/runs/:id/progress` - OsintRunProgressLive run progress
- [ ] **TASK-195**: Test `GET /osint/runs/:id/results` - OsintReportsLiveEnhanced results
- [ ] **TASK-196**: Test `GET /osint-intelligence` - OSINTIntelligenceLive operations center

#### OSINT Analysis Tools (9 tasks)
- [ ] **TASK-197**: Test `GET /osint/analyze` - OsintAnalyzeLive analysis hub
- [ ] **TASK-198**: Test `GET /osint/analyze/email` - OsintAnalyzeLive email analysis
- [ ] **TASK-199**: Test `GET /osint/analyze/domain` - OsintAnalyzeLive domain analysis
- [ ] **TASK-200**: Test `GET /osint/analyze/ip` - OsintAnalyzeLive IP analysis
- [ ] **TASK-201**: Test `GET /osint/analyze/text` - OsintAnalyzeLive text analysis
- [ ] **TASK-202**: Test `GET /osint/analyze/phone` - OsintAnalyzeLive phone analysis
- [ ] **TASK-203**: Test `GET /osint/analyze/social` - OsintAnalyzeLive social analysis
- [ ] **TASK-204**: Test `GET /osint/analyze/bulk` - OsintAnalyzeLive bulk analysis
- [ ] **TASK-205**: Test `GET /osint/analyze/:type` - OsintAnalyzeLive dynamic type analysis

#### OSINT Specialized Tools
- [ ] **TASK-206**: Test `GET /osint/breach` - OsintLive breach analysis
- [ ] **TASK-207**: Test `GET /osint/social` - OsintLive social analysis
- [ ] **TASK-208**: Test `GET /osint/email` - EmailInvestigationLive enterprise email
- [ ] **TASK-209**: Test `GET /osint/email/:email` - EmailInvestigationLive email investigation

#### Dark Web Intelligence Suite (8 tasks)
- [ ] **TASK-210**: Test `GET /osint/darkweb` - DarkWebIntelligenceLive threat intelligence
- [ ] **TASK-211**: Test `GET /osint/darkweb/:sub_route` - DarkWebIntelligenceLive sub routes
- [ ] **TASK-212**: Test `GET /osint/darkweb/:sub_route/:entity_id` - DarkWebIntelligenceLive entities
- [ ] **TASK-213**: Test `GET /osint/darkweb/monitoring/:entity_id` - DarkWebIntelligenceLive monitoring
- [ ] **TASK-214**: Test `GET /osint/darkweb/threats/:entity_id` - DarkWebIntelligenceLive threats
- [ ] **TASK-215**: Test `GET /osint/darkweb/marketplace/:entity_id` - DarkWebIntelligenceLive marketplace
- [ ] **TASK-216**: Test `GET /osint/darkweb/credentials/:entity_id` - DarkWebIntelligenceLive credentials
- [ ] **TASK-217**: Test `GET /osint/darkweb/forums/:entity_id` - DarkWebIntelligenceLive forums
- [ ] **TASK-218**: Test `GET /osint/darkweb/reports/:entity_id` - DarkWebIntelligenceLive reports

#### Czech Legal OSINT
- [ ] **TASK-219**: Test `GET /osint/czech-legal` - CzechLegalOsintLive ARCHER Supreme
- [ ] **TASK-220**: Test `GET /osint/czech-legal/results/:investigation_id` - CzechLegalResultsLive results

#### Google Dorks
- [ ] **TASK-221**: Test `GET /osint/google-dorks` - GoogleDorksLive advanced queries
- [ ] **TASK-222**: Test `GET /osint/google-dorks/:slug` - GoogleDorkLive specific dork

#### EU OSINT Providers
- [ ] **TASK-223**: Test `GET /osint/eu/providers` - EuOsintProvidersLive 27k registry
- [ ] **TASK-224**: Test `GET /osint/eu/providers/:id` - EuOsintProviderShowLive provider detail
- [ ] **TASK-225**: Test `GET /osint/eu/providers/*path` - EuOsintProvidersLive hierarchical

---

### 7. LEGAL ROUTES (`:secure_authenticated_browser` pipeline) - 8 tasks

- [ ] **TASK-226**: Test `GET /legal/performance` - LegalPerformanceAnalyticsLive performance
- [ ] **TASK-227**: Test `GET /legal/cases` - LegalCasesLive cases management
- [ ] **TASK-228**: Test `GET /legal/cases/new` - LegalCasesLive new case
- [ ] **TASK-229**: Test `GET /legal/cases/:id` - LegalCasesLive case detail
- [ ] **TASK-230**: Test `GET /legal/compliance` - LegalComplianceLive compliance
- [ ] **TASK-231**: Test `GET /legal/compliance/:id` - LegalComplianceLive compliance detail
- [ ] **TASK-232**: Test `GET /legal/documents` - LegalDocumentsLive documents
- [ ] **TASK-233**: Test `GET /legal/documents/:id/preview` - LegalDocumentsLive preview

---

### 8. CZECH REGISTRIES (`:secure_authenticated_browser` pipeline) - 5 tasks

- [ ] **TASK-234**: Test `GET /czech-registries` - CzechRegistriesLive registries interface
- [ ] **TASK-235**: Test `GET /czech-registries/:registry` - CzechRegistriesLive registry detail
- [ ] **TASK-236**: Test `GET /czech-entities` - CzechEntitiesLive entities search
- [ ] **TASK-237**: Test `GET /czech-entities/export/csv` - CzechEntitiesController CSV export
- [ ] **TASK-238**: Test `GET /czech-entities/export/json` - CzechEntitiesController JSON export

---

### 9. INVESTIGATION INTELLIGENCE (`:secure_authenticated_browser` pipeline) - 8 tasks

- [ ] **TASK-239**: Test `GET /investigation` - InvestigationLive intelligence interface
- [ ] **TASK-240**: Test `GET /investigation/:id` - InvestigationLive investigation detail
- [ ] **TASK-241**: Test `GET /evidence` - EvidenceLive evidence management
- [ ] **TASK-242**: Test `GET /evidence/:investigation_id` - EvidenceLive investigation evidence
- [ ] **TASK-243**: Test `GET /graph` - GraphAnalysisLive graph analysis
- [ ] **TASK-244**: Test `GET /graph/:investigation_id` - GraphAnalysisLive investigation graph
- [ ] **TASK-245**: Test `GET /graph/entity/:entity_id` - GraphAnalysisLive entity graph
- [ ] **TASK-246**: Test `GET /disclosure` - DisclosureLive disclosure management
- [ ] **TASK-247**: Test `GET /disclosure/:id` - DisclosureLive disclosure detail

---

### 10. DUE DILIGENCE (`:secure_authenticated_browser` pipeline) - 2 tasks

- [ ] **TASK-248**: Test `GET /dd` - DueDiligenceLive M&A quick scan
- [ ] **TASK-249**: Test `GET /dd/:id` - DueDiligenceLive DD detail

---

### 11. OPERATIONS LEGACY (`:secure_authenticated_browser` pipeline) - 3 tasks

- [ ] **TASK-250**: Test `GET /operations/devops` - OperationsLive devops
- [ ] **TASK-251**: Test `GET /operations/performance` - OperationsLive performance
- [ ] **TASK-252**: Test `GET /operations/health` - OperationsLive health

---

### 12. OPS SUITE (90 Operations) - 50+ tasks

#### Core Operations Center
- [ ] **TASK-253**: Test `GET /ops` - OperationsCenterLive main ops center
- [ ] **TASK-254**: Test `GET /ops/center` - OperationsCenterLive center
- [ ] **TASK-255**: Test `GET /ops/navigator` - Ops.OperationsNavigatorLive navigator
- [ ] **TASK-256**: Test `GET /ops/operation/:id` - Ops.OperationLive operation detail

#### Operations Navigation & Dashboard
- [ ] **TASK-257**: Test `GET /ops/navigation` - Ops.NavigationLive navigation
- [ ] **TASK-258**: Test `GET /ops/navigation/:operation_type` - Ops.NavigationLive execute
- [ ] **TASK-259**: Test `GET /ops/dashboard` - Ops.OperationsDashboardLive enhanced dashboard
- [ ] **TASK-260**: Test `GET /ops/dashboard/:view` - Ops.OperationsDashboardLive view
- [ ] **TASK-261**: Test `GET /ops/dashboard-legacy` - Ops.DashboardLive legacy dashboard
- [ ] **TASK-262**: Test `GET /ops/execute/:operation_type` - Ops.OperationExecutorLive executor

#### Operations Categories
- [ ] **TASK-263**: Test `GET /ops/legacy` - OpsDashboardLive legacy interface
- [ ] **TASK-264**: Test `GET /ops/white` - Ops.WhiteOpsLive white operations
- [ ] **TASK-265**: Test `GET /ops/black` - Ops.BlackOpsLive black operations
- [ ] **TASK-266**: Test `GET /ops/gray` - Ops.GrayOpsLive gray operations
- [ ] **TASK-267**: Test `GET /ops/tactical` - Ops.TacticalOpsLive tactical operations
- [ ] **TASK-268**: Test `GET /ops/strategic` - Ops.StrategicOpsLive strategic operations
- [ ] **TASK-269**: Test `GET /ops/psychological` - Ops.PsychologicalOpsLive psychological ops
- [ ] **TASK-270**: Test `GET /ops/cognitive` - Ops.CognitiveOpsLive cognitive operations
- [ ] **TASK-271**: Test `GET /ops/defensive` - Ops.DefensiveOpsLive defensive operations
- [ ] **TASK-272**: Test `GET /ops/recon` - Ops.ReconOpsLive reconnaissance ops
- [ ] **TASK-273**: Test `GET /ops/synthesis` - Ops.SynthesisOpsLive synthesis operations

#### White Ops Operations (10 tasks)
- [ ] **TASK-274**: Test `GET /ops/white/reconnaissance` - White reconnaissance execution
- [ ] **TASK-275**: Test `GET /ops/white/reconnaissance/:execution_id` - White recon results
- [ ] **TASK-276**: Test `GET /ops/white/anomaly-scanner` - White anomaly scanner
- [ ] **TASK-277**: Test `GET /ops/white/anomaly-scanner/:execution_id` - Anomaly results
- [ ] **TASK-278**: Test `GET /ops/white/compliance-verifier` - Compliance verification
- [ ] **TASK-279**: Test `GET /ops/white/compliance-verifier/:execution_id` - Compliance results
- [ ] **TASK-280**: Test `GET /ops/white/public-records` - Public records search
- [ ] **TASK-281**: Test `GET /ops/white/public-records/:execution_id` - Records results
- [ ] **TASK-282**: Test `GET /ops/white/media-monitor` - Media monitoring
- [ ] **TASK-283**: Test `GET /ops/white/media-monitor/:execution_id` - Media results

#### Gray Ops Operations (6 tasks)
- [ ] **TASK-284**: Test `GET /ops/gray/competitive-intel` - Competitive intelligence
- [ ] **TASK-285**: Test `GET /ops/gray/competitive-intel/:execution_id` - Intel results
- [ ] **TASK-286**: Test `GET /ops/gray/social-engineering` - Social engineering
- [ ] **TASK-287**: Test `GET /ops/gray/social-engineering/:execution_id` - SE results
- [ ] **TASK-288**: Test `GET /ops/gray/osint-boundary` - OSINT boundary testing
- [ ] **TASK-289**: Test `GET /ops/gray/osint-boundary/:execution_id` - Boundary results

#### Tactical Ops Operations (6 tasks)
- [ ] **TASK-290**: Test `GET /ops/tactical/rapid-intel` - Rapid intelligence gathering
- [ ] **TASK-291**: Test `GET /ops/tactical/rapid-intel/:execution_id` - Rapid intel results
- [ ] **TASK-292**: Test `GET /ops/tactical/emergency-response` - Emergency response
- [ ] **TASK-293**: Test `GET /ops/tactical/emergency-response/:execution_id` - Emergency results
- [ ] **TASK-294**: Test `GET /ops/tactical/threat-assessment` - Threat assessment
- [ ] **TASK-295**: Test `GET /ops/tactical/threat-assessment/:execution_id` - Threat results

#### Strategic Ops Operations (6 tasks)
- [ ] **TASK-296**: Test `GET /ops/strategic/intelligence-campaign` - Intelligence campaign
- [ ] **TASK-297**: Test `GET /ops/strategic/intelligence-campaign/:execution_id` - Campaign results
- [ ] **TASK-298**: Test `GET /ops/strategic/competitive-landscape` - Competitive landscape
- [ ] **TASK-299**: Test `GET /ops/strategic/competitive-landscape/:execution_id` - Landscape results
- [ ] **TASK-300**: Test `GET /ops/strategic/scenario-planning` - Scenario planning
- [ ] **TASK-301**: Test `GET /ops/strategic/scenario-planning/:execution_id` - Scenario results

#### Psychological Ops Operations (6 tasks)
- [ ] **TASK-302**: Test `GET /ops/psychological/profile-analysis` - Profile analysis
- [ ] **TASK-303**: Test `GET /ops/psychological/profile-analysis/:execution_id` - Profile results
- [ ] **TASK-304**: Test `GET /ops/psychological/influence-campaign` - Influence campaign
- [ ] **TASK-305**: Test `GET /ops/psychological/influence-campaign/:execution_id` - Influence results
- [ ] **TASK-306**: Test `GET /ops/psychological/behavioral-pattern` - Behavioral patterns
- [ ] **TASK-307**: Test `GET /ops/psychological/behavioral-pattern/:execution_id` - Behavioral results

#### Cognitive Ops Operations (6 tasks)
- [ ] **TASK-308**: Test `GET /ops/cognitive/model-ensemble` - Model ensemble
- [ ] **TASK-309**: Test `GET /ops/cognitive/model-ensemble/:execution_id` - Ensemble results
- [ ] **TASK-310**: Test `GET /ops/cognitive/decision-support` - Decision support
- [ ] **TASK-311**: Test `GET /ops/cognitive/decision-support/:execution_id` - Decision results
- [ ] **TASK-312**: Test `GET /ops/cognitive/knowledge-synthesis` - Knowledge synthesis
- [ ] **TASK-313**: Test `GET /ops/cognitive/knowledge-synthesis/:execution_id` - Synthesis results

#### Defensive Ops Operations (6 tasks)
- [ ] **TASK-314**: Test `GET /ops/defensive/security-scan` - Security scanning
- [ ] **TASK-315**: Test `GET /ops/defensive/security-scan/:execution_id` - Security results
- [ ] **TASK-316**: Test `GET /ops/defensive/threat-mitigation` - Threat mitigation
- [ ] **TASK-317**: Test `GET /ops/defensive/threat-mitigation/:execution_id` - Mitigation results
- [ ] **TASK-318**: Test `GET /ops/defensive/vulnerability-assessment` - Vulnerability assessment
- [ ] **TASK-319**: Test `GET /ops/defensive/vulnerability-assessment/:execution_id` - Vulnerability results

#### Black Ops Special Routes (4 tasks)
- [ ] **TASK-320**: Test `GET /ops/black/authorize/:operation_id` - Black ops authorization
- [ ] **TASK-321**: Test `GET /ops/black/audit/:execution_id` - Black ops audit
- [ ] **TASK-322**: Test `GET /ops/black/vault` - Evidence vault
- [ ] **TASK-323**: Test `GET /ops/black/oversight` - Oversight board

---

### 13. ENTERPRISE SUITE (`:secure_authenticated_browser` pipeline) - 20+ tasks

#### Enterprise Consolidation
- [ ] **TASK-324**: Test `GET /enterprise` - EnterpriseConsolidationLive main interface
- [ ] **TASK-325**: Test `GET /enterprise/consolidation` - EnterpriseConsolidationLive consolidation
- [ ] **TASK-326**: Test `GET /enterprise/financial` - EnterpriseFinancialLive financial
- [ ] **TASK-327**: Test `GET /enterprise/financial/:id` - EnterpriseFinancialLive financial detail

#### Revenue Analytics (7 tasks)
- [ ] **TASK-328**: Test `GET /enterprise/revenue` - EnterpriseRevenueLive revenue analytics
- [ ] **TASK-329**: Test `GET /enterprise/revenue/:tab` - EnterpriseRevenueLive revenue tab
- [ ] **TASK-330**: Test `GET /enterprise/revenue/streams/:stream_id` - EnterpriseRevenueStreamLive stream
- [ ] **TASK-331**: Test `GET /enterprise/revenue/metrics/:metric_id` - EnterpriseRevenueMetricLive metric
- [ ] **TASK-332**: Test `GET /enterprise/revenue/forecasts/:model_id` - EnterpriseRevenueForecastLive forecast
- [ ] **TASK-333**: Test `GET /enterprise/revenue/cohorts/:cohort_id` - EnterpriseRevenueCohortLive cohort
- [ ] **TASK-334**: Test `GET /enterprise/revenue/channels/:channel_id` - EnterpriseRevenueChannelLive channel

#### Risk & Market Analysis
- [ ] **TASK-335**: Test `GET /enterprise/risk` - EnterpriseRiskLive risk analysis
- [ ] **TASK-336**: Test `GET /enterprise/risk/:tab` - EnterpriseRiskLive risk tab
- [ ] **TASK-337**: Test `GET /enterprise/market` - EnterpriseMarketLive market analysis
- [ ] **TASK-338**: Test `GET /enterprise/market/segments/:segment` - EnterpriseMarketLive segment detail
- [ ] **TASK-339**: Test `GET /enterprise/market/competitors/:competitor` - EnterpriseMarketLive competitor
- [ ] **TASK-340**: Test `GET /enterprise/market/trends/:trend` - EnterpriseMarketLive trend detail
- [ ] **TASK-341**: Test `GET /enterprise/market/regions/:region` - EnterpriseMarketLive region detail
- [ ] **TASK-342**: Test `GET /enterprise/market/analysis/:type` - EnterpriseMarketLive analysis
- [ ] **TASK-343**: Test `GET /enterprise/dependencies` - EnterpriseDependenciesLive dependencies

#### Intelligence Commanders
- [ ] **TASK-344**: Test `GET /enterprise-intelligence/:target` - EnterpriseIntelligenceLive advanced analytics
- [ ] **TASK-345**: Test `GET /financial-intelligence/:target` - FinancialIntelligenceLive financial ops

---

### 14. AGENTS & AI (`:secure_authenticated_browser` pipeline) - 10+ tasks

#### Agent Management
- [ ] **TASK-346**: Test `GET /agents/monitoring` - AgentMonitoringLive monitoring
- [ ] **TASK-347**: Test `GET /agents/management` - AgentManagementLive management
- [ ] **TASK-348**: Test `GET /agents/coordination` - AgentCoordinationLive coordination
- [ ] **TASK-349**: Test `GET /agents/performance` - AgentPerformanceLive performance
- [ ] **TASK-350**: Test `GET /agents` - AgentRegistryLive registry
- [ ] **TASK-351**: Test `GET /agent-builder` - AgentBuilderLive builder
- [ ] **TASK-352**: Test `GET /agents/:id` - AgentRegistryLive agent detail

#### AI Assistant
- [ ] **TASK-353**: Test `GET /ai-assistant` - AiAssistantLive production AI assistant

#### Societies Management
- [ ] **TASK-354**: Test `GET /societies` - SocietiesDashboardLive dashboard
- [ ] **TASK-355**: Test `GET /societies/:tab` - SocietiesDashboardLive tab
- [ ] **TASK-356**: Test `GET /societies/detail` - Societies.IndexLive index
- [ ] **TASK-357**: Test `GET /societies/detail/:id` - Societies.ShowLive show society
- [ ] **TASK-358**: Test `GET /societies/:society_id/room` - Societies.SocietyLive room
- [ ] **TASK-359**: Test `GET /societies/:id/investigations` - Societies.InvestigationLive investigations
- [ ] **TASK-360**: Test `GET /societies/:id/investigations/:investigation_id` - Societies.InvestigationLive investigation

---

### 15. MISCELLANEOUS ROUTES (`:secure_authenticated_browser` pipeline) - 15+ tasks

#### Various Tools
- [ ] **TASK-361**: Test `GET /eliminator` - EliminatorLive eliminator tool
- [ ] **TASK-362**: Test `GET /claude-import` - ClaudeImportLive mycelial 3-way merge
- [ ] **TASK-363**: Test `GET /database/performance` - Admin.DatabasePerformanceLive DB performance
- [ ] **TASK-364**: Test `GET /ab-results` - AbResultsLive Mendel evolutionary testing
- [ ] **TASK-365**: Test `GET /crawler` - CrawlerLive idner.cz crawler
- [ ] **TASK-366**: Test `GET /czech-crawler` - CzechCrawlerLive Czech data crawler

#### Cognitive & Playground
- [ ] **TASK-367**: Test `GET /playground` - CognitivePlaygroundLive unified cognitive system
- [ ] **TASK-368**: Test `GET /playground/:panel` - CognitivePlaygroundLive panel
- [ ] **TASK-369**: Test `GET /multi-agent-chat` - MultiAgentChatLive multi-agent interface

#### Labs & Apps
- [ ] **TASK-370**: Test `GET /labs` - Labs.IndexLive concept labs
- [ ] **TASK-371**: Test `GET /labs/new` - Labs.NewLive new lab
- [ ] **TASK-372**: Test `GET /labs/:id` - Labs.ShowLive lab detail
- [ ] **TASK-373**: Test `GET /labs/:id/sessions` - Labs.SessionsLive lab sessions
- [ ] **TASK-374**: Test `GET /apps` - Apps.AppsLive application registry
- [ ] **TASK-375**: Test `GET /apps/:slug` - Apps.AppLive application detail

#### Settings
- [ ] **TASK-376**: Test `GET /settings/system` - SettingsSystemLive system settings
- [ ] **TASK-377**: Test `GET /settings/users` - SettingsUsersLive user management
- [ ] **TASK-378**: Test `GET /settings/security` - SettingsSecurityLive security settings
- [ ] **TASK-379**: Test `GET /settings/security/mfa` - Auth.MfaSetupLive MFA setup
- [ ] **TASK-380**: Test `GET /settings/llm-providers` - SettingsLlmProvidersLive LLM providers

#### Route Status & Docs
- [ ] **TASK-381**: Test `GET /routes/status` - RouteStatusLive route availability debug
- [ ] **TASK-382**: Test `GET /docs/api` - RedirectController API documentation redirect

---

### 16. ADMIN ROUTES (`:secure_authenticated_browser` pipeline) - 15+ tasks

#### Unified Console
- [ ] **TASK-383**: Test `GET /admin/` - Admin.UnifiedConsoleLive main admin
- [ ] **TASK-384**: Test `GET /admin/console` - Admin.UnifiedConsoleLive console
- [ ] **TASK-385**: Test `GET /admin/console/:view` - Admin.UnifiedConsoleLive view

#### Deployment Management
- [ ] **TASK-386**: Test `GET /admin/deploy` - Admin.DeployLive deployment dashboard

#### Social Agents
- [ ] **TASK-387**: Test `GET /admin/traits` - Admin.TraitsLive traits management
- [ ] **TASK-388**: Test `GET /admin/modalities` - Admin.ModalitiesLive modalities management

#### Quality & Operations
- [ ] **TASK-389**: Test `GET /admin/quality-gates` - Admin.QualityGatesLive quality management
- [ ] **TASK-390**: Test `GET /admin/hygiene` - Admin.HygieneLive hygiene management
- [ ] **TASK-391**: Test `GET /admin/rollout` - Admin.RolloutLive rollout management
- [ ] **TASK-392**: Test `GET /admin/chaos` - Admin.ChaosLive chaos engineering
- [ ] **TASK-393**: Test `GET /admin/observability` - Admin.ObservabilityLive observability

#### Development Tools
- [ ] **TASK-394**: Test `GET /admin/llm-pvm-repl` - Admin.LlmPvmReplLive LLM REPL
- [ ] **TASK-395**: Test `GET /admin/ops` - Admin.OpsLive MR-first operational automation

#### Intelligence Export
- [ ] **TASK-396**: Test `GET /admin/intelligence-export` - Admin.IntelligenceExportLive export system
- [ ] **TASK-397**: Test `GET /admin/intelligence-export/history` - Admin.IntelligenceExportLive history
- [ ] **TASK-398**: Test `GET /admin/intelligence-export/preview/:export_id` - Admin.IntelligenceExportLive preview

---

## API ROUTES TESTING (Additional 100+ tasks)

### 17. PUBLIC API ROUTES (`:secure_api` pipeline) - 30+ tasks

#### OpenAPI & Documentation
- [ ] **TASK-399**: Test `GET /api/openapi` - OpenAPI specification endpoint
- [ ] **TASK-400**: Test `GET /swaggerui/` - SwaggerUI interface

#### Core API Health
- [ ] **TASK-401**: Test `GET /api/health` - API health check JSON response
- [ ] **TASK-402**: Test `GET /api/metrics` - API metrics endpoint

#### Reports & Authentication
- [ ] **TASK-403**: Test `GET /api/reports/:investigation_id/download.pdf` - Report PDF download
- [ ] **TASK-404**: Test `GET /api/reports/:investigation_id/preview` - Report HTML preview
- [ ] **TASK-405**: Test `POST /api/auth/login` - JWT login endpoint
- [ ] **TASK-406**: Test `POST /api/auth/refresh` - JWT token refresh
- [ ] **TASK-407**: Test `POST /api/auth/logout` - JWT logout endpoint

#### CI/CD Metrics (8 tasks)
- [ ] **TASK-408**: Test `GET /api/ci/metrics` - CI metrics index
- [ ] **TASK-409**: Test `GET /api/ci/metrics/lead_time` - Lead time metrics
- [ ] **TASK-410**: Test `GET /api/ci/metrics/mttr` - Mean time to recovery
- [ ] **TASK-411**: Test `GET /api/ci/metrics/cache` - Cache performance
- [ ] **TASK-412**: Test `GET /api/ci/metrics/flaky_tests` - Flaky test detection
- [ ] **TASK-413**: Test `GET /api/ci/metrics/deployment_success` - Deployment success rate
- [ ] **TASK-414**: Test `GET /api/ci/metrics/change_failure` - Change failure rate
- [ ] **TASK-415**: Test `GET /api/ci/metrics/health` - CI health status
- [ ] **TASK-416**: Test `POST /api/ci/deployments` - Record deployment

#### Flowbite API (5 tasks)
- [ ] **TASK-417**: Test `POST /api/flowbite/generate` - Generate UI components
- [ ] **TASK-418**: Test `POST /api/flowbite/enhance` - Enhance existing components
- [ ] **TASK-419**: Test `GET /api/flowbite/components` - List available components
- [ ] **TASK-420**: Test `GET /api/flowbite/knowledge` - Get Flowbite knowledge base
- [ ] **TASK-421**: Test `GET /api/flowbite/health` - Flowbite API health

#### MCP Public API (5 tasks)
- [ ] **TASK-422**: Test `GET /api/mcp/describe` - MCP description
- [ ] **TASK-423**: Test `GET /api/mcp/state` - MCP state
- [ ] **TASK-424**: Test `GET /api/mcp/tools` - MCP tools list
- [ ] **TASK-425**: Test `POST /api/mcp/exec` - MCP execution
- [ ] **TASK-426**: Test `GET /api/mcp/events` - MCP events stream

#### Mirror Diagnostic & Billing
- [ ] **TASK-427**: Test `* /api/mirror/echo` - Echo diagnostic endpoint
- [ ] **TASK-428**: Test `GET /api/mirror/stream` - Stream diagnostic
- [ ] **TASK-429**: Test `GET /api/billing/health` - Billing health check
- [ ] **TASK-430**: Test `GET /api/billing/health/supervisor` - Billing supervisor status

---

### 18. MCP PROTECTED API ROUTES (`:mcp_protected` pipeline) - 20+ tasks

#### MCP Core Protocol (8 tasks)
- [ ] **TASK-431**: Test `GET /mcp/manifest.json` - MCP manifest
- [ ] **TASK-432**: Test `GET /mcp/describe` - MCP protocol description
- [ ] **TASK-433**: Test `GET /mcp/state` - MCP state information
- [ ] **TASK-434**: Test `GET /mcp/tools` - MCP tools registry
- [ ] **TASK-435**: Test `POST /mcp/exec` - MCP command execution
- [ ] **TASK-436**: Test `GET /mcp/events` - MCP events feed
- [ ] **TASK-437**: Test `GET /mcp/stream` - MCP event stream
- [ ] **TASK-438**: Test `POST /mcp/jsonrpc` - MCP JSON-RPC interface

#### MCP PubSub System (5 tasks)
- [ ] **TASK-439**: Test `POST /mcp/handshake` - MCP handshake protocol
- [ ] **TASK-440**: Test `POST /mcp/pub` - MCP publish message
- [ ] **TASK-441**: Test `POST /mcp/sub` - MCP subscribe to events
- [ ] **TASK-442**: Test `POST /mcp/unsub` - MCP unsubscribe
- [ ] **TASK-443**: Test `GET /mcp/resources` - MCP resources registry

#### MCP Blackboard (3 tasks)
- [ ] **TASK-444**: Test `POST /mcp/blackboard/put` - Blackboard write operation
- [ ] **TASK-445**: Test `GET /mcp/blackboard/get` - Blackboard read operation
- [ ] **TASK-446**: Test `POST /mcp/blackboard/query` - Blackboard query

#### MCP Agent & Chat (4 tasks)
- [ ] **TASK-447**: Test `POST /mcp/agent/invoke` - Agent invocation
- [ ] **TASK-448**: Test `GET /mcp/agent/list` - Agent listing
- [ ] **TASK-449**: Test `GET /mcp/agent/get` - Agent details
- [ ] **TASK-450**: Test `POST /mcp/chat/post` - Chat message posting

#### MCP Diagnostics (6 tasks)
- [ ] **TASK-451**: Test `POST /mcp/diag/compile_scan` - Compilation scan
- [ ] **TASK-452**: Test `POST /mcp/diag/credo_scan` - Credo quality scan
- [ ] **TASK-453**: Test `POST /mcp/diag/tests_run` - Test execution
- [ ] **TASK-454**: Test `POST /mcp/diag/routes_snapshot` - Routes snapshot
- [ ] **TASK-455**: Test `POST /mcp/diag/routes_coverage` - Routes coverage analysis
- [ ] **TASK-456**: Test `POST /mcp/diag/routes_scaffold` - Routes scaffolding
- [ ] **TASK-457**: Test `GET /mcp/health` - MCP health status

#### MCP Validation API (4 tasks)
- [ ] **TASK-458**: Test `POST /mcp/validation/` - Create validation request
- [ ] **TASK-459**: Test `GET /mcp/validation/:session_id` - Get validation result
- [ ] **TASK-460**: Test `GET /mcp/validation/sessions/active` - List active sessions
- [ ] **TASK-461**: Test `GET /mcp/validation/health/status` - Validation health

---

### 19. CER API ROUTES (`:cer_api` pipeline) - 13 tasks

#### Employee Screening
- [ ] **TASK-462**: Test `GET /api/cer/health` - CER API health check
- [ ] **TASK-463**: Test `POST /api/cer/screen` - Individual employee screening
- [ ] **TASK-464**: Test `POST /api/cer/screen/batch` - Batch employee screening
- [ ] **TASK-465**: Test `GET /api/cer/screenings/:id` - Get screening result

#### Supplier Vetting
- [ ] **TASK-466**: Test `POST /api/cer/vet` - Supplier vetting
- [ ] **TASK-467**: Test `GET /api/cer/vettings/:ico` - Get vetting result by IČO

#### Risk Assessment
- [ ] **TASK-468**: Test `POST /api/cer/risk` - Risk assessment

#### Compliance Reports (6 tasks)
- [ ] **TASK-469**: Test `GET /api/cer/reports` - List compliance reports
- [ ] **TASK-470**: Test `POST /api/cer/reports` - Generate compliance report
- [ ] **TASK-471**: Test `GET /api/cer/reports/:id` - Get specific report
- [ ] **TASK-472**: Test `DELETE /api/cer/reports/:id` - Delete report
- [ ] **TASK-473**: Test `GET /api/cer/reports/:id/status` - Get report status
- [ ] **TASK-474**: Test `GET /api/cer/reports/:id/download/:format` - Download report

---

### 20. WEBHOOK ROUTES (`:webhook` / `:api` pipeline) - 2 tasks

- [ ] **TASK-475**: Test `POST /api/billing/webhooks/stripe` - Stripe billing webhook
- [ ] **TASK-476**: Test `POST /webhooks/stripe` - Legacy Stripe webhook

---

### 21. DEVELOPMENT ROUTES (dev only) - 4 tasks

- [ ] **TASK-477**: Test `GET /dev/dashboard` - LiveDashboard (dev environment)
- [ ] **TASK-478**: Test `GET /dev/mailbox` - Swoosh mailbox preview (dev)
- [ ] **TASK-479**: Test `GET /dev/mirror` - Mirror diagnostic console (dev)
- [ ] **TASK-480**: Test `GET /dev/code` - DevCode distributed generation (dev)

---

### 22. CATCH-ALL ROUTE - 1 task

- [ ] **TASK-481**: Test `* /*path` - 404 error handling for non-existent routes

---

## Testing Implementation Strategy

### Phase 1: Public Routes (Tasks 1-26)
**Priority**: HIGH
**Auth Required**: None
**Complexity**: Low
**Timeline**: 2-3 days

### Phase 2: Authenticated LiveView Routes (Tasks 27-382)
**Priority**: HIGH
**Auth Required**: User session
**Complexity**: Medium
**Timeline**: 2-3 weeks

### Phase 3: Admin Routes (Tasks 383-398)
**Priority**: MEDIUM
**Auth Required**: Admin role
**Complexity**: Medium
**Timeline**: 1 week

### Phase 4: Public API Routes (Tasks 399-430)
**Priority**: HIGH
**Auth Required**: None/API key
**Complexity**: Low-Medium
**Timeline**: 1 week

### Phase 5: Protected API Routes (Tasks 431-474)
**Priority**: HIGH
**Auth Required**: API authentication
**Complexity**: Medium
**Timeline**: 1-2 weeks

### Phase 6: Webhooks & Dev Routes (Tasks 475-481)
**Priority**: LOW
**Auth Required**: Signature/dev env
**Complexity**: Low
**Timeline**: 2-3 days

## Test Framework Setup

### Required Dependencies
```elixir
# mix.exs
defp deps do
  [
    {:wallaby, "~> 0.30", runtime: false, only: :test},
    {:phoenix_live_view_test, "~> 0.1", only: :test},
    {:ex_machina, "~> 2.7", only: :test},
    {:bypass, "~> 2.1", only: :test},
    {:mox, "~> 1.0", only: :test}
  ]
end
```

### Test Configuration
```elixir
# config/test.exs
config :wallaby,
  driver: Wallaby.Chrome,
  chromedriver: [headless: System.get_env("CI") == "true"],
  screenshot_dir: "tmp/screenshots",
  screenshot_on_failure: true

config :prismatic_web, PrismaticWebWeb.Endpoint,
  http: [port: 4002],
  server: true

# Ensure app starts for E2E tests
config :prismatic_web, :sql_sandbox, true
```

### Authentication Helpers
```elixir
# test/support/e2e_helpers.ex
defmodule PrismaticWeb.E2EHelpers do
  import Wallaby.Query

  def authenticate_user(session, user \\ %{}) do
    user = Map.merge(%{
      email: "test@example.com",
      role: "admin"
    }, user)

    session
    |> visit("/users/log_in")
    |> fill_in(css("input[name='email']"), with: user.email)
    |> fill_in(css("input[name='password']"), with: "password123")
    |> click(css("button[type='submit']"))
    |> assert_has(css("[data-test='authenticated']"))
  end

  def authenticate_admin(session) do
    authenticate_user(session, %{role: "admin"})
  end
end
```

## Success Criteria

### Per Task
- [ ] Route loads without 500 errors
- [ ] Proper authentication/authorization enforced
- [ ] LiveView mounts successfully (if applicable)
- [ ] Basic page content renders
- [ ] No JavaScript console errors

### Overall Test Suite
- [ ] 95%+ route coverage achieved
- [ ] All authentication flows tested
- [ ] Error handling validated
- [ ] Performance benchmarks recorded
- [ ] CI/CD integration complete

## Reporting

### Progress Tracking
- **Total Tasks**: 481
- **Completed**: 0
- **In Progress**: 1 (TASK-000: Framework setup)
- **Remaining**: 480
- **Success Rate**: 0%

### Coverage Matrix
| Pipeline | Total Routes | Tests Created | Coverage % |
|----------|-------------|---------------|------------|
| browser | 13 | 0 | 0% |
| secure_browser | 10 | 0 | 0% |
| secure_authenticated_browser | 300+ | 0 | 0% |
| mcp_protected | 30+ | 0 | 0% |
| cer_api | 13 | 0 | 0% |
| **TOTAL** | **481** | **0** | **0%** |

---

**Next Steps**:
1. Set up test environment and dependencies
2. Begin Phase 1 (Public Routes)
3. Implement authentication helpers
4. Create test factories and fixtures
5. Execute task list systematically

**Estimated Timeline**: 6-8 weeks for complete test suite
**Team Requirement**: 2-3 QA engineers + 1 test automation specialist

---

*Generated by /test command - E2E Route Testing*
*Total Test Tasks: 481*
*Last Updated: 2025-12-09*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
