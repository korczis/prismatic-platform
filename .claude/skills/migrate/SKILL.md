---
"name": "migrate"
"description": "Legacy system migration operations and orchestration with comprehensive migration strategies and zero-downtime execution for seamless system transformation"
"argument-hint": "[SOURCE-SYSTEM] [TARGET-SYSTEM] [OPTIONS]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "system-migration"
"classification": "MIGRATION_ORCHESTRATION"
"operational-authority": "Multi-Agent Migration Specialists + System Orchestrators"
"mission-type": "Legacy System Migration with Zero-Downtime Orchestration"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "MIGRATION PLAN + EXECUTION STRATEGY + DATA MIGRATION + ROLLBACK PROCEDURES + VALIDATION REPORTS + BUSINESS CONTINUITY PLAN"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "60-240 minutes"
"success-metrics": "Migration completed successfully, zero data loss, minimal downtime, rollback procedures validated"
"quality-gates": "Migration safety validation, data integrity verification, rollback testing, performance validation"
"agent-fallbacks": "migration-orchestration-specialist, legacy-integration-specialist, database-core-specialist"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-data-first"
"batch-processing": "true"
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

**MANDATORY FIRST ACTION** (binding for `/migrate`):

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


# 🚛 /migrate - System Migration Command

| Attribute | Value |
|-----------|-------|
| **Classification** | MIGRATION ORCHESTRATION |
| **Operational Authority** | Multi-Agent Migration Specialists |
| **Mission Type** | Legacy System Migration |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | MIGRATION PLAN + EXECUTION STRATEGY |

Comprehensive legacy system migration with zero-downtime orchestration, data migration, and comprehensive validation procedures.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Source System** | $1 (legacy system to migrate from) |
| **Target System** | $2 (modern system to migrate to) |
| **Options** | $3 (--safe-mode\|--data-only\|--gradual\|--big-bang) |
| **Agent Discovery** | AUTOMATIC (migration + domain experts) |
| **Migration Approach** | RISK-MANAGED (safety-first execution) |
| **Output Format** | Plans, scripts, validation reports, procedures |

## Command Workflow

```
USER INPUT: /migrate "legacy-crm" "prismatic-platform" "--safe-mode"
    ↓
PHASE 1: MIGRATION ASSESSMENT
    ├── Source system analysis
    ├── Target system readiness check
    ├── Data mapping and transformation planning
    ├── Dependency analysis
    └── Risk assessment and mitigation planning
    ↓
PHASE 2: MIGRATION TEAM ASSEMBLY
    ├── Discover migration specialists
    ├── Select system domain experts
    ├── Include data migration experts
    ├── Add validation specialists
    └── Form migration orchestration team
    ↓
PHASE 3: MIGRATION STRATEGY DESIGN
    ├── Migration approach selection
    ├── Data migration strategy
    ├── Downtime minimization planning
    ├── Rollback procedure design
    └── Validation and testing strategy
    ↓
PHASE 4: MIGRATION PREPARATION
    ├── Environment preparation
    ├── Data backup and verification
    ├── Migration script development
    ├── Validation tool setup
    └── Rollback procedure testing
    ↓
PHASE 5: MIGRATION EXECUTION
    ├── Pre-migration validation
    ├── Data migration execution
    ├── System configuration migration
    ├── Post-migration validation
    └── System cutover orchestration
    ↓
PHASE 6: VALIDATION AND MONITORING
    ├── Data integrity validation
    ├── Performance validation
    ├── Feature functionality validation
    ├── User acceptance validation
    └── Deliverable: Complete migration package
```

## Agent Discovery Algorithm

**Migration Team Selection**:

1. **Migration Expertise** (50%):
   - Always include: migration-orchestration-specialist (lead)
   - Data migration → data engineering specialists
   - System orchestration → infrastructure specialists
   - Risk management → migration safety experts

2. **System Domain Matching** (30%):
   - Source system → domain specialists for legacy technology
   - Target system → Prismatic Platform specialists
   - Database migration → database-core-specialist
   - Web migration → frontend-dashboard-specialist

3. **Migration Patterns** (20%):
   - Zero-downtime → high-availability specialists
   - Data transformation → ETL experts
   - Validation → qa-testing-specialist
   - Rollback → disaster recovery specialists

## Migration Strategies

### 1. Big Bang Migration

**Purpose**: Complete system replacement in single coordinated event

```bash
/migrate "legacy-inventory" "prismatic-storage" "--big-bang"
```

**Big Bang Execution Plan**:

```elixir
defmodule PrismaticMigration.BigBang do
  @moduledoc """
  Big Bang migration strategy for complete system replacement

  Coordinates simultaneous migration of all components with
  careful orchestration to minimize downtime.
  """

  defstruct [:source_system, :target_system, :migration_config, :validation_suite]

  def execute_big_bang_migration(source, target, config) do
    migration = %__MODULE__{
      source_system: source,
      target_system: target,
      migration_config: config,
      validation_suite: ValidationSuite.new(config.validation_rules)
    }

    # Pre-migration validation
    with :ok <- validate_migration_readiness(migration),
         :ok <- create_system_backup(migration),
         :ok <- verify_rollback_procedures(migration) do

      # Execute migration in coordinated phases
      execute_coordinated_migration(migration)
    else
      {:error, reason} ->
        {:error, {:migration_preparation_failed, reason}}
    end
  end

  defp execute_coordinated_migration(migration) do
    # Phase 1: Stop source system (planned downtime begins)
    Logger.info("Starting big bang migration - entering maintenance mode")
    :ok = stop_source_system(migration.source_system)

    try do
      # Phase 2: Data migration (critical path)
      {:ok, data_migration_result} = migrate_all_data(migration)

      # Phase 3: Configuration migration
      {:ok, config_migration_result} = migrate_system_configuration(migration)

      # Phase 4: Start target system
      {:ok, startup_result} = start_target_system(migration.target_system)

      # Phase 5: Validation
      {:ok, validation_result} = validate_migrated_system(migration)

      Logger.info("Big bang migration completed successfully")

      {:ok, %{
        data_migration: data_migration_result,
        config_migration: config_migration_result,
        startup: startup_result,
        validation: validation_result,
        downtime_duration: calculate_downtime()
      }}

    rescue
      exception ->
        Logger.error("Big bang migration failed: #{Exception.message(exception)}")

        # Emergency rollback
        case execute_emergency_rollback(migration) do
          :ok ->
            {:error, {:migration_failed, exception, :rollback_successful}}
          {:error, rollback_error} ->
            {:error, {:migration_failed, exception, :rollback_failed, rollback_error}}
        end
    end
  end

  defp migrate_all_data(migration) do
    tables = DataMigration.identify_migration_tables(migration.source_system)

    # Execute migrations in dependency order
    migration_results =
      tables
      |> sort_by_dependencies()
      |> Enum.map(fn table ->
        Logger.info("Migrating table: #{table.name}")

        case migrate_table_data(migration, table) do
          {:ok, result} ->
            Logger.info("Table #{table.name} migrated: #{result.rows_migrated} rows")
            {table.name, result}

          {:error, reason} ->
            Logger.error("Table #{table.name} migration failed: #{inspect(reason)}")
            throw({:table_migration_failed, table.name, reason})
        end
      end)
      |> Enum.into(%{})

    {:ok, %{
      tables_migrated: length(tables),
      total_rows_migrated: calculate_total_rows(migration_results),
      migration_details: migration_results
    }}
  end

  defp migrate_table_data(migration, table) do
    # Stream data to handle large tables efficiently
    migration.source_system
    |> DataSource.stream_table(table.name, batch_size: 10_000)
    |> Stream.map(&transform_row(table, &1))
    |> Stream.chunk_every(1000)
    |> Enum.reduce({0, []}, fn batch, {count, errors} ->
      case DataTarget.bulk_insert(migration.target_system, table.target_name, batch) do
        {:ok, _} ->
          {count + length(batch), errors}
        {:error, reason} ->
          {count, [{:batch_error, count, reason} | errors]}
      end
    end)
    |> case do
      {total_count, []} ->
        {:ok, %{rows_migrated: total_count, errors: []}}
      {total_count, errors} ->
        {:error, %{rows_migrated: total_count, errors: errors}}
    end
  end
end
```

**Big Bang Timeline**:
```
Preparation Phase (T-24h to T-2h):
├── Final system backup
├── Validation script testing
├── Team coordination and readiness check
└── User notification and preparation

Execution Phase (T-0 to T+4h):
├── T+0h: Maintenance mode activation
├── T+0.5h: Data migration begins
├── T+2h: Configuration migration
├── T+3h: System startup and initial validation
└── T+4h: Go-live and monitoring activation

Validation Phase (T+4h to T+8h):
├── Comprehensive system validation
├── User acceptance testing
├── Performance validation
└── Rollback readiness confirmation
```

---

### 2. Gradual Migration (Strangler Fig)

**Purpose**: Incremental migration with minimal risk and continuous operation

```bash
/migrate "legacy-billing" "prismatic-billing" "--gradual"
```

**Gradual Migration Implementation**:

```elixir
defmodule PrismaticMigration.Gradual do
  @moduledoc """
  Gradual migration using strangler fig pattern

  Incrementally migrates functionality while maintaining
  full system operation throughout the process.
  """

  defstruct [:migration_phases, :routing_manager, :data_sync, :validation_tracker]

  def execute_gradual_migration(source, target, config) do
    migration = %__MODULE__{
      migration_phases: define_migration_phases(config),
      routing_manager: RoutingManager.new(source, target),
      data_sync: DataSync.new(source, target, config.sync_strategy),
      validation_tracker: ValidationTracker.new()
    }

    # Execute migration in phases
    Enum.reduce_while(migration.migration_phases, {:ok, []}, fn phase, {_status, completed_phases} ->
      Logger.info("Starting migration phase: #{phase.name}")

      case execute_migration_phase(migration, phase) do
        {:ok, phase_result} ->
          Logger.info("Phase #{phase.name} completed successfully")
          {:cont, {:ok, [phase_result | completed_phases]}}

        {:error, reason} ->
          Logger.error("Phase #{phase.name} failed: #{inspect(reason)}")

          # Attempt to rollback completed phases
          case rollback_completed_phases(migration, completed_phases) do
            :ok -> {:halt, {:error, {:phase_failed, phase.name, reason}}}
            {:error, rollback_error} ->
              {:halt, {:error, {:phase_failed_rollback_failed, phase.name, reason, rollback_error}}}
          end
      end
    end)
  end

  defp define_migration_phases(config) do
    [
      %{
        name: "infrastructure_setup",
        description: "Prepare target system infrastructure",
        duration_estimate: "2-4 hours",
        rollback_complexity: :low,
        tasks: [
          :setup_target_environment,
          :configure_data_sync,
          :setup_monitoring,
          :test_connectivity
        ]
      },
      %{
        name: "authentication_migration",
        description: "Migrate user authentication and sessions",
        duration_estimate: "4-8 hours",
        rollback_complexity: :medium,
        tasks: [
          :migrate_user_accounts,
          :setup_session_bridge,
          :configure_sso_integration,
          :validate_authentication_flow
        ]
      },
      %{
        name: "core_data_migration",
        description: "Migrate core business data",
        duration_estimate: "8-16 hours",
        rollback_complexity: :high,
        tasks: [
          :migrate_customer_data,
          :migrate_product_catalog,
          :migrate_transaction_history,
          :validate_data_integrity
        ]
      },
      %{
        name: "feature_migration",
        description: "Migrate business features one by one",
        duration_estimate: "1-2 weeks",
        rollback_complexity: :medium,
        tasks: [
          :migrate_billing_features,
          :migrate_reporting_features,
          :migrate_integration_endpoints,
          :validate_feature_parity
        ]
      },
      %{
        name: "traffic_cutover",
        description: "Gradually shift traffic to new system",
        duration_estimate: "1-2 weeks",
        rollback_complexity: :low,
        tasks: [
          :route_read_traffic,
          :route_write_traffic,
          :decommission_legacy_components,
          :final_validation
        ]
      }
    ]
  end

  defp execute_migration_phase(migration, phase) do
    phase_start_time = DateTime.utc_now()

    # Execute all tasks in the phase
    task_results =
      Enum.map(phase.tasks, fn task ->
        Logger.info("Executing task: #{task}")

        case execute_migration_task(migration, task) do
          {:ok, result} ->
            Logger.info("Task #{task} completed")
            {task, {:ok, result}}

          {:error, reason} ->
            Logger.error("Task #{task} failed: #{inspect(reason)}")
            {task, {:error, reason}}
        end
      end)

    # Check if all tasks succeeded
    failed_tasks = Enum.filter(task_results, fn {_task, result} ->
      match?({:error, _}, result)
    end)

    if Enum.empty?(failed_tasks) do
      phase_duration = DateTime.diff(DateTime.utc_now(), phase_start_time, :second)

      {:ok, %{
        phase: phase.name,
        tasks_completed: length(task_results),
        duration_seconds: phase_duration,
        task_results: task_results
      }}
    else
      {:error, {:tasks_failed, failed_tasks}}
    end
  end

  defp execute_migration_task(migration, :migrate_customer_data) do
    # Example of data migration task with dual-write strategy
    customers = DataSource.stream_customers(migration.data_sync.source_system)

    customers
    |> Stream.chunk_every(1000)
    |> Enum.reduce({0, []}, fn customer_batch, {migrated_count, errors} ->
      # Transform customers for target system
      transformed_customers = Enum.map(customer_batch, &transform_customer/1)

      # Write to target system
      case DataTarget.bulk_upsert(migration.data_sync.target_system, :customers, transformed_customers) do
        {:ok, _} ->
          # Update routing to include these customers in new system
          RoutingManager.add_migrated_customers(migration.routing_manager, customer_batch)
          {migrated_count + length(customer_batch), errors}

        {:error, reason} ->
          {migrated_count, [{:batch_error, customer_batch, reason} | errors]}
      end
    end)
    |> case do
      {total_migrated, []} ->
        {:ok, %{customers_migrated: total_migrated}}
      {total_migrated, errors} ->
        {:error, %{partial_migration: total_migrated, errors: errors}}
    end
  end
end
```

**Gradual Migration Timeline**:
```
Month 1: Infrastructure Setup
├── Week 1: Target system environment setup
├── Week 2: Data synchronization configuration
├── Week 3: Monitoring and validation setup
└── Week 4: Initial connectivity testing

Month 2-3: Core Migration
├── Week 5-6: Authentication system migration
├── Week 7-8: Core data migration (customers, products)
├── Week 9-10: Transaction data migration
└── Week 11-12: Integration and validation

Month 4-5: Feature Migration
├── Week 13-14: Billing feature migration
├── Week 15-16: Reporting feature migration
├── Week 17-18: API endpoint migration
└── Week 19-20: Feature validation and testing

Month 6: Traffic Cutover
├── Week 21-22: Gradual traffic routing (20% → 50% → 80%)
├── Week 23: Full traffic cutover (100%)
├── Week 24: Legacy system decommission
└── Post-migration optimization and monitoring
```

---

### 3. Data-Only Migration

**Purpose**: Migrate only data while maintaining existing application architecture

```bash
/migrate "legacy-database" "prismatic-storage" "--data-only"
```

**Data Migration Strategy**:

```elixir
defmodule PrismaticMigration.DataOnly do
  @moduledoc """
  Data-only migration preserving application architecture

  Focuses on moving data between systems while maintaining
  existing application logic and user interfaces.
  """

  def execute_data_migration(source_db, target_storage, config) do
    migration_plan = create_data_migration_plan(source_db, target_storage, config)

    with :ok <- validate_migration_plan(migration_plan),
         :ok <- prepare_target_storage(migration_plan),
         :ok <- create_data_backup(migration_plan) do

      execute_data_migration_phases(migration_plan)
    end
  end

  defp create_data_migration_plan(source_db, target_storage, config) do
    %{
      source: %{
        type: detect_database_type(source_db),
        connection: source_db,
        schema: analyze_source_schema(source_db)
      },
      target: %{
        type: :prismatic_storage,
        adapters: determine_target_adapters(config),
        schema: design_target_schema(source_db, config)
      },
      migration_strategy: %{
        batch_size: config.batch_size || 10_000,
        parallel_workers: config.parallel_workers || 4,
        transformation_rules: load_transformation_rules(config),
        validation_rules: load_validation_rules(config)
      },
      data_mapping: create_data_mapping(source_db, target_storage, config)
    }
  end

  defp execute_data_migration_phases(plan) do
    phases = [
      {:schema_migration, &migrate_schema/1},
      {:reference_data, &migrate_reference_data/1},
      {:transactional_data, &migrate_transactional_data/1},
      {:historical_data, &migrate_historical_data/1},
      {:validation, &validate_migrated_data/1}
    ]

    Enum.reduce_while(phases, {:ok, %{}}, fn {phase_name, phase_func}, {_status, results} ->
      Logger.info("Starting data migration phase: #{phase_name}")

      case phase_func.(plan) do
        {:ok, phase_result} ->
          Logger.info("Phase #{phase_name} completed: #{inspect(phase_result)}")
          {:cont, {:ok, Map.put(results, phase_name, phase_result)}}

        {:error, reason} ->
          Logger.error("Phase #{phase_name} failed: #{inspect(reason)}")
          {:halt, {:error, {phase_name, reason}}}
      end
    end)
  end

  defp migrate_transactional_data(plan) do
    # Get all transactional tables ordered by dependencies
    tables = plan.source.schema.transactional_tables

    # Process tables in parallel where possible
    table_groups = group_tables_by_dependencies(tables)

    Enum.reduce_while(table_groups, {:ok, %{}}, fn table_group, {_status, results} ->
      # Process tables in group in parallel
      group_results =
        table_group
        |> Task.async_stream(fn table ->
          migrate_table_data(plan, table)
        end, max_concurrency: plan.migration_strategy.parallel_workers)
        |> Enum.map(fn {:ok, result} -> result end)

      # Check if all tables in group succeeded
      failed_migrations = Enum.filter(group_results, &match?({:error, _}, &1))

      if Enum.empty?(failed_migrations) do
        group_summary = summarize_group_results(group_results)
        {:cont, {:ok, Map.put(results, "group_#{length(results)}", group_summary)}}
      else
        {:halt, {:error, {:table_group_failed, failed_migrations}}}
      end
    end)
  end

  defp migrate_table_data(plan, table) do
    target_adapter = determine_target_adapter(plan, table)
    transformation_rules = get_transformation_rules(plan, table)

    # Stream data in batches to handle large tables
    plan.source.connection
    |> stream_table_data(table.name, plan.migration_strategy.batch_size)
    |> Stream.chunk_every(plan.migration_strategy.batch_size)
    |> Enum.reduce({0, []}, fn batch, {total_migrated, errors} ->
      try do
        # Transform batch according to rules
        transformed_batch =
          batch
          |> Enum.map(&apply_transformation_rules(&1, transformation_rules))
          |> Enum.filter(&valid_record?/1)

        # Write to target storage
        case PrismaticStorage.bulk_put(target_adapter, transformed_batch) do
          {:ok, _} ->
            {total_migrated + length(transformed_batch), errors}

          {:error, reason} ->
            error = %{
              batch_start: total_migrated,
              batch_size: length(batch),
              error: reason,
              sample_records: Enum.take(batch, 3)
            }
            {total_migrated, [error | errors]}
        end
      rescue
        exception ->
          error = %{
            batch_start: total_migrated,
            batch_size: length(batch),
            error: {:transformation_exception, Exception.message(exception)},
            sample_records: Enum.take(batch, 3)
          }
          {total_migrated, [error | errors]}
      end
    end)
    |> case do
      {total_count, []} ->
        {:ok, %{
          table: table.name,
          records_migrated: total_count,
          target_adapter: target_adapter,
          errors: []
        }}

      {total_count, errors} ->
        if length(errors) / total_count < 0.01 do  # Less than 1% error rate
          {:ok, %{
            table: table.name,
            records_migrated: total_count,
            target_adapter: target_adapter,
            errors: errors,
            warning: "Some records failed migration but error rate is acceptable"
          }}
        else
          {:error, %{
            table: table.name,
            records_migrated: total_count,
            errors: errors,
            error_rate: length(errors) / total_count
          }}
        end
    end
  end

  defp apply_transformation_rules(record, rules) do
    Enum.reduce(rules, record, fn rule, acc_record ->
      case rule.type do
        :field_mapping ->
          map_field(acc_record, rule.from_field, rule.to_field)

        :data_type_conversion ->
          convert_data_type(acc_record, rule.field, rule.from_type, rule.to_type)

        :field_combination ->
          combine_fields(acc_record, rule.source_fields, rule.target_field, rule.combiner)

        :default_value ->
          set_default_value(acc_record, rule.field, rule.default_value)

        :custom_transformation ->
          apply_custom_transformation(acc_record, rule.function)
      end
    end)
  end
end
```

---

### 4. Safe Mode Migration

**Purpose**: Maximum safety migration with extensive validation and easy rollback

```bash
/migrate "critical-system" "prismatic-platform" "--safe-mode"
```

**Safe Mode Features**:
- Comprehensive pre-migration validation
- Real-time data consistency checking
- Automatic rollback on any errors
- Extensive logging and monitoring
- Parallel running validation
- Data integrity checksums

```elixir
defmodule PrismaticMigration.SafeMode do
  @moduledoc """
  Ultra-safe migration with maximum validation and rollback capabilities
  """

  def execute_safe_migration(source, target, config) do
    # Enhanced safety checks
    with :ok <- comprehensive_pre_migration_validation(source, target),
         :ok <- create_comprehensive_backup(source),
         :ok <- setup_real_time_monitoring(source, target),
         :ok <- validate_rollback_procedures(source, target) do

      execute_validated_migration(source, target, config)
    end
  end

  defp execute_validated_migration(source, target, config) do
    # Dual-write strategy for safety
    case setup_dual_write_mode(source, target) do
      {:ok, dual_write_manager} ->
        try do
          # Phase 1: Start dual-write mode (writes go to both systems)
          Logger.info("Starting safe migration with dual-write mode")

          # Phase 2: Migrate historical data
          {:ok, data_result} = migrate_with_validation(source, target, config)

          # Phase 3: Validate data consistency
          {:ok, validation_result} = comprehensive_data_validation(source, target)

          # Phase 4: Switch read traffic gradually
          {:ok, traffic_result} = gradual_traffic_switch(dual_write_manager)

          # Phase 5: Final validation before committing
          {:ok, final_validation} = final_safety_check(source, target)

          Logger.info("Safe migration completed successfully")
          {:ok, %{
            data_migration: data_result,
            validation: validation_result,
            traffic_switch: traffic_result,
            final_validation: final_validation
          }}

        rescue
          exception ->
            Logger.error("Safe migration encountered error: #{Exception.message(exception)}")

            # Immediate rollback
            case emergency_rollback(dual_write_manager, source, target) do
              :ok ->
                {:error, {:migration_failed_rollback_successful, exception}}
              {:error, rollback_error} ->
                {:error, {:migration_failed_rollback_failed, exception, rollback_error}}
            end
        end

      {:error, reason} ->
        {:error, {:dual_write_setup_failed, reason}}
    end
  end
end
```

## Quality Gates

```
GATE 1: MIGRATION SAFETY VALIDATION
├── Source system backup completed
├── Target system readiness verified
├── Rollback procedures tested
├── Migration team prepared
└── PASS/FAIL

GATE 2: DATA INTEGRITY VERIFICATION
├── Data transformation rules validated
├── Sample data migration successful
├── Data consistency checks passed
├── Schema compatibility verified
└── PASS/FAIL

GATE 3: ROLLBACK TESTING
├── Rollback procedures executed successfully
├── Data restoration validated
├── System recovery time acceptable
├── Business continuity maintained
└── PASS/FAIL

GATE 4: PERFORMANCE VALIDATION
├── Migration performance acceptable
├── Target system performance validated
├── No performance degradation
├── Scalability requirements met
└── PASS/FAIL
```

## Deliverable Structure

```
migration-[source]-[target]-[timestamp]/
├── migration-summary.md
├── pre-migration/
│   ├── system-analysis.md
│   ├── migration-plan.md
│   ├── risk-assessment.md
│   └── backup-procedures.md
├── migration-execution/
│   ├── execution-logs/
│   ├── data-migration-scripts/
│   ├── validation-results/
│   └── monitoring-reports/
├── post-migration/
│   ├── validation-reports/
│   ├── performance-analysis.md
│   ├── issues-and-resolutions.md
│   └── lessons-learned.md
├── rollback-procedures/
│   ├── rollback-plan.md
│   ├── rollback-scripts/
│   └── emergency-procedures.md
└── MIGRATION-EXECUTION-REPORT.md
```

## Performance Metrics

- **Migration Assessment**: 30-60 minutes
- **Agent Discovery**: <500ms
- **Strategy Design**: 45-120 minutes
- **Preparation**: 60-180 minutes
- **Execution**: 2-24 hours (depends on data size)
- **Validation**: 30-120 minutes
- **Total**: 60-240 minutes (planning), 2-24 hours (execution)

## Related Commands

- `/migrate` → `/integrate` (plan integration strategy first)
- `/migrate` → `/validate` (comprehensive post-migration validation)
- `/migrate` → `/health` (monitor system health during migration)
- `/migrate` → `/emergency` (handle migration emergencies)

## Configuration

```bash
/migrate "source" "target" --strategy=gradual --validation=comprehensive --rollback-tested
```

**Flags**:
- `--strategy=[big-bang|gradual|data-only]` - Migration approach
- `--validation=[basic|comprehensive|paranoid]` - Validation level
- `--rollback-tested` - Require rollback procedure validation
- `--safe-mode` - Maximum safety features enabled
- `--parallel-workers=N` - Number of parallel migration workers

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
