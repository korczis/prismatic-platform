---
"name": "integrate"
"description": "Integration planning and execution for legacy systems with anti-corruption layers and migration strategies for seamless system modernization"
"argument-hint": "[LEGACY-COMPONENT] [INTEGRATION-STRATEGY]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "system-integration"
"classification": "LEGACY_INTEGRATION"
"operational-authority": "Multi-Agent Integration Specialists + Legacy System Experts"
"mission-type": "Legacy System Integration with Strategic Migration Planning"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "INTEGRATION PLAN + ANTI-CORRUPTION LAYERS + MIGRATION STRATEGY + IMPLEMENTATION ROADMAP + RISK MITIGATION"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "30-90 minutes"
"success-metrics": "Integration strategy defined, migration plan created, anti-corruption layers designed, implementation roadmap established"
"quality-gates": "Integration feasibility validation, migration safety assessment, anti-corruption layer design verification, implementation timeline verification"
"agent-fallbacks": "legacy-integration-specialist, elixir-core-specialist, consolidation-architect"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-integrations-first"
"batch-processing": "false"
"parallel-execution": "true"
"model": "claude-sonnet-4-20250514"
---

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/integrate`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# 🔗 /integrate - Legacy Integration Command

| Attribute | Value |
|-----------|-------|
| **Classification** | LEGACY INTEGRATION |
| **Operational Authority** | Multi-Agent Integration Specialists |
| **Mission Type** | Legacy System Integration |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | INTEGRATION PLAN + MIGRATION STRATEGY |

Strategic integration planning and execution for legacy systems with comprehensive migration strategies and anti-corruption layer design.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Legacy Component** | $1 (component or system to integrate) |
| **Integration Strategy** | $2 (anti-corruption-layer\|strangler-fig\|adapter-pattern\|full-migration) |
| **Agent Discovery** | AUTOMATIC (integration + domain experts) |
| **Integration Approach** | STRATEGIC (risk-managed migration) |
| **Output Format** | Plans, patterns, code examples, roadmaps |

## Command Workflow

```
USER INPUT: /integrate "legacy-auth-system" "anti-corruption-layer"
    ↓
PHASE 1: LEGACY SYSTEM ANALYSIS
    ├── Legacy system architecture assessment
    ├── Data model analysis
    ├── API surface discovery
    ├── Integration point identification
    └── Risk assessment
    ↓
PHASE 2: INTEGRATION TEAM ASSEMBLY
    ├── Discover integration specialists
    ├── Select domain experts
    ├── Include architecture advisors
    ├── Add migration specialists
    └── Form integration council
    ↓
PHASE 3: INTEGRATION STRATEGY DESIGN
    ├── Pattern selection and customization
    ├── Anti-corruption layer design
    ├── Data transformation planning
    ├── API adaptation strategy
    └── Integration boundaries definition
    ↓
PHASE 4: MIGRATION PLANNING
    ├── Phased migration strategy
    ├── Risk mitigation planning
    ├── Rollback procedures
    ├── Data migration strategy
    └── Testing and validation planning
    ↓
PHASE 5: IMPLEMENTATION DESIGN
    ├── Technical implementation plan
    ├── Code structure design
    ├── Configuration management
    ├── Monitoring and observability
    └── Performance optimization
    ↓
PHASE 6: EXECUTION ROADMAP
    ├── Implementation phases
    ├── Timeline and milestones
    ├── Resource requirements
    ├── Success criteria
    └── Deliverable: Complete integration package
```

## Agent Discovery Algorithm

**Integration Team Selection**:

1. **Integration Expertise** (45%):
   - Always include: legacy-integration-specialist (lead)
   - Migration patterns → migration-orchestration-specialist
   - Architecture design → consolidation-architect
   - System analysis → repository-analysis-expert

2. **Domain Matching** (35%):
   - "auth" → security specialists, identity management experts
   - "database" → database-core-specialist, storage experts
   - "api" → backend specialists, API gateway experts
   - "frontend" → frontend specialists, UI migration experts

3. **Technical Patterns** (20%):
   - Anti-corruption layers → DDD experts
   - Strangler fig → architectural evolution specialists
   - Data migration → data engineering specialists
   - Performance → optimization experts

## Integration Patterns

### 1. Anti-Corruption Layer Pattern

**Purpose**: Protect new system from legacy system's design flaws and complexity

```bash
/integrate "legacy-user-management" "anti-corruption-layer"
```

**Anti-Corruption Layer Design**:

```elixir
defmodule PrismaticIntegration.LegacyUserAdapter do
  @moduledoc """
  Anti-corruption layer for legacy user management system

  Translates between legacy user concepts and modern Prismatic user model,
  preventing legacy design decisions from contaminating the new system.
  """

  @behaviour PrismaticAuth.UserProvider

  defstruct [:legacy_client, :cache, :translation_rules]

  def new(config) do
    %__MODULE__{
      legacy_client: LegacyUserClient.new(config),
      cache: :ets.new(:user_cache, [:set, :public, :named_table]),
      translation_rules: load_translation_rules()
    }
  end

  @impl PrismaticAuth.UserProvider
  def get_user(adapter, user_id) when is_binary(user_id) do
    case :ets.lookup(adapter.cache, user_id) do
      [{^user_id, cached_user}] ->
        {:ok, cached_user}

      [] ->
        with {:ok, legacy_user} <- fetch_legacy_user(adapter, user_id),
             {:ok, modern_user} <- transform_legacy_user(legacy_user) do
          :ets.insert(adapter.cache, {user_id, modern_user})
          {:ok, modern_user}
        end
    end
  end

  @impl PrismaticAuth.UserProvider
  def authenticate_user(adapter, credentials) do
    with {:ok, legacy_session} <- LegacyAuth.authenticate(adapter.legacy_client, credentials),
         {:ok, modern_session} <- transform_legacy_session(legacy_session) do
      {:ok, modern_session}
    else
      {:error, :invalid_credentials} -> {:error, :authentication_failed}
      {:error, :account_locked} -> {:error, :account_locked}
      error -> {:error, {:integration_error, error}}
    end
  end

  # Private transformation functions
  defp fetch_legacy_user(adapter, user_id) do
    # Handle legacy ID format conversion
    legacy_id = convert_modern_id_to_legacy(user_id)

    case LegacyUserClient.get_user(adapter.legacy_client, legacy_id) do
      {:ok, legacy_user} -> {:ok, legacy_user}
      {:error, :not_found} -> {:error, :user_not_found}
      {:error, reason} -> {:error, {:legacy_system_error, reason}}
    end
  end

  defp transform_legacy_user(legacy_user) do
    # Transform legacy user structure to modern format
    modern_user = %PrismaticAuth.User{
      id: convert_legacy_id_to_modern(legacy_user.user_id),
      email: normalize_email(legacy_user.email_address),
      username: legacy_user.login_name,
      display_name: build_display_name(legacy_user),
      roles: transform_legacy_roles(legacy_user.user_roles),
      profile: transform_legacy_profile(legacy_user),
      preferences: transform_legacy_preferences(legacy_user.settings),

      # Handle legacy-specific fields
      metadata: %{
        legacy_id: legacy_user.user_id,
        migrated_at: DateTime.utc_now(),
        legacy_last_login: parse_legacy_date(legacy_user.last_login_date)
      }
    }

    {:ok, modern_user}
  end

  defp transform_legacy_roles(legacy_roles) when is_list(legacy_roles) do
    # Map legacy role names to modern role structure
    role_mapping = %{
      "ADMIN" => :admin,
      "USER" => :user,
      "POWER_USER" => :advanced_user,
      "READONLY" => :viewer
    }

    Enum.map(legacy_roles, fn legacy_role ->
      %PrismaticAuth.Role{
        name: Map.get(role_mapping, legacy_role.role_name, :user),
        permissions: map_legacy_permissions(legacy_role.permissions),
        scope: determine_role_scope(legacy_role)
      }
    end)
  end

  defp normalize_email(email_address) when is_binary(email_address) do
    email_address
    |> String.trim()
    |> String.downcase()
  end

  defp build_display_name(legacy_user) do
    # Legacy system stores first/last name separately
    first_name = legacy_user.first_name || ""
    last_name = legacy_user.last_name || ""

    case String.trim("#{first_name} #{last_name}") do
      "" -> legacy_user.login_name
      display_name -> display_name
    end
  end

  defp convert_legacy_id_to_modern(legacy_id) when is_integer(legacy_id) do
    # Convert legacy integer IDs to UUIDs
    # Use deterministic UUID generation for consistency
    namespace = "6ba7b810-9dad-11d1-80b4-00c04fd430c8"
    UUID.uuid5(namespace, Integer.to_string(legacy_id))
  end
end
```

**Integration Configuration**:
```elixir
# config/config.exs
config :prismatic_auth,
  user_provider: {
    PrismaticIntegration.LegacyUserAdapter,
    [
      legacy_api_url: "https://legacy-system.company.com/api",
      api_key: {:system, "LEGACY_API_KEY"},
      timeout: 30_000,
      cache_ttl: 300,  # 5 minutes
      retry_attempts: 3
    ]
  }
```

---

### 2. Strangler Fig Pattern

**Purpose**: Gradually replace legacy system by growing new functionality around it

```bash
/integrate "legacy-billing-system" "strangler-fig"
```

**Strangler Fig Implementation**:

```elixir
defmodule PrismaticIntegration.BillingStranglerFig do
  @moduledoc """
  Strangler Fig pattern implementation for billing system migration

  Gradually routes billing operations to new system while maintaining
  legacy system compatibility during transition.
  """

  @behaviour PrismaticBilling.BillingProvider

  defstruct [:routing_rules, :legacy_client, :modern_billing, :feature_flags]

  def new(config) do
    %__MODULE__{
      routing_rules: load_routing_rules(),
      legacy_client: LegacyBillingClient.new(config.legacy),
      modern_billing: PrismaticBilling.new(config.modern),
      feature_flags: FeatureFlags.new(config.feature_flags)
    }
  end

  @impl PrismaticBilling.BillingProvider
  def create_invoice(adapter, invoice_params) do
    case determine_billing_route(adapter, :create_invoice, invoice_params) do
      :legacy ->
        create_legacy_invoice(adapter, invoice_params)

      :modern ->
        create_modern_invoice(adapter, invoice_params)

      :dual_write ->
        # Write to both systems for safety during migration
        create_dual_write_invoice(adapter, invoice_params)
    end
  end

  @impl PrismaticBilling.BillingProvider
  def get_invoice(adapter, invoice_id) do
    case determine_billing_route(adapter, :get_invoice, %{invoice_id: invoice_id}) do
      :legacy ->
        get_legacy_invoice(adapter, invoice_id)

      :modern ->
        get_modern_invoice(adapter, invoice_id)

      :smart_lookup ->
        # Try modern first, fallback to legacy
        case get_modern_invoice(adapter, invoice_id) do
          {:ok, invoice} -> {:ok, invoice}
          {:error, :not_found} -> get_legacy_invoice(adapter, invoice_id)
          error -> error
        end
    end
  end

  # Routing decision engine
  defp determine_billing_route(adapter, operation, params) do
    routing_context = %{
      operation: operation,
      customer_id: extract_customer_id(params),
      invoice_date: extract_invoice_date(params),
      feature_flags: adapter.feature_flags
    }

    apply_routing_rules(adapter.routing_rules, routing_context)
  end

  defp apply_routing_rules(rules, context) do
    Enum.reduce_while(rules, :legacy, fn rule, _acc ->
      if rule_matches?(rule, context) do
        {:halt, rule.target}
      else
        {:cont, :legacy}
      end
    end)
  end

  defp load_routing_rules do
    [
      # Route new customers to modern system
      %{
        condition: &new_customer?/1,
        target: :modern,
        priority: 100
      },

      # Route recent invoices to modern system
      %{
        condition: &recent_invoice?/1,
        target: :modern,
        priority: 90
      },

      # During migration phase, dual-write for safety
      %{
        condition: &migration_phase_active?/1,
        target: :dual_write,
        priority: 80
      },

      # Feature flag controlled routing
      %{
        condition: &feature_flag_enabled?/1,
        target: :modern,
        priority: 70
      },

      # Default to legacy for everything else
      %{
        condition: fn _ -> true end,
        target: :legacy,
        priority: 0
      }
    ]
    |> Enum.sort_by(& &1.priority, :desc)
  end

  defp new_customer?(context) do
    # Check if customer was created after modern system launch
    case CustomerService.get_customer(context.customer_id) do
      {:ok, customer} ->
        Date.compare(customer.created_at, ~D[2025-01-01]) != :lt

      _ ->
        false
    end
  end

  defp create_dual_write_invoice(adapter, invoice_params) do
    # Create in modern system first (primary)
    case create_modern_invoice(adapter, invoice_params) do
      {:ok, modern_invoice} ->
        # Async write to legacy system for backup
        Task.start(fn ->
          create_legacy_invoice(adapter, invoice_params)
          |> log_dual_write_result("legacy_backup", modern_invoice.id)
        end)

        {:ok, modern_invoice}

      error ->
        # Fallback to legacy if modern fails
        Logger.warning("Modern billing failed, falling back to legacy: #{inspect(error)}")
        create_legacy_invoice(adapter, invoice_params)
    end
  end
end
```

**Migration Timeline**:
```
Month 1-2: Setup strangler fig infrastructure
├── Routing engine implementation
├── Feature flag configuration
├── Monitoring and logging setup
└── Initial customer migration (5%)

Month 3-4: New feature development
├── All new features in modern system
├── Route new customers to modern system
├── Dual-write for safety during transition
└── Customer migration expansion (25%)

Month 5-6: Legacy feature migration
├── Migrate invoice creation to modern system
├── Migrate payment processing
├── Migrate reporting functionality
└── Customer migration expansion (60%)

Month 7-8: Data migration and validation
├── Historical data migration
├── Data consistency validation
├── Performance optimization
└── Customer migration expansion (90%)

Month 9: Legacy system decommission
├── Final customer migration (100%)
├── Legacy system shutdown
├── Cleanup and optimization
└── Post-migration monitoring
```

---

### 3. Adapter Pattern Integration

**Purpose**: Create adapters to make legacy systems compatible with modern interfaces

```bash
/integrate "legacy-storage-system" "adapter-pattern"
```

**Storage Adapter Implementation**:

```elixir
defmodule PrismaticIntegration.LegacyStorageAdapter do
  @moduledoc """
  Adapter to integrate legacy storage system with Prismatic Storage traits

  Makes legacy storage system compatible with modern Prismatic Storage
  interface without modifying the legacy system.
  """

  use PrismaticStorage.Adapter

  @behaviour PrismaticStorage.Storable
  @behaviour PrismaticStorage.Queryable

  defstruct [:legacy_client, :config, :metrics]

  def new(config) do
    %__MODULE__{
      legacy_client: LegacyStorageClient.connect(config),
      config: config,
      metrics: MetricsCollector.new("legacy_storage_adapter")
    }
  end

  @impl PrismaticStorage.Storable
  def put(adapter, key, value, _opts \\ []) do
    start_time = System.monotonic_time()

    try do
      # Transform modern key/value to legacy format
      legacy_key = transform_key_to_legacy(key)
      legacy_value = transform_value_to_legacy(value)

      case LegacyStorageClient.store(adapter.legacy_client, legacy_key, legacy_value) do
        {:ok, _legacy_response} ->
          record_operation_metrics(adapter, :put, start_time, :success)
          {:ok, key}

        {:error, legacy_error} ->
          modern_error = transform_error_from_legacy(legacy_error)
          record_operation_metrics(adapter, :put, start_time, :error)
          {:error, modern_error}
      end
    rescue
      exception ->
        record_operation_metrics(adapter, :put, start_time, :exception)
        {:error, {:adapter_error, Exception.message(exception)}}
    end
  end

  @impl PrismaticStorage.Storable
  def get(adapter, key, _opts \\ []) do
    start_time = System.monotonic_time()

    try do
      legacy_key = transform_key_to_legacy(key)

      case LegacyStorageClient.retrieve(adapter.legacy_client, legacy_key) do
        {:ok, legacy_value} ->
          modern_value = transform_value_from_legacy(legacy_value)
          record_operation_metrics(adapter, :get, start_time, :success)
          {:ok, modern_value}

        {:error, :not_found} ->
          record_operation_metrics(adapter, :get, start_time, :not_found)
          {:error, :not_found}

        {:error, legacy_error} ->
          modern_error = transform_error_from_legacy(legacy_error)
          record_operation_metrics(adapter, :get, start_time, :error)
          {:error, modern_error}
      end
    rescue
      exception ->
        record_operation_metrics(adapter, :get, start_time, :exception)
        {:error, {:adapter_error, Exception.message(exception)}}
    end
  end

  @impl PrismaticStorage.Queryable
  def query(adapter, query_params, _opts \\ []) do
    start_time = System.monotonic_time()

    try do
      # Transform modern query to legacy query format
      legacy_query = transform_query_to_legacy(query_params)

      case LegacyStorageClient.search(adapter.legacy_client, legacy_query) do
        {:ok, legacy_results} ->
          modern_results = transform_results_from_legacy(legacy_results)
          record_operation_metrics(adapter, :query, start_time, :success)
          {:ok, modern_results}

        {:error, legacy_error} ->
          modern_error = transform_error_from_legacy(legacy_error)
          record_operation_metrics(adapter, :query, start_time, :error)
          {:error, modern_error}
      end
    rescue
      exception ->
        record_operation_metrics(adapter, :query, start_time, :exception)
        {:error, {:adapter_error, Exception.message(exception)}}
    end
  end

  # Transformation functions
  defp transform_key_to_legacy(modern_key) when is_binary(modern_key) do
    # Legacy system expects keys in specific format
    "LEGACY_PREFIX:#{modern_key}"
  end

  defp transform_value_to_legacy(modern_value) do
    # Legacy system expects JSON strings
    case Jason.encode(modern_value) do
      {:ok, json_string} -> json_string
      {:error, _} -> to_string(modern_value)
    end
  end

  defp transform_value_from_legacy(legacy_value) when is_binary(legacy_value) do
    # Attempt to decode JSON, fallback to string
    case Jason.decode(legacy_value) do
      {:ok, decoded_value} -> decoded_value
      {:error, _} -> legacy_value
    end
  end

  defp transform_query_to_legacy(%{filter: filter, limit: limit}) do
    # Convert modern query structure to legacy format
    %{
      "where" => transform_filter_to_legacy(filter),
      "limit" => limit,
      "format" => "json"
    }
  end

  defp transform_error_from_legacy(legacy_error) do
    case legacy_error do
      "ITEM_NOT_FOUND" -> :not_found
      "ACCESS_DENIED" -> :unauthorized
      "STORAGE_FULL" -> :insufficient_storage
      "TIMEOUT" -> :timeout
      other -> {:legacy_error, other}
    end
  end

  defp record_operation_metrics(adapter, operation, start_time, result) do
    duration = System.monotonic_time() - start_time

    MetricsCollector.record(adapter.metrics, %{
      operation: operation,
      result: result,
      duration_microseconds: System.convert_time_unit(duration, :native, :microsecond),
      adapter: "legacy_storage"
    })
  end
end
```

**Adapter Registration**:
```elixir
# Configure the adapter in the storage registry
PrismaticStorage.register_adapter(:legacy_storage, PrismaticIntegration.LegacyStorageAdapter, [
  connection_url: "tcp://legacy-storage.company.com:8080",
  username: {:system, "LEGACY_STORAGE_USER"},
  password: {:system, "LEGACY_STORAGE_PASS"},
  timeout: 30_000,
  pool_size: 10
])
```

---

### 4. Full Migration Strategy

**Purpose**: Complete replacement of legacy system with careful migration planning

```bash
/integrate "legacy-reporting-system" "full-migration"
```

**Migration Strategy**:

```markdown
# Legacy Reporting System Full Migration Plan

## Migration Overview

**Objective**: Replace legacy Crystal Reports system with modern Prismatic Analytics

**Duration**: 16 weeks
**Risk Level**: Medium-High
**Business Impact**: High (critical for monthly reporting)

## Migration Phases

### Phase 1: Foundation (Weeks 1-4)
#### Week 1-2: Analysis and Planning
- [ ] Complete legacy system analysis
- [ ] Map all existing reports (47 reports identified)
- [ ] Identify report dependencies and usage patterns
- [ ] Document data sources and transformations

#### Week 3-4: Infrastructure Setup
- [ ] Set up modern analytics infrastructure
- [ ] Implement data pipeline for report data
- [ ] Create development and staging environments
- [ ] Establish monitoring and logging

### Phase 2: Core Migration (Weeks 5-12)
#### Week 5-6: High-Priority Reports (10 reports)
- [ ] Monthly financial statements
- [ ] Executive dashboards
- [ ] Regulatory compliance reports
- [ ] Customer billing reports

#### Week 7-8: Medium-Priority Reports (15 reports)
- [ ] Department performance reports
- [ ] Inventory management reports
- [ ] Sales analysis reports
- [ ] Customer satisfaction reports

#### Week 9-10: Low-Priority Reports (22 reports)
- [ ] Ad-hoc analysis reports
- [ ] Historical trend reports
- [ ] Detailed operational reports
- [ ] Archive and audit reports

#### Week 11-12: Validation and Testing
- [ ] Report accuracy validation
- [ ] Performance testing
- [ ] User acceptance testing
- [ ] Load testing with production data volumes

### Phase 3: Transition (Weeks 13-15)
#### Week 13: Parallel Running
- [ ] Run both systems simultaneously
- [ ] Compare report outputs for accuracy
- [ ] Train users on new system
- [ ] Establish support procedures

#### Week 14: Gradual Cutover
- [ ] Migrate users department by department
- [ ] Monitor system performance
- [ ] Address user feedback and issues
- [ ] Maintain rollback readiness

#### Week 15: Final Transition
- [ ] Complete user migration
- [ ] Archive legacy system data
- [ ] Decommission legacy infrastructure
- [ ] Update documentation and procedures

### Phase 4: Optimization (Week 16)
- [ ] Performance optimization based on usage patterns
- [ ] Advanced analytics feature rollout
- [ ] Additional training and support
- [ ] Post-migration review and lessons learned

## Risk Mitigation

### High Risks
1. **Data accuracy issues**
   - Mitigation: Extensive validation and parallel running
   - Rollback: Maintain legacy system for 30 days

2. **Performance degradation**
   - Mitigation: Load testing and performance optimization
   - Rollback: Scale infrastructure as needed

3. **User adoption challenges**
   - Mitigation: Comprehensive training and change management
   - Rollback: Extended parallel running period

### Medium Risks
1. **Integration complexity**
   - Mitigation: Thorough integration testing
   - Rollback: Staged rollout approach

2. **Business continuity impact**
   - Mitigation: Weekend migrations for critical reports
   - Rollback: Immediate rollback procedures

## Success Criteria

### Technical Success
- [ ] All 47 reports migrated successfully
- [ ] Report generation time improved by 50%
- [ ] 99.9% system availability
- [ ] Zero data loss or corruption

### Business Success
- [ ] No missed regulatory reporting deadlines
- [ ] User satisfaction score >80%
- [ ] Reduced operational costs by 30%
- [ ] Enhanced analytics capabilities delivered

### Quality Success
- [ ] Report accuracy >99.95%
- [ ] Data freshness improved (real-time vs daily)
- [ ] Self-service analytics adoption >60%
- [ ] Reduced support tickets by 40%
```

## Quality Gates

```
GATE 1: INTEGRATION FEASIBILITY VALIDATION
├── Legacy system analysis complete
├── Integration patterns appropriate
├── Resource requirements realistic
├── Risk assessment thorough
└── PASS/FAIL

GATE 2: MIGRATION SAFETY ASSESSMENT
├── Rollback procedures defined
├── Data integrity safeguards in place
├── Business continuity maintained
├── Performance impact minimized
└── PASS/FAIL

GATE 3: ANTI-CORRUPTION LAYER DESIGN VERIFICATION
├── Layer boundaries clearly defined
├── Transformation logic validated
├── Error handling comprehensive
├── Performance impact acceptable
└── PASS/FAIL

GATE 4: IMPLEMENTATION TIMELINE VERIFICATION
├── Timeline realistic and achievable
├── Dependencies properly managed
├── Resource allocation appropriate
├── Milestone definitions clear
└── PASS/FAIL
```

## Deliverable Structure

```
integration-[component]-[strategy]-[timestamp]/
├── integration-summary.md
├── legacy-analysis/
│   ├── system-architecture.md
│   ├── data-model-analysis.md
│   ├── api-surface-analysis.md
│   └── integration-points.md
├── integration-design/
│   ├── pattern-selection-rationale.md
│   ├── anti-corruption-layer-design.md
│   ├── data-transformation-rules.md
│   └── integration-interfaces.md
├── migration-plan/
│   ├── migration-strategy.md
│   ├── phased-approach.md
│   ├── risk-mitigation-plan.md
│   └── rollback-procedures.md
├── implementation/
│   ├── code-examples/
│   ├── configuration-templates/
│   ├── testing-procedures.md
│   └── deployment-instructions.md
└── INTEGRATION-ROADMAP.md
```

## Performance Metrics

- **Legacy Analysis**: 15-30 minutes
- **Agent Discovery**: <500ms
- **Integration Design**: 20-60 minutes
- **Migration Planning**: 30-90 minutes
- **Implementation Design**: 15-45 minutes
- **Total**: 30-90 minutes

## Related Commands

- `/integrate` → `/migrate` (execute integration plan)
- `/integrate` → `/analyze` (deep dive into legacy system)
- `/integrate` → `/architect` (architectural integration decisions)
- `/integrate` → `/validate` (test integration implementation)

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
