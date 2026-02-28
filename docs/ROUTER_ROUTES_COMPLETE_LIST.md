# Complete Router Routes List

**Generated**: 2025-12-09
**Source**: `apps/prismatic_web/lib/prismatic_web/router.ex`
**Total Routes**: 380+ routes across 16 pipelines

---

## Pipeline Summary

| Pipeline | Purpose | Auth Required |
|----------|---------|---------------|
| `:browser` | Basic browser routes | No |
| `:public_browser` | Public landing pages | No |
| `:authenticated_browser` | User-authenticated browser | Yes |
| `:api` | Basic JSON API | No |
| `:sse_api` | Server-Sent Events API | No |
| `:authenticated_api` | Authenticated API | Yes |
| `:sse_authenticated_api` | SSE with auth | Yes |
| `:protected_browser` | RBAC-protected browser | Yes |
| `:protected_api` | RBAC-protected API | Yes |
| `:secure_browser` | Security-enhanced browser | No |
| `:secure_api` | Security-enhanced API | No |
| `:secure_authenticated_browser` | Secure + auth browser | Yes |
| `:secure_authenticated_api` | Secure + auth API | Yes |
| `:mcp_protected` | MCP API with auth | Yes (API key) |
| `:cer_api` | CER compliance API | Yes (X-API-Key) |
| `:webhook` | Webhook endpoints | No (signature verify) |

---

## 1. PUBLIC LANDING PAGES (`:browser` pipeline)

### Landing Live Session
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/` | `HomeLive` | :index |
| GET | `/catch` | `CatchLive` | :index |
| GET | `/contact` | `ContactLive` | :index |
| GET | `/landing-enhanced` | `LandingLiveEnhanced` | :index |
| GET | `/osint-dossier` | `Landing.OsintDossierLive` | :index |
| GET | `/corporate-dd` | `Landing.CorporateDdLive` | :index |
| GET | `/hr-screening` | `Landing.HrScreeningLive` | :index |

### Default Live Session
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/app` | `InvestigationDashboardLive` | :index |
| GET | `/revenue-dashboard` | `RevenueDashboardLive` | :index |

### CER Public Live Session
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/cer` | `CerDashboardLive` | :index |

### Other Public Routes
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/investigate` | `GoldenPathInvestigationLive` | :index |
| POST | `/investigate/export/pdf` | `GoldenPathExportController` | :export_pdf |
| GET | `/_todo/not-implemented` | `NotImplementedLive` | :index |

---

## 2. PUBLIC OSINT DEMO (`:secure_browser` pipeline)

| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/osint/public/email` | `Osint.PublicEmailInvestigationLive` | :index |
| GET | `/osint/public/email/:email` | `Osint.PublicEmailInvestigationLive` | :investigate |
| GET | `/osint/demo` | `Osint.PublicDemoLive` | :index |

---

## 3. AUTHENTICATION ROUTES (`:secure_browser` pipeline)

| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/users/register` | `Auth.RegisterLive` | :index |
| GET | `/users/log_in` | `Auth.LoginLive` | :index |
| POST | `/users/log_in` | `AuthController` | :login |
| GET | `/login` | `Auth.LoginLive` | :index |
| DELETE | `/logout` | `AuthController` | :logout |
| GET | `/auth/mfa/verify` | `Auth.MfaVerifyLive` | :index |
| GET | `/auth/mfa/complete` | `AuthController` | :mfa_complete |
| GET | `/health` | `ApiController` | :health |
| GET | `/health.json` | `HealthController` | :index |
| GET | `/metrics` | `MetricsController` | :index |

---

## 4. MONITORING ROUTES (`:secure_authenticated_browser` pipeline)

| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/monitoring/dashboard` | `Monitoring.RouteDashboardLive` | :index |
| GET | `/monitoring/performance` | `Monitoring.PerformanceDashboardLive` | :index |

---

## 5. AUTHENTICATED BROWSER ROUTES (`:secure_authenticated_browser` pipeline)

### Observability & Telemetry
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/observability` | `ObservabilityLive` | :index |
| GET | `/telemetry/dashboard` | `TelemetryDashboardLive` | :index |
| GET | `/telemetry/metrics` | `TelemetryMetricsLive` | :index |

### Mycelial System
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/mycelial/dashboard` | `MycelialDashboardLive` | :index |
| GET | `/mycelial/network` | `MycelialNetworkLive` | :index |
| GET | `/mycelial/bridge` | `MycelialBridgeDashboardLive` | :index |

### Orchestrator & Queue
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/orchestrator/dashboard` | `OrchestratorDashboardLive` | :index |
| GET | `/queue/dashboard` | `PromptQueueDashboardLive` | :index |

### Documentation & Health
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/docs/health` | `Docs.HealthLive` | :index |
| GET | `/system-health-panel` | `SystemHealthPanelLive` | :index |
| GET | `/health-dashboard` | `HealthLive` | :index |

### Dashboard & Landing Pages
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/old-landing` | `LandingLive` | :index |
| GET | `/singularity` | `SingularityLive` | :index |
| GET | `/dashboard` | `DashboardLive` | :index |
| GET | `/intelligence` | `IntelligenceDashboardLive` | :index |
| GET | `/investigation-pipeline` | `InvestigationPipelineLive` | :index |

### Analytics
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/analytics/dashboard` | `AnalyticsDashboardLive` | :index |
| GET | `/analytics/golden-path` | `GoldenPathAnalyticsLive` | :index |
| GET | `/analytics/operations` | `AnalyticsLive` | :operations |
| GET | `/analytics/latency` | `AnalyticsLive` | :latency |
| GET | `/analytics/ml` | `AnalyticsLive` | :ml |
| GET | `/analytics/datascience` | `AnalyticsLive` | :datascience |
| GET | `/analytics/predictive` | `AnalyticsLive` | :predictive |
| GET | `/analytics/bi` | `AnalyticsLive` | :bi |

### CER Dashboard
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/cer/dashboard` | `CerDashboardLive` | :index |

### Customer & Billing
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/customer-discovery` | `CustomerDiscoveryLive` | :index |
| GET | `/billing` | `Billing.DashboardLive` | :index |
| GET | `/billing/analytics` | `Billing.AnalyticsLive` | :index |
| GET | `/billing/success` | `Billing.SuccessLive` | :index |
| GET | `/pricing` | `Billing.PricingLive` | :index |

### Voice & Chat
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/voice-test` | `VoiceTestLive` | :index |
| GET | `/chat` | `LlmIrcDemoLive` | :index |

### Demo
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/demo-run` | `DemoRunLive` | :index |
| GET | `/demo/end-to-end` | `Demo.EndToEndStreamingLive` | :index |

### Blackboard System
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/blackboard` | `BlackboardLive` | :index |
| GET | `/blackboard/frames` | `BlackboardFramesLive` | :index |
| GET | `/blackboard/docs` | `BlackboardDocsLive` | :index |
| GET | `/blackboard/knowledge_sources` | `BlackboardLive` | :knowledge_sources |
| GET | `/blackboard/activations` | `BlackboardLive` | :activations |
| GET | `/blackboard/performance` | `BlackboardLive` | :performance |
| GET | `/blackboard/playground` | `BlackboardLive` | :playground |
| GET | `/blackboard/:tab` | `BlackboardLive` | :tab |

### Knowledge Search
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/knowledge/search` | `KnowledgeSearchLive` | :index |

### LLM Management
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/llm` | `LlmPromptLibraryLive` | :index |
| GET | `/llm/dashboard` | `LLM.DashboardLive` | :index |
| GET | `/llm/models` | `LLM.ModelSelectorLive` | :index |
| GET | `/llm/control` | `LLM.RoutingControlLive` | :index |
| GET | `/llm/prompts` | `LlmPromptLibraryLive` | :prompts |
| GET | `/llm/manager` | `PromptManagerLive` | :index |
| GET | `/llm/manager/:id` | `PromptManagerLive` | :show |
| GET | `/llm/hub` | `LlmHubLive` | :hub |
| GET | `/llm/society/:society_id` | `LlmHubLive` | :society |
| GET | `/llm/agent/:agent_id` | `LlmHubLive` | :agent |
| GET | `/llm/conversation/:conversation_id` | `LlmHubLive` | :conversation |

### Prompt Management
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/prompt-ide` | `PromptIdeLiveSimple` | :index |
| GET | `/prompts` | `PromptLibraryLive` | :index |
| GET | `/prompts/new` | `PromptEditorLive` | :new |
| GET | `/prompts/:id` | `PromptEditorLive` | :show |
| GET | `/prompts/:id/edit` | `PromptEditorLive` | :edit |

### IDE
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/ide` | `IdeLive` | :index |
| GET | `/ide/:pane` | `IdeLive` | :pane |
| GET | `/ide-revamped` | `IdeLiveRevamped` | :index |

### Adapters
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/adapters` | `AdapterLive` | :index |
| GET | `/adapters/new` | `AdapterCreationLive` | :new |
| GET | `/adapters/status` | `AdapterLive` | :status |
| GET | `/adapters/health` | `AdapterLive` | :health |
| GET | `/adapters/test` | `AdapterLive` | :test |
| GET | `/adapters/deploy` | `AdapterLive` | :deploy |
| GET | `/adapters/ets` | `AdapterLive` | :ets |
| GET | `/adapters/postgresql` | `AdapterLive` | :postgresql |
| GET | `/adapters/meilisearch` | `AdapterLive` | :meilisearch |
| GET | `/adapters/kuzudb` | `AdapterLive` | :kuzudb |
| GET | `/adapters/redis` | `AdapterLive` | :redis |
| GET | `/adapters/:id` | `AdapterLive` | :show |
| GET | `/adapters/:id/edit` | `AdapterLive` | :edit |

### Migrations
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/migrations` | `MigrationLive` | :index |
| GET | `/migrations/:id` | `MigrationLive` | :show |

### Sessions & Collaboration
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/sessions/:session_id/collaborate` | `SessionCollaborationLive` | :show |
| GET | `/flowbite-ai` | `FlowbiteLive` | :index |

### System Health
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/system/cpu` | `SystemHealthLive` | :cpu |
| GET | `/system/memory` | `SystemHealthLive` | :memory |
| GET | `/system/storage` | `SystemHealthLive` | :storage |
| GET | `/system/chaos` | `ChaosDashboardLive` | :index |
| GET | `/system/health` | `System.HealthLive` | :index |
| GET | `/system/command-center` | `SystemCommandCenterLive` | :index |
| GET | `/system/mirror` | `SystemMirrorLive` | :index |

### ADR Runner
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/adrs/run` | `Adrs.RunLive` | :index |

### Kernel Management
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/kernel` | `KernelOverviewLive` | :index |
| GET | `/kernel/overview` | `KernelOverviewLive` | :index |
| GET | `/kernel/blackboard` | `KernelBlackboardLive` | :index |
| GET | `/kernel/agents` | `KernelAgentsLive` | :index |
| GET | `/kernel/llm` | `KernelLlmLive` | :index |
| GET | `/kernel/llm/comparison` | `LlmComparisonLive` | :index |
| GET | `/kernel/llm/:backend` | `KernelLlmDetailLive` | :show |
| GET | `/kernel/system` | `KernelSystemLive` | :index |
| GET | `/kernel/routes` | `RoutesDiagnosticsLive` | :index |
| GET | `/kernel/operations` | `KernelOperationsLive` | :index |
| GET | `/kernel/operations/:id` | `KernelOperationsLive` | :show |
| GET | `/kernel/diagnostics` | `KernelDiagnosticsLive` | :index |
| GET | `/kernel/diagnostics/:id` | `KernelDiagnosticsLive` | :show |
| GET | `/kernel/adr` | `KernelAdrLive` | :index |
| GET | `/kernel/adr/:id` | `KernelAdrLive` | :show |
| GET | `/kernel/settings` | `KernelSettingsLive` | :index |
| GET | `/kernel/ai-platform` | `KernelAiPlatformLive` | :index |
| GET | `/kernel/ai-platform/:tab` | `KernelAiPlatformLive` | :tab |

### Biological Systems
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/biological-systems` | `BiologicalSystemsLive` | :index |

### Investigation Platform
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/investigations` | `InvestigationLive` | :index |
| GET | `/investigations/:investigation_id` | `InvestigationLive` | :show |
| GET | `/investigations/cases` | `Investigation.CasesLive` | :index |
| GET | `/investigations/cases/:id` | `Investigation.CaseDetailLive` | :show |
| GET | `/investigations/cases/:case_id/workflow` | `InvestigationCaseDetailLive` | :workflow |
| GET | `/investigations/cases/:case_id/sources` | `InvestigationCaseDetailLive` | :sources |
| GET | `/investigations/cases/:case_id/graph` | `InvestigationCaseDetailLive` | :graph |
| GET | `/investigations/cases/:case_id/evidence` | `InvestigationCaseDetailLive` | :evidence |
| GET | `/investigations/cases/:case_id/legal` | `InvestigationCaseDetailLive` | :legal |
| GET | `/investigations/console` | `InvestigationConsoleLive` | :index |
| GET | `/investigations/console/:case_id` | `InvestigationConsoleLive` | :show |
| GET | `/investigations/runs` | `RunOrchestratorLive` | :index |
| GET | `/investigations/runs/:id` | `RunProgressLive` | :show |
| GET | `/investigations/reports/:id` | `Investigation.ReportDetailLive` | :show |
| GET | `/investigations/:run_id/progress` | `InvestigationProgressLive` | :show |
| GET | `/investigations/sources/templates` | `SourceTemplateLibraryLive` | :index |
| GET | `/investigations/sources/templates/:template_id` | `SourceTemplateDetailLive` | :show |
| GET | `/investigations/export/case/:id` | `InvestigationExportController` | :export_case |
| GET | `/investigations/export/report/:id` | `InvestigationExportController` | :export_report |

### Workflows & Orchestration
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/workflows/monitor` | `WorkflowMonitorLive` | :index |
| GET | `/workflows/:session_id/monitor` | `WorkflowMonitorLive` | :show |
| GET | `/orchestration/:session_id` | `OrchestrationSessionLive` | :show |

### MCP Dashboard
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/mcp` | `McpLive` | :index |
| GET | `/mcp/live-coordinator` | `Mcp.LiveCoordinatorLive` | :index |
| GET | `/mcp/monitoring` | `MCPMonitoringLive` | :index |
| GET | `/mcp/servers` | `Mcp.ServersLive` | :index |
| GET | `/mcp/servers/:id` | `Mcp.ServerDetailLive` | :show |
| GET | `/mcp/tools` | `Mcp.ToolsLive` | :index |
| GET | `/mcp/runs` | `Mcp.RunsLive` | :index |
| GET | `/mcp/events` | `Mcp.EventsLive` | :index |
| GET | `/mcp/blackboard` | `Mcp.BlackboardLive` | :index |
| GET | `/mcp/health` | `Mcp.HealthLive` | :index |
| GET | `/mcp/config` | `Mcp.ConfigLive` | :index |

### Cognition
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/cognition` | `CognitionDashboardLive` | :index |
| GET | `/cognition/traits` | `CognitionTraitsLive` | :index |
| GET | `/cognition/modalities` | `CognitionModalitiesLive` | :index |
| GET | `/cognition/entities/:entity_type/:entity_id` | `CognitionEntityLive` | :show |

### Prolog
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/prolog` | `PrologLive` | :index |

### Validation
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/validation` | `ValidationOrchestratorLive` | :index |
| GET | `/validation/sessions` | `ValidationSessionsLive` | :index |
| GET | `/validation/sessions/:id` | `ValidationSessionLive` | :show |

### OSINT Routes
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/osint-analytics` | `OsintAnalyticsLive` | :index |
| GET | `/osint/reports` | `OsintReportsLiveEnhanced` | :index |
| GET | `/osint/reports/new` | `OsintReportsLiveEnhanced` | :new |
| GET | `/osint/reports/:id` | `OsintReportsLiveEnhanced` | :show |
| GET | `/osint/reports/:id/edit` | `OsintReportsLiveEnhanced` | :edit |
| GET | `/osint` | `OsintLive` | :index |
| GET | `/osint/investor-demo` | `Osint.InvestorDemoLive` | :index |
| GET | `/osint/graph` | `OsintGraphLive` | :index |
| GET | `/osint/graph/:investigation_id` | `OsintGraphLive` | :investigation |
| GET | `/osint/link-analysis` | `LinkAnalysisLive` | :index |
| GET | `/osint/link-analysis/:case_id` | `LinkAnalysisLive` | :case |
| GET | `/osint/investigate` | `OsintInvestigateEnhancedLive` | :index |
| GET | `/osint/investigate/:id` | `OsintInvestigateEnhancedLive` | :show |
| GET | `/osint/person/:id` | `OsintPersonProfileLive` | :show |
| GET | `/osint/relationships/:id` | `OsintRelationshipsLive` | :show |
| GET | `/osint/timeline/:id` | `OsintTimelineLive` | :show |
| GET | `/osint/cases` | `OsintCasesLive` | :index |
| GET | `/osint/cases/:id` | `OsintCaseDetailLive` | :show |
| GET | `/osint/runs/:id/progress` | `OsintRunProgressLive` | :show |
| GET | `/osint/runs/:id/results` | `OsintReportsLiveEnhanced` | :show |
| GET | `/osint-intelligence` | `OSINTIntelligenceLive` | :index |
| GET | `/osint/analyze` | `OsintAnalyzeLive` | :index |
| GET | `/osint/analyze/email` | `OsintAnalyzeLive` | :email |
| GET | `/osint/analyze/domain` | `OsintAnalyzeLive` | :domain |
| GET | `/osint/analyze/ip` | `OsintAnalyzeLive` | :ip |
| GET | `/osint/analyze/text` | `OsintAnalyzeLive` | :text |
| GET | `/osint/analyze/phone` | `OsintAnalyzeLive` | :phone |
| GET | `/osint/analyze/social` | `OsintAnalyzeLive` | :social |
| GET | `/osint/analyze/bulk` | `OsintAnalyzeLive` | :bulk |
| GET | `/osint/analyze/:type` | `OsintAnalyzeLive` | :type |
| GET | `/osint/breach` | `OsintLive` | :breach |
| GET | `/osint/social` | `OsintLive` | :social |
| GET | `/osint/email` | `EmailInvestigationLive` | :index |
| GET | `/osint/email/:email` | `EmailInvestigationLive` | :investigate |
| GET | `/osint/darkweb` | `DarkWebIntelligenceLive` | :index |
| GET | `/osint/darkweb/:sub_route` | `DarkWebIntelligenceLive` | :sub_route |
| GET | `/osint/darkweb/:sub_route/:entity_id` | `DarkWebIntelligenceLive` | :entity |
| GET | `/osint/darkweb/monitoring/:entity_id` | `DarkWebIntelligenceLive` | :monitoring |
| GET | `/osint/darkweb/threats/:entity_id` | `DarkWebIntelligenceLive` | :threats |
| GET | `/osint/darkweb/marketplace/:entity_id` | `DarkWebIntelligenceLive` | :marketplace |
| GET | `/osint/darkweb/credentials/:entity_id` | `DarkWebIntelligenceLive` | :credentials |
| GET | `/osint/darkweb/forums/:entity_id` | `DarkWebIntelligenceLive` | :forums |
| GET | `/osint/darkweb/reports/:entity_id` | `DarkWebIntelligenceLive` | :reports |
| GET | `/osint/czech-legal` | `CzechLegalOsintLive` | :index |
| GET | `/osint/czech-legal/results/:investigation_id` | `CzechLegalResultsLive` | :show |
| GET | `/osint/google-dorks` | `GoogleDorksLive` | :index |
| GET | `/osint/google-dorks/:slug` | `GoogleDorkLive` | :show |
| GET | `/osint/eu/providers` | `EuOsintProvidersLive` | :index |
| GET | `/osint/eu/providers/:id` | `EuOsintProviderShowLive` | :show |
| GET | `/osint/eu/providers/*path` | `EuOsintProvidersLive` | :hierarchical |

### Legal Routes
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/legal/performance` | `LegalPerformanceAnalyticsLive` | :index |
| GET | `/legal/cases` | `LegalCasesLive` | :index |
| GET | `/legal/cases/new` | `LegalCasesLive` | :new |
| GET | `/legal/cases/:id` | `LegalCasesLive` | :show |
| GET | `/legal/compliance` | `LegalComplianceLive` | :index |
| GET | `/legal/compliance/:id` | `LegalComplianceLive` | :show |
| GET | `/legal/documents` | `LegalDocumentsLive` | :index |
| GET | `/legal/documents/:id/preview` | `LegalDocumentsLive` | :preview |

### Czech Registries
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/czech-registries` | `CzechRegistriesLive` | :index |
| GET | `/czech-registries/:registry` | `CzechRegistriesLive` | :show |
| GET | `/czech-entities` | `CzechEntitiesLive` | :index |
| GET | `/czech-entities/export/csv` | `CzechEntitiesController` | :export_csv |
| GET | `/czech-entities/export/json` | `CzechEntitiesController` | :export_json |

### Investigation Intelligence
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/investigation` | `InvestigationLive` | :index |
| GET | `/investigation/:id` | `InvestigationLive` | :show |
| GET | `/evidence` | `EvidenceLive` | :index |
| GET | `/evidence/:investigation_id` | `EvidenceLive` | :show |
| GET | `/graph` | `GraphAnalysisLive` | :index |
| GET | `/graph/:investigation_id` | `GraphAnalysisLive` | :investigation |
| GET | `/graph/entity/:entity_id` | `GraphAnalysisLive` | :entity |
| GET | `/disclosure` | `DisclosureLive` | :index |
| GET | `/disclosure/:id` | `DisclosureLive` | :show |

### Due Diligence
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/dd` | `DueDiligenceLive` | :index |
| GET | `/dd/:id` | `DueDiligenceLive` | :show |

### Operations Legacy
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/operations/devops` | `OperationsLive` | :devops |
| GET | `/operations/performance` | `OperationsLive` | :performance |
| GET | `/operations/health` | `OperationsLive` | :health |

### Ops Suite (90 Operations)
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/ops` | `OperationsCenterLive` | :index |
| GET | `/ops/center` | `OperationsCenterLive` | :index |
| GET | `/ops/navigator` | `Ops.OperationsNavigatorLive` | :index |
| GET | `/ops/operation/:id` | `Ops.OperationLive` | :show |
| GET | `/ops/navigation` | `Ops.NavigationLive` | :index |
| GET | `/ops/navigation/:operation_type` | `Ops.NavigationLive` | :execute |
| GET | `/ops/dashboard` | `Ops.OperationsDashboardLive` | :index |
| GET | `/ops/dashboard/:view` | `Ops.OperationsDashboardLive` | :view |
| GET | `/ops/dashboard-legacy` | `Ops.DashboardLive` | :index |
| GET | `/ops/execute/:operation_type` | `Ops.OperationExecutorLive` | :execute |
| GET | `/ops/legacy` | `OpsDashboardLive` | :index |
| GET | `/ops/white` | `Ops.WhiteOpsLive` | :index |
| GET | `/ops/black` | `Ops.BlackOpsLive` | :index |
| GET | `/ops/gray` | `Ops.GrayOpsLive` | :index |
| GET | `/ops/tactical` | `Ops.TacticalOpsLive` | :index |
| GET | `/ops/strategic` | `Ops.StrategicOpsLive` | :index |
| GET | `/ops/psychological` | `Ops.PsychologicalOpsLive` | :index |
| GET | `/ops/cognitive` | `Ops.CognitiveOpsLive` | :index |
| GET | `/ops/defensive` | `Ops.DefensiveOpsLive` | :index |
| GET | `/ops/recon` | `Ops.ReconOpsLive` | :index |
| GET | `/ops/synthesis` | `Ops.SynthesisOpsLive` | :index |

### Ops Operation Execution Routes (36 specific operation routes)
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/ops/white/reconnaissance` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/white/reconnaissance/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/white/anomaly-scanner` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/white/anomaly-scanner/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/white/compliance-verifier` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/white/compliance-verifier/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/white/public-records` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/white/public-records/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/white/media-monitor` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/white/media-monitor/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/gray/competitive-intel` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/gray/competitive-intel/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/gray/social-engineering` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/gray/social-engineering/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/gray/osint-boundary` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/gray/osint-boundary/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/tactical/rapid-intel` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/tactical/rapid-intel/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/tactical/emergency-response` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/tactical/emergency-response/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/tactical/threat-assessment` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/tactical/threat-assessment/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/strategic/intelligence-campaign` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/strategic/intelligence-campaign/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/strategic/competitive-landscape` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/strategic/competitive-landscape/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/strategic/scenario-planning` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/strategic/scenario-planning/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/psychological/profile-analysis` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/psychological/profile-analysis/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/psychological/influence-campaign` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/psychological/influence-campaign/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/psychological/behavioral-pattern` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/psychological/behavioral-pattern/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/cognitive/model-ensemble` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/cognitive/model-ensemble/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/cognitive/decision-support` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/cognitive/decision-support/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/cognitive/knowledge-synthesis` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/cognitive/knowledge-synthesis/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/defensive/security-scan` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/defensive/security-scan/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/defensive/threat-mitigation` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/defensive/threat-mitigation/:execution_id` | `Ops.OperationExecutionLive` | :show |
| GET | `/ops/defensive/vulnerability-assessment` | `Ops.OperationExecutionLive` | :execute |
| GET | `/ops/defensive/vulnerability-assessment/:execution_id` | `Ops.OperationExecutionLive` | :show |

### Black Ops Special Routes
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/ops/black/authorize/:operation_id` | `Ops.BlackOpsAuthorizationLive` | :authorize |
| GET | `/ops/black/audit/:execution_id` | `Ops.BlackOpsAuditLive` | :show |
| GET | `/ops/black/vault` | `Ops.EvidenceVaultLive` | :index |
| GET | `/ops/black/oversight` | `Ops.OversightBoardLive` | :index |

### Enterprise
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/enterprise` | `EnterpriseConsolidationLive` | :index |
| GET | `/enterprise/consolidation` | `EnterpriseConsolidationLive` | :index |
| GET | `/enterprise/financial` | `EnterpriseFinancialLive` | :index |
| GET | `/enterprise/financial/:id` | `EnterpriseFinancialLive` | :show |
| GET | `/enterprise/revenue` | `EnterpriseRevenueLive` | :index |
| GET | `/enterprise/revenue/:tab` | `EnterpriseRevenueLive` | :index |
| GET | `/enterprise/revenue/streams/:stream_id` | `EnterpriseRevenueStreamLive` | :show |
| GET | `/enterprise/revenue/metrics/:metric_id` | `EnterpriseRevenueMetricLive` | :show |
| GET | `/enterprise/revenue/forecasts/:model_id` | `EnterpriseRevenueForecastLive` | :show |
| GET | `/enterprise/revenue/cohorts/:cohort_id` | `EnterpriseRevenueCohortLive` | :show |
| GET | `/enterprise/revenue/channels/:channel_id` | `EnterpriseRevenueChannelLive` | :show |
| GET | `/enterprise/risk` | `EnterpriseRiskLive` | :index |
| GET | `/enterprise/risk/:tab` | `EnterpriseRiskLive` | :show |
| GET | `/enterprise/market` | `EnterpriseMarketLive` | :index |
| GET | `/enterprise/market/segments/:segment` | `EnterpriseMarketLive` | :segment_detail |
| GET | `/enterprise/market/competitors/:competitor` | `EnterpriseMarketLive` | :competitor_detail |
| GET | `/enterprise/market/trends/:trend` | `EnterpriseMarketLive` | :trend_detail |
| GET | `/enterprise/market/regions/:region` | `EnterpriseMarketLive` | :region_detail |
| GET | `/enterprise/market/analysis/:type` | `EnterpriseMarketLive` | :analysis_detail |
| GET | `/enterprise/dependencies` | `EnterpriseDependenciesLive` | :index |
| GET | `/enterprise-intelligence/:target` | `EnterpriseIntelligenceLive` | :index |
| GET | `/financial-intelligence/:target` | `FinancialIntelligenceLive` | :index |

### Agents
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/agents/monitoring` | `AgentMonitoringLive` | :index |
| GET | `/agents/management` | `AgentManagementLive` | :index |
| GET | `/agents/coordination` | `AgentCoordinationLive` | :index |
| GET | `/agents/performance` | `AgentPerformanceLive` | :index |
| GET | `/agents` | `AgentRegistryLive` | :index |
| GET | `/agent-builder` | `AgentBuilderLive` | :index |
| GET | `/agents/:id` | `AgentRegistryLive` | :show |

### AI Assistant
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/ai-assistant` | `AiAssistantLive` | :index |

### Societies
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/societies` | `SocietiesDashboardLive` | :index |
| GET | `/societies/:tab` | `SocietiesDashboardLive` | :tab |
| GET | `/societies/detail` | `Societies.IndexLive` | :index |
| GET | `/societies/detail/:id` | `Societies.ShowLive` | :show |
| GET | `/societies/:society_id/room` | `Societies.SocietyLive` | :show |
| GET | `/societies/:id/investigations` | `Societies.InvestigationLive` | :index |
| GET | `/societies/:id/investigations/:investigation_id` | `Societies.InvestigationLive` | :show |

### Misc
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/eliminator` | `EliminatorLive` | :index |
| GET | `/claude-import` | `ClaudeImportLive` | :index |
| GET | `/database/performance` | `Admin.DatabasePerformanceLive` | :index |
| GET | `/ab-results` | `AbResultsLive` | :index |
| GET | `/crawler` | `CrawlerLive` | :index |
| GET | `/czech-crawler` | `CzechCrawlerLive` | :index |
| GET | `/playground` | `CognitivePlaygroundLive` | :index |
| GET | `/playground/:panel` | `CognitivePlaygroundLive` | :panel |
| GET | `/multi-agent-chat` | `MultiAgentChatLive` | :index |

### Labs
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/labs` | `Labs.IndexLive` | :index |
| GET | `/labs/new` | `Labs.NewLive` | :new |
| GET | `/labs/:id` | `Labs.ShowLive` | :show |
| GET | `/labs/:id/sessions` | `Labs.SessionsLive` | :sessions |

### Apps
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/apps` | `Apps.AppsLive` | :index |
| GET | `/apps/:slug` | `Apps.AppLive` | :show |

### Settings
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/settings/system` | `SettingsSystemLive` | :index |
| GET | `/settings/users` | `SettingsUsersLive` | :index |
| GET | `/settings/security` | `SettingsSecurityLive` | :index |
| GET | `/settings/security/mfa` | `Auth.MfaSetupLive` | :index |
| GET | `/settings/llm-providers` | `SettingsLlmProvidersLive` | :index |

### Route Status
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/routes/status` | `RouteStatusLive` | :index |

### API Documentation
| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/docs/api` | `RedirectController` | :api_docs |

---

## 6. ADMIN ROUTES (`:secure_authenticated_browser` pipeline)

| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/admin/` | `Admin.UnifiedConsoleLive` | :index |
| GET | `/admin/console` | `Admin.UnifiedConsoleLive` | :index |
| GET | `/admin/console/:view` | `Admin.UnifiedConsoleLive` | :view |
| GET | `/admin/deploy` | `Admin.DeployLive` | :index |
| GET | `/admin/traits` | `Admin.TraitsLive` | :index |
| GET | `/admin/modalities` | `Admin.ModalitiesLive` | :index |
| GET | `/admin/quality-gates` | `Admin.QualityGatesLive` | :index |
| GET | `/admin/hygiene` | `Admin.HygieneLive` | :index |
| GET | `/admin/rollout` | `Admin.RolloutLive` | :index |
| GET | `/admin/chaos` | `Admin.ChaosLive` | :index |
| GET | `/admin/observability` | `Admin.ObservabilityLive` | :index |
| GET | `/admin/llm-pvm-repl` | `Admin.LlmPvmReplLive` | :index |
| GET | `/admin/ops` | `Admin.OpsLive` | :index |
| GET | `/admin/intelligence-export` | `Admin.IntelligenceExportLive` | :index |
| GET | `/admin/intelligence-export/history` | `Admin.IntelligenceExportLive` | :history |
| GET | `/admin/intelligence-export/preview/:export_id` | `Admin.IntelligenceExportLive` | :preview |

---

## 7. PUBLIC API ROUTES (`:secure_api` pipeline)

### OpenAPI
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/openapi` | `OpenApiSpex.Plug.RenderSpec` | [] |

### SwaggerUI
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/swaggerui/` | `SwaggerUIController` | :index |

### Health & Metrics
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/health` | `ApiController` | :health |
| GET | `/api/metrics` | `ApiController` | :metrics |

### Reports Download
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/reports/:investigation_id/download.pdf` | `ReportController` | :download_pdf |
| GET | `/api/reports/:investigation_id/preview` | `ReportController` | :preview_html |

### Authentication API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/api/auth/login` | `API.AuthController` | :login |
| POST | `/api/auth/refresh` | `API.AuthController` | :refresh |
| POST | `/api/auth/logout` | `API.AuthController` | :logout |

### CI/CD Metrics
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/ci/metrics` | `CIMetricsController` | :index |
| GET | `/api/ci/metrics/lead_time` | `CIMetricsController` | :lead_time |
| GET | `/api/ci/metrics/mttr` | `CIMetricsController` | :mttr |
| GET | `/api/ci/metrics/cache` | `CIMetricsController` | :cache |
| GET | `/api/ci/metrics/flaky_tests` | `CIMetricsController` | :flaky_tests |
| GET | `/api/ci/metrics/deployment_success` | `CIMetricsController` | :deployment_success |
| GET | `/api/ci/metrics/change_failure` | `CIMetricsController` | :change_failure |
| GET | `/api/ci/metrics/health` | `CIMetricsController` | :health |
| POST | `/api/ci/deployments` | `CIMetricsController` | :record_deployment |

### Flowbite API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/api/flowbite/generate` | `FlowbiteController` | :generate |
| POST | `/api/flowbite/enhance` | `FlowbiteController` | :enhance |
| GET | `/api/flowbite/components` | `FlowbiteController` | :list_components |
| GET | `/api/flowbite/knowledge` | `FlowbiteController` | :get_knowledge |
| GET | `/api/flowbite/health` | `FlowbiteController` | :health |

### MCP Public API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/mcp/describe` | `McpController` | :describe |
| GET | `/api/mcp/state` | `McpController` | :state |
| GET | `/api/mcp/tools` | `McpController` | :list_tools |
| POST | `/api/mcp/exec` | `McpController` | :exec |
| GET | `/api/mcp/events` | `McpController` | :events |
| GET | `/api/mcp/agents/health` | `MCPAgentController` | :health |
| GET | `/api/mcp/storage/health` | `ApiController` | :health |
| GET | `/api/mcp/analytics/health` | `ApiController` | :health |
| GET | `/api/mcp/osint/health` | `ApiController` | :health |

### Mirror Diagnostic
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| * | `/api/mirror/echo` | `MirrorController` | :echo |
| GET | `/api/mirror/stream` | `MirrorController` | :stream |

### Billing Health
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/billing/health` | `BillingHealthController` | :health |
| GET | `/api/billing/health/supervisor` | `BillingHealthController` | :supervisor_status |

---

## 8. MCP PROTECTED API ROUTES (`:mcp_protected` pipeline)

### MCP Core
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/mcp/manifest.json` | `MCPProtocolController` | :describe |
| GET | `/mcp/describe` | `MCPProtocolController` | :describe |
| GET | `/mcp/state` | `MCPProtocolController` | :state |
| GET | `/mcp/tools` | `MCPProtocolController` | :tools |
| POST | `/mcp/exec` | `MCPProtocolController` | :exec |
| GET | `/mcp/events` | `MCPProtocolController` | :events |
| GET | `/mcp/stream` | `MCPProtocolController` | :stream |
| POST | `/mcp/jsonrpc` | `MCPProtocolController` | :jsonrpc |

### MCP PubSub
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/handshake` | `MCPPubSubController` | :handshake |
| POST | `/mcp/pub` | `MCPPubSubController` | :pub |
| POST | `/mcp/sub` | `MCPPubSubController` | :sub |
| POST | `/mcp/unsub` | `MCPPubSubController` | :unsub |
| GET | `/mcp/resources` | `MCPPubSubController` | :resources |

### MCP Blackboard
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/blackboard/put` | `MCPBlackboardController` | :blackboard_put |
| GET | `/mcp/blackboard/get` | `MCPBlackboardController` | :blackboard_get |
| POST | `/mcp/blackboard/query` | `MCPBlackboardController` | :blackboard_query |
| GET | `/mcp/blackboard/health` | `MCPBlackboardController` | :health |

### MCP Agent
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/agent/invoke` | `MCPAgentController` | :agent_invoke |
| GET | `/mcp/agent/list` | `MCPAgentController` | :agent_list |
| GET | `/mcp/agent/get` | `MCPAgentController` | :agent_get |

### MCP Chat
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/chat/post` | `MCPChatController` | :chat_post |

### MCP Diagnostics
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/diag/compile_scan` | `MCPDiagnosticsController` | :compile_scan |
| POST | `/mcp/diag/credo_scan` | `MCPDiagnosticsController` | :credo_scan |
| POST | `/mcp/diag/tests_run` | `MCPDiagnosticsController` | :tests_run |
| POST | `/mcp/diag/routes_snapshot` | `MCPDiagnosticsController` | :routes_snapshot |
| POST | `/mcp/diag/routes_coverage` | `MCPDiagnosticsController` | :routes_coverage |
| POST | `/mcp/diag/routes_scaffold` | `MCPDiagnosticsController` | :routes_scaffold |
| GET | `/mcp/health` | `MCPDiagnosticsController` | :health |

### MCP Validation
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/mcp/validation/` | `API.ValidationController` | :create |
| GET | `/mcp/validation/:session_id` | `API.ValidationController` | :show |
| GET | `/mcp/validation/sessions/active` | `API.ValidationController` | :sessions |
| GET | `/mcp/validation/health/status` | `API.ValidationController` | :health |

---

## 9. PROTECTED API ROUTES (`:secure_sse_protected_api` pipeline)

### Adapters
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/adapters` | `ApiController` | :adapters |
| GET | `/api/adapters/:id/health` | `ApiController` | :adapter_health |

### Observability
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/observability/metrics` | `ObservabilityController` | :get_metrics |
| GET | `/api/observability/health` | `ObservabilityController` | :get_health |
| GET | `/api/observability/alerts` | `ObservabilityController` | :list_alerts |
| POST | `/api/observability/alerts` | `ObservabilityController` | :create_alert_rule |
| POST | `/api/observability/alerts/:alert_id/acknowledge` | `ObservabilityController` | :acknowledge_alert |
| GET | `/api/observability/circuit-breakers` | `ObservabilityController` | :get_circuit_breakers |
| GET | `/api/observability/performance` | `ObservabilityController` | :get_performance |
| GET | `/api/observability/metrics/export` | `ObservabilityController` | :export_metrics |

### Chart Data
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/chart-data/realtime` | `ChartDataController` | :realtime |
| GET | `/api/chart-data/system-health` | `ChartDataController` | :system_health |
| GET | `/api/chart-data/adapter-performance` | `ChartDataController` | :adapter_performance |
| GET | `/api/chart-data/operations-analytics` | `ChartDataController` | :operations_analytics |
| GET | `/api/chart-data/latency-analytics` | `ChartDataController` | :latency_analytics |
| GET | `/api/chart-data/historical` | `ChartDataController` | :historical |
| GET | `/api/chart-data/capacity-planning` | `ChartDataController` | :capacity_planning |
| GET | `/api/chart-data/migration-metrics` | `ChartDataController` | :migration_metrics |
| GET | `/api/chart-data/health-summary` | `ChartDataController` | :health_summary |
| GET | `/api/chart-data/adapter/:adapter_name` | `ChartDataController` | :adapter_detail |
| POST | `/api/chart-data/webhook` | `ChartDataController` | :webhook |

### Queue Export
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/queue/export.json` | `PromptQueueExportController` | :export_json |
| GET | `/api/queue/export.csv` | `PromptQueueExportController` | :export_csv |

### Mycelium
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/mycelium/status` | `MyceliumApiController` | :status |
| POST | `/api/mycelium/propagate` | `MyceliumApiController` | :propagate |
| GET | `/api/mycelium/patterns` | `MyceliumApiController` | :patterns |
| POST | `/api/mycelium/heal` | `MyceliumApiController` | :heal |
| GET | `/api/mycelium/health` | `MyceliumApiController` | :health |
| POST | `/api/mycelium/sync` | `MyceliumApiController` | :sync |

### Knowledge API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/knowledge/agents/search` | `KnowledgeApiController` | :search_agents |
| GET | `/api/knowledge/agents/:name` | `KnowledgeApiController` | :get_agent |
| GET | `/api/knowledge/commands/search` | `KnowledgeApiController` | :search_commands |
| GET | `/api/knowledge/commands/:name` | `KnowledgeApiController` | :get_command |
| GET | `/api/knowledge/docs/search` | `KnowledgeApiController` | :search_docs |
| GET | `/api/knowledge/search` | `KnowledgeApiController` | :global_search |
| GET | `/api/knowledge/analytics` | `KnowledgeApiController` | :analytics |

### Prompt Library API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/v1/prompts/` | `PromptApiController` | :index |
| POST | `/api/v1/prompts/` | `PromptApiController` | :create |
| GET | `/api/v1/prompts/:id` | `PromptApiController` | :show |
| PUT | `/api/v1/prompts/:id` | `PromptApiController` | :update |
| DELETE | `/api/v1/prompts/:id` | `PromptApiController` | :delete |
| POST | `/api/v1/prompts/:id/test` | `PromptApiController` | :test |
| POST | `/api/v1/prompts/:id/execute` | `PromptApiController` | :execute |
| GET | `/api/v1/prompts/:id/versions` | `PromptApiController` | :versions |
| GET | `/api/v1/prompts/:id/versions/:version` | `PromptApiController` | :show_version |
| POST | `/api/v1/prompts/:id/versions` | `PromptApiController` | :create_version |
| GET | `/api/v1/prompts/:id/analytics` | `PromptApiController` | :analytics |

### OSINT API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/osint/reports` | `OsintApiController` | :list_reports |
| GET | `/api/osint/reports/:id` | `OsintApiController` | :get_report |
| GET | `/api/osint/reports/:id/status` | `OsintApiController` | :get_status |
| PUT | `/api/osint/reports/:id` | `OsintApiController` | :update_report |
| DELETE | `/api/osint/reports/:id` | `OsintApiController` | :delete_report |
| GET | `/api/osint/reports/:id/export/:format` | `OsintApiController` | :export_report |
| POST | `/api/osint/analyze/:type` | `OsintApiController` | :start_analysis |
| GET | `/api/osint/eu/providers` | `EuOsintProviderApiController` | :list_providers |
| GET | `/api/osint/eu/providers/:id` | `EuOsintProviderApiController` | :get_provider |
| POST | `/api/osint/eu/providers/:id/test` | `EuOsintProviderApiController` | :test_provider |
| GET | `/api/osint/eu/providers/:id/metrics` | `EuOsintProviderApiController` | :get_metrics |
| GET | `/api/osint/eu/providers/:id/health` | `EuOsintProviderApiController` | :health_check |

### Report Export
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/reports/:report_id/export` | `ReportExportController` | :export |

### Czech Legal Cache
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/czech-legal-cache/` | `API.CzechLegalCacheController` | :index |
| GET | `/api/czech-legal-cache/by-key/:cache_key` | `API.CzechLegalCacheController` | :show_by_key |
| GET | `/api/czech-legal-cache/:id` | `API.CzechLegalCacheController` | :show |
| POST | `/api/czech-legal-cache/` | `API.CzechLegalCacheController` | :create |
| POST | `/api/czech-legal-cache/upsert` | `API.CzechLegalCacheController` | :upsert |
| PUT | `/api/czech-legal-cache/:id` | `API.CzechLegalCacheController` | :update |
| DELETE | `/api/czech-legal-cache/:id` | `API.CzechLegalCacheController` | :delete |
| GET | `/api/czech-legal-cache/search` | `API.CzechLegalCacheController` | :search |
| GET | `/api/czech-legal-cache/stats/statistics` | `API.CzechLegalCacheController` | :statistics |
| GET | `/api/czech-legal-cache/stats/top-accessed` | `API.CzechLegalCacheController` | :top_accessed |
| GET | `/api/czech-legal-cache/stats/recently-accessed` | `API.CzechLegalCacheController` | :recently_accessed |
| POST | `/api/czech-legal-cache/management/evict-expired` | `API.CzechLegalCacheController` | :evict_expired |
| POST | `/api/czech-legal-cache/management/evict-stale` | `API.CzechLegalCacheController` | :evict_stale |
| POST | `/api/czech-legal-cache/management/auto-promote` | `API.CzechLegalCacheController` | :auto_promote |
| POST | `/api/czech-legal-cache/management/:id/promote` | `API.CzechLegalCacheController` | :promote |
| POST | `/api/czech-legal-cache/management/:id/refresh` | `API.CzechLegalCacheController` | :refresh |

### Agent Registry API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/agents/` | `AgentRegistryController` | :index |
| GET | `/api/agents/stats` | `AgentRegistryController` | :stats |
| GET | `/api/agents/classifications` | `AgentRegistryController` | :classifications |
| GET | `/api/agents/health` | `AgentRegistryController` | :health |
| GET | `/api/agents/:id` | `AgentRegistryController` | :show |

### Investigations API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/api/investigations` | `Api.InvestigationsController` | :create |
| GET | `/api/investigations/:id` | `Api.InvestigationsController` | :show |

### MCP API (protected version)
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/mcp/describe` | `MCPProtocolController` | :describe |
| GET | `/api/mcp/state` | `MCPProtocolController` | :state |
| GET | `/api/mcp/tools` | `MCPProtocolController` | :tools |
| POST | `/api/mcp/exec` | `MCPProtocolController` | :exec |
| GET | `/api/mcp/events` | `MCPProtocolController` | :events |
| POST | `/api/mcp/jsonrpc` | `MCPProtocolController` | :jsonrpc |
| POST | `/api/mcp/handshake` | `MCPPubSubController` | :handshake |
| POST | `/api/mcp/pub` | `MCPPubSubController` | :pub |
| POST | `/api/mcp/sub` | `MCPPubSubController` | :sub |
| POST | `/api/mcp/unsub` | `MCPPubSubController` | :unsub |
| GET | `/api/mcp/resources` | `MCPPubSubController` | :resources |
| POST | `/api/mcp/blackboard/put` | `MCPBlackboardController` | :blackboard_put |
| GET | `/api/mcp/blackboard/get` | `MCPBlackboardController` | :blackboard_get |
| POST | `/api/mcp/blackboard/query` | `MCPBlackboardController` | :blackboard_query |
| POST | `/api/mcp/agent/invoke` | `MCPAgentController` | :agent_invoke |
| GET | `/api/mcp/agent/list` | `MCPAgentController` | :agent_list |
| GET | `/api/mcp/agent/get` | `MCPAgentController` | :agent_get |
| POST | `/api/mcp/chat/post` | `MCPChatController` | :chat_post |
| POST | `/api/mcp/diag/compile_scan` | `MCPDiagnosticsController` | :compile_scan |
| POST | `/api/mcp/diag/credo_scan` | `MCPDiagnosticsController` | :credo_scan |
| POST | `/api/mcp/diag/tests_run` | `MCPDiagnosticsController` | :tests_run |
| GET | `/api/mcp/health` | `MCPDiagnosticsController` | :health |

### MCP v1 API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/mcp/v1/describe` | `MCPProtocolController` | :describe |
| GET | `/api/mcp/v1/state` | `MCPProtocolController` | :state |
| GET | `/api/mcp/v1/tools` | `MCPProtocolController` | :tools |
| POST | `/api/mcp/v1/exec` | `MCPProtocolController` | :exec |
| GET | `/api/mcp/v1/events` | `MCPProtocolController` | :events |
| POST | `/api/mcp/v1/jsonrpc` | `MCPProtocolController` | :jsonrpc |
| POST | `/api/mcp/v1/handshake` | `MCPPubSubController` | :handshake |
| POST | `/api/mcp/v1/pub` | `MCPPubSubController` | :pub |
| POST | `/api/mcp/v1/sub` | `MCPPubSubController` | :sub |
| POST | `/api/mcp/v1/unsub` | `MCPPubSubController` | :unsub |
| GET | `/api/mcp/v1/resources` | `MCPPubSubController` | :resources |
| POST | `/api/mcp/v1/blackboard/put` | `MCPBlackboardController` | :blackboard_put |
| GET | `/api/mcp/v1/blackboard/get` | `MCPBlackboardController` | :blackboard_get |
| POST | `/api/mcp/v1/blackboard/query` | `MCPBlackboardController` | :blackboard_query |
| POST | `/api/mcp/v1/agent/invoke` | `MCPAgentController` | :agent_invoke |
| GET | `/api/mcp/v1/agent/list` | `MCPAgentController` | :agent_list |
| GET | `/api/mcp/v1/agent/get` | `MCPAgentController` | :agent_get |
| POST | `/api/mcp/v1/chat/post` | `MCPChatController` | :chat_post |

### Societies API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/societies/` | `SocietiesApiController` | :index |
| POST | `/api/societies/` | `SocietiesApiController` | :create |
| GET | `/api/societies/:id` | `SocietiesApiController` | :show |
| PUT | `/api/societies/:id` | `SocietiesApiController` | :update |
| DELETE | `/api/societies/:id` | `SocietiesApiController` | :delete |
| GET | `/api/societies/:id/members` | `SocietiesApiController` | :list_members |
| POST | `/api/societies/:id/members` | `SocietiesApiController` | :add_member |
| DELETE | `/api/societies/:id/members/:agent_id` | `SocietiesApiController` | :remove_member |
| GET | `/api/societies/:id/tasks` | `SocietiesApiController` | :list_tasks |
| POST | `/api/societies/:id/investigations` | `SocietiesApiController` | :start_investigation |
| GET | `/api/societies/:id/investigations/:investigation_id` | `SocietiesApiController` | :get_investigation |
| POST | `/api/societies/:id/runtime/start` | `SocietiesApiController` | :start_runtime |
| POST | `/api/societies/:id/runtime/stop` | `SocietiesApiController` | :stop_runtime |
| GET | `/api/societies/:id/runtime/status` | `SocietiesApiController` | :runtime_status |

### Admin Deploy API
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/admin/deploy/deployments` | `Admin.DeployController` | :list_deployments |
| POST | `/api/admin/deploy/deployments` | `Admin.DeployController` | :create_deployment |
| PUT | `/api/admin/deploy/deployments/:deployment_id` | `Admin.DeployController` | :update_deployment |
| POST | `/api/admin/deploy/rollback` | `Admin.DeployController` | :trigger_rollback |
| GET | `/api/admin/deploy/status` | `Admin.DeployController` | :get_pipeline_status |

### Audit Export
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/audit/export` | `API.AuditController` | :export |

### Intel Export
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/intel-export/` | `IntelExportController` | :index |
| GET | `/api/intel-export/:id` | `IntelExportController` | :show |
| GET | `/api/intel-export/:id/download` | `IntelExportController` | :download |
| GET | `/api/intel-export/:id/status` | `IntelExportController` | :status |
| GET | `/api/intel-export/:id/preview` | `IntelExportController` | :preview |
| POST | `/api/intel-export/` | `IntelExportController` | :create |
| DELETE | `/api/intel-export/:id` | `IntelExportController` | :delete |

### Docs Health
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/docs/health` | `Docs.HealthController` | :get_health_report |
| POST | `/api/docs/health/validate` | `Docs.HealthController` | :run_validation |
| GET | `/api/docs/health/export` | `Docs.HealthController` | :export_health_report |

### Health Ready
| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/health/ready` | `Admin.DeployController` | :get_health_ready |

---

## 10. CER API ROUTES (`:cer_api` pipeline)

| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/cer/health` | `API.CerController` | :health |
| POST | `/api/cer/screen` | `API.CerController` | :screen |
| POST | `/api/cer/screen/batch` | `API.CerController` | :screen_batch |
| GET | `/api/cer/screenings/:id` | `API.CerController` | :get_screening |
| POST | `/api/cer/vet` | `API.CerController` | :vet |
| GET | `/api/cer/vettings/:ico` | `API.CerController` | :get_vetting |
| POST | `/api/cer/risk` | `API.CerController` | :assess_risk |
| GET | `/api/cer/reports` | `API.CerController` | :list_reports |
| POST | `/api/cer/reports` | `API.CerController` | :generate_report |
| GET | `/api/cer/reports/:id` | `API.CerController` | :get_report |
| DELETE | `/api/cer/reports/:id` | `API.CerController` | :delete_report |
| GET | `/api/cer/reports/:id/status` | `API.CerController` | :get_report_status |
| GET | `/api/cer/reports/:id/download/:format` | `API.CerController` | :download_report |

---

## 11. WEBHOOK ROUTES (`:webhook` / `:api` pipeline)

| Method | Path | Controller | Action |
|--------|------|------------|--------|
| POST | `/api/billing/webhooks/stripe` | `Billing.WebhookController` | :handle_event |
| POST | `/webhooks/stripe` | `StripeWebhookController` | :handle_webhook |

---

## 12. DEVELOPMENT ROUTES (dev only)

| Method | Path | LiveView/Controller | Action |
|--------|------|---------------------|--------|
| GET | `/dev/dashboard` | LiveDashboard | N/A |
| GET | `/dev/mailbox` | Plug.Swoosh.MailboxPreview | N/A |
| GET | `/dev/mirror` | `MirrorLive` | :index |
| GET | `/dev/code` | `DevCodeLive` | :index |

---

## 13. CATCH-ALL ROUTE

| Method | Path | Controller | Action |
|--------|------|------------|--------|
| * | `/*path` | `ErrorController` | :not_found |

---

## Route Count Summary

| Category | Count |
|----------|-------|
| Public Landing Pages | 10 |
| Public OSINT Demo | 3 |
| Authentication | 10 |
| Monitoring | 2 |
| Authenticated LiveView | 250+ |
| Admin LiveView | 16 |
| Public API | 45+ |
| MCP Protected API | 30+ |
| Protected API | 120+ |
| CER API | 13 |
| Webhooks | 2 |
| Development | 4 |
| **TOTAL** | **380+** |

---

*Generated by Router Analysis Script*
*Last Updated: 2025-12-09*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
