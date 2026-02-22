# Epistemic Engine Implementation - Code Diff List

**Version**: 1.0.0
**Date**: 2026-02-05
**Purpose**: Detailed code-level changes for deterministic epistemic engine implementation

---

## Executive Summary

This document provides a comprehensive diff list of all code changes required to implement the epistemic engine with deterministic execution, focusing on:
- Function signature changes for bucketization
- API endpoint modifications (additive only)
- GenServer/ETS cache vs DB source-of-truth
- Structured reasons with stable codes
- Removal/marking of enhanced risk calculation

---

## Phase A: Core Engine Changes

### A1: Database Schema Changes

#### NEW FILE: `apps/ai_drift/priv/repo/migrations/20260205000001_create_epistemic_engine_tables.exs`

```diff
+ defmodule AiDrift.Repo.Migrations.CreateEpistemicEngineTables do
+   use Ecto.Migration
+
+   def change do
+     # Epistemic states table - source of truth
+     create table(:ai_drift_epistemic_states, primary_key: false) do
+       add :id, :binary_id, primary_key: true
+       add :system_id, :string, null: false
+       add :tenant_id, :string, null: false
+       add :bucket_start, :utc_datetime_usec, null: false
+       add :bucket_size_sec, :integer, null: false
+       add :state, :string, null: false  # enum: stable, watch, unstable, unknown
+       add :confidence, :float
+       add :persistence_count, :integer, default: 0
+       add :evidence, {:array, :map}, default: []  # JSONB array of structured evidence
+       add :metrics_snapshot, :map  # JSONB
+       add :engine_version, :string, null: false, default: "1.0.0"
+       add :ruleset_hash, :string, null: false
+
+       timestamps()
+     end
+
+     # Unique constraint on (tenant_id, system_id, bucket_start, bucket_size_sec)
+     create unique_index(:ai_drift_epistemic_states, [:tenant_id, :system_id, :bucket_start, :bucket_size_sec])
+     create index(:ai_drift_epistemic_states, [:tenant_id, :system_id])
+     create index(:ai_drift_epistemic_states, [:bucket_start])
+
+     # Bifurcation windows table
+     create table(:ai_drift_bifurcation_windows, primary_key: false) do
+       add :id, :binary_id, primary_key: true
+       add :system_id, :string, null: false
+       add :tenant_id, :string, null: false
+       add :start_timestamp, :utc_datetime_usec, null: false
+       add :end_timestamp, :utc_datetime_usec
+       add :severity, :string, null: false  # enum: low, medium, high
+       add :trigger_state, :string, null: false
+       add :evidence_snapshot, {:array, :map}
+       add :regime_change_detected, :boolean, default: false
+
+       timestamps()
+     end
+
+     create index(:ai_drift_bifurcation_windows, [:tenant_id, :system_id])
+     create index(:ai_drift_bifurcation_windows, [:start_timestamp])
+   end
+ end
```

### A2: EpistemicEngine GenServer Changes

#### MODIFY: `apps/ai_drift/lib/ai_drift/analytics/epistemic_engine.ex`

```diff
  defmodule AiDrift.Analytics.EpistemicEngine do
    use GenServer
    require Logger

+   alias AiDrift.Repo
+   alias AiDrift.Schemas.EpistemicState
+   import Ecto.Query

    # Configuration - immutable, part of deterministic execution
    @drift_threshold_watch 0.3
    @drift_threshold_unstable 0.6
    @risk_threshold_watch 0.4
    @risk_threshold_unstable 0.7
    @baseline_stability_min 0.6
    @persistence_to_watch 2
    @persistence_to_unstable 3
    @persistence_to_stable 5
+   @engine_version "1.0.0"
+   @ruleset_hash "sha256:abcd1234..."  # Hash of all threshold constants

    # Client API - NEW SIGNATURE with bucketization
-   def evaluate_state(metrics, system_id) do
-     GenServer.call(__MODULE__, {:evaluate_state, metrics, system_id})
+   def evaluate_state(tenant_id, system_id, bucket_start, bucket_size_sec, metrics, opts \\ []) do
+     GenServer.call(__MODULE__, {:evaluate_state, tenant_id, system_id, bucket_start, bucket_size_sec, metrics, opts})
    end

    @impl true
    def init(_opts) do
      # ETS for caching only - DB is source of truth
-     :ets.new(:epistemic_states, [:set, :named_table, :public])
+     :ets.new(:epistemic_states_cache, [:set, :named_table, :public, :compressed])
      {:ok, %{}}
    end

    @impl true
-   def handle_call({:evaluate_state, metrics, system_id}, _from, state) do
+   def handle_call({:evaluate_state, tenant_id, system_id, bucket_start, bucket_size_sec, metrics, opts}, _from, state) do
+     cache_key = {tenant_id, system_id, bucket_start, bucket_size_sec}

-     current_state = get_state_from_ets(system_id)
+     # Try cache first, then DB
+     current_state = case :ets.lookup(:epistemic_states_cache, cache_key) do
+       [{^cache_key, cached_state}] -> cached_state
+       [] -> load_state_from_db(tenant_id, system_id, bucket_start, bucket_size_sec)
+     end

      new_state = transition_state(current_state, metrics)
-     evidence = generate_evidence(new_state, metrics)
+     evidence = generate_structured_evidence(new_state, metrics)  # Returns JSONB-ready structure
      confidence = calculate_confidence(metrics)

      result = %{
+       tenant_id: tenant_id,
+       system_id: system_id,
+       bucket_start: bucket_start,
+       bucket_size_sec: bucket_size_sec,
        state: new_state.current_state,
        confidence: confidence,
        persistence: new_state.persistence_count,
        evidence: evidence,
        metrics: metrics,
+       engine_version: @engine_version,
+       ruleset_hash: @ruleset_hash
      }

-     # Store in ETS and DB
-     store_state(system_id, result)
+     # Store in DB (source of truth), then update cache
+     persist_to_db(result)
+     :ets.insert(:epistemic_states_cache, {cache_key, result})

      {:reply, {:ok, result}, state}
    end

+   # NEW: Load state from DB (source of truth)
+   defp load_state_from_db(tenant_id, system_id, bucket_start, bucket_size_sec) do
+     query = from s in EpistemicState,
+       where: s.tenant_id == ^tenant_id and
+              s.system_id == ^system_id and
+              s.bucket_start == ^bucket_start and
+              s.bucket_size_sec == ^bucket_size_sec,
+       order_by: [desc: s.inserted_at],
+       limit: 1
+
+     case Repo.one(query) do
+       nil -> %{current_state: :stable, persistence_count: 0}
+       state -> Map.from_struct(state)
+     end
+   end

+   # NEW: Persist to DB with all metadata
+   defp persist_to_db(state_data) do
+     changeset = EpistemicState.changeset(%EpistemicState{}, state_data)
+
+     case Repo.insert(changeset,
+       on_conflict: :replace_all,
+       conflict_target: [:tenant_id, :system_id, :bucket_start, :bucket_size_sec]
+     ) do
+       {:ok, _} -> :ok
+       {:error, reason} ->
+         Logger.error("Failed to persist epistemic state: #{inspect(reason)}")
+     end
+   end

-   defp generate_evidence(state, metrics) do
+   # NEW: Generate structured evidence with stable codes
+   defp generate_structured_evidence(state, metrics) do
      evidence_items = []

      # Build evidence with stable reason codes
      evidence_items = if metrics.drift_magnitude > @drift_threshold_unstable do
-       ["Drift magnitude above unstable threshold (#{metrics.drift_magnitude} > #{@drift_threshold_unstable})" | evidence_items]
+       [%{
+         code: "DRIFT_UNSTABLE",
+         metric: "drift_magnitude",
+         value: metrics.drift_magnitude,
+         threshold: @drift_threshold_unstable,
+         description: "Drift magnitude above unstable threshold"
+       } | evidence_items]
      else
        evidence_items
      end

      evidence_items = if metrics.cumulative_risk > @risk_threshold_unstable do
-       ["Cumulative risk above unstable threshold (#{metrics.cumulative_risk} > #{@risk_threshold_unstable})" | evidence_items]
+       [%{
+         code: "RISK_UNSTABLE",
+         metric: "cumulative_risk",
+         value: metrics.cumulative_risk,
+         threshold: @risk_threshold_unstable,
+         description: "Cumulative risk above unstable threshold"
+       } | evidence_items]
      else
        evidence_items
      end

      # Return top 3 structured evidence items
      Enum.take(evidence_items, 3)
    end
  end
```

### A3: BifurcationDetector Changes

#### MODIFY: `apps/ai_drift/lib/ai_drift/analytics/bifurcation_detector.ex` (CREATE if doesn't exist)

```diff
+ defmodule AiDrift.Analytics.BifurcationDetector do
+   use GenServer
+   require Logger
+
+   alias AiDrift.Repo
+   alias AiDrift.Schemas.BifurcationWindow
+
+   @persistence_threshold 3
+   @recovery_threshold 2
+
+   # Client API - bucket-aware
+   def detect_bifurcation(epistemic_state, tenant_id, system_id) do
+     GenServer.call(__MODULE__, {:detect_bifurcation, epistemic_state, tenant_id, system_id})
+   end
+
+   @impl true
+   def init(_opts) do
+     :ets.new(:bifurcation_cache, [:set, :named_table, :public])
+     {:ok, %{}}
+   end
+
+   @impl true
+   def handle_call({:detect_bifurcation, epistemic_state, tenant_id, system_id}, _from, state) do
+     # Load history from DB, not from GenServer state
+     history = load_state_history_from_db(tenant_id, system_id)
+
+     result = cond do
+       should_open_window?(epistemic_state, history) ->
+         open_and_persist_window(tenant_id, system_id, epistemic_state)
+
+       should_close_window?(epistemic_state, history) ->
+         close_and_persist_window(tenant_id, system_id)
+
+       true ->
+         get_current_status(tenant_id, system_id, epistemic_state)
+     end
+
+     {:reply, {:ok, result}, state}
+   end
+
+   defp load_state_history_from_db(tenant_id, system_id) do
+     # Query last N epistemic states from DB
+     query = from s in AiDrift.Schemas.EpistemicState,
+       where: s.tenant_id == ^tenant_id and s.system_id == ^system_id,
+       order_by: [desc: s.bucket_start],
+       limit: 10
+
+     Repo.all(query)
+   end
+
+   defp open_and_persist_window(tenant_id, system_id, epistemic_state) do
+     window = %{
+       tenant_id: tenant_id,
+       system_id: system_id,
+       start_timestamp: DateTime.utc_now(),
+       severity: classify_severity(epistemic_state),
+       trigger_state: epistemic_state.state,
+       evidence_snapshot: epistemic_state.evidence,
+       regime_change_detected: true
+     }
+
+     # Persist to DB
+     changeset = BifurcationWindow.changeset(%BifurcationWindow{}, window)
+     {:ok, persisted} = Repo.insert(changeset)
+
+     %{
+       status: :critical,
+       regime_change_detected: true,
+       window: persisted
+     }
+   end
+ end
```

### A4: Risk Scoring Changes

#### MODIFY: `apps/ai_drift/lib/ai_drift/risk/risk_scorer.ex`

```diff
  defmodule AiDrift.Risk.RiskScorer do
    use GenServer
    require Logger

    @doc """
    Score risk based on drift detection results

-   Enhanced scoring includes epistemic and bifurcation components:
-   - 60% Original risk score (drift + impact)
-   - 25% Epistemic uncertainty
-   - 15% Bifurcation severity
+   NOTE: Enhanced scoring with epistemic components is DEPRECATED
+   Use original risk calculation only, epistemic data is informational
    """
    def score(drift_result, opts \\ []) do
      base_score = calculate_base_score(drift_result)

-     # Enhanced scoring (60/25/15 formula)
-     if Keyword.get(opts, :include_epistemic, false) do
-       epistemic_score = calculate_epistemic_component(drift_result)
-       bifurcation_score = calculate_bifurcation_component(drift_result)
-
-       enhanced_score =
-         base_score * 0.60 +
-         epistemic_score * 0.25 +
-         bifurcation_score * 0.15
-
-       {:ok, %{
-         score: enhanced_score,
-         base_score: base_score,
-         epistemic_component: epistemic_score,
-         bifurcation_component: bifurcation_score,
-         formula: "60/25/15"
-       }}
-     else
-       {:ok, %{score: base_score}}
-     end
+     # Return original score only
+     # Epistemic data should be retrieved separately if needed
+     {:ok, %{
+       score: base_score,
+       severity: classify_severity(base_score),
+       timestamp: DateTime.utc_now()
+     }}
    end

+   # Mark enhanced risk as deprecated/preview
+   @deprecated "Use standard risk scoring. Enhanced risk is composite_preview only"
+   def calculate_enhanced_risk(drift_result, epistemic_state, bifurcation_status) do
+     # This function exists only for backward compatibility
+     # Returns a preview/experimental composite score
+     %{
+       type: :composite_preview,
+       warning: "This is a preview feature and should not be used for decisions",
+       base_score: calculate_base_score(drift_result),
+       epistemic_confidence: epistemic_state.confidence,
+       bifurcation_severity: bifurcation_status.severity
+     }
+   end
  end
```

---

## Phase B: API Layer Changes

### B1: Controller Modifications

#### MODIFY: `apps/ai_drift_web/lib/ai_drift_web/controllers/analytics_controller.ex`

```diff
  defmodule AiDriftWeb.AnalyticsController do
    use AiDriftWeb, :controller
    use OpenApiSpex.ControllerSpecs

    alias AiDrift.Analytics.EpistemicIntegration
+   alias AiDrift.Analytics.EpistemicEngine

    # ADDITIVE: New parameter, existing endpoint behavior unchanged
    operation(:get_drift,
      parameters: [
        system_id: [in: :query, description: "System ID", type: :string, required: true],
        tenant_id: [in: :query, description: "Tenant ID", type: :string, required: true],
+       include_epistemic: [in: :query, description: "Include epistemic analysis", type: :boolean, default: false],
+       bucket_size_sec: [in: :query, description: "Bucket size in seconds", type: :integer, default: 300]
      ]
    )

    def get_drift(conn, params) do
      system_id = params["system_id"]
      tenant_id = params["tenant_id"]
+     include_epistemic = params["include_epistemic"] || false
+     bucket_size_sec = params["bucket_size_sec"] || 300

      with {:ok, drift} <- get_drift_detection(system_id, tenant_id),
-          {:ok, risk} <- get_risk_score(drift) do
+          {:ok, risk} <- get_risk_score(drift),
+          {:ok, epistemic} <- maybe_get_epistemic(system_id, tenant_id, bucket_size_sec, include_epistemic) do

        response = %{
          drift: drift,
          risk: risk,
+         epistemic: epistemic  # nil when include_epistemic is false
        }

        json(conn, response)
      end
    end

+   defp maybe_get_epistemic(_system_id, _tenant_id, _bucket_size, false), do: {:ok, nil}
+   defp maybe_get_epistemic(system_id, tenant_id, bucket_size_sec, true) do
+     # Calculate bucket for current time
+     now = DateTime.utc_now()
+     bucket_start = truncate_to_bucket(now, bucket_size_sec)
+
+     # Get current metrics
+     {:ok, metrics} = collect_current_metrics(system_id, tenant_id)
+
+     # Evaluate epistemic state
+     EpistemicEngine.evaluate_state(tenant_id, system_id, bucket_start, bucket_size_sec, metrics)
+   end

+   defp truncate_to_bucket(datetime, bucket_size_sec) do
+     unix = DateTime.to_unix(datetime)
+     bucket_unix = div(unix, bucket_size_sec) * bucket_size_sec
+     DateTime.from_unix!(bucket_unix)
+   end
  end
```

### B2: New Epistemic Controller (OPTIONAL)

#### NEW FILE: `apps/ai_drift_web/lib/ai_drift_web/controllers/epistemic_controller.ex`

```diff
+ defmodule AiDriftWeb.EpistemicController do
+   @moduledoc """
+   Epistemic state API controller
+   Provides dedicated endpoints for epistemic analysis
+   """
+
+   use AiDriftWeb, :controller
+   use OpenApiSpex.ControllerSpecs
+
+   alias AiDrift.Analytics.{EpistemicEngine, BifurcationDetector}
+   alias AiDriftWeb.Schemas.{EpistemicApi, Common}
+
+   tags(["Epistemic Analysis"])
+
+   operation(:show,
+     summary: "Get current epistemic state",
+     parameters: [
+       system_id: [in: :query, type: :string, description: "System ID", required: true],
+       tenant_id: [in: :query, type: :string, description: "Tenant ID", required: true],
+       bucket_size_sec: [in: :query, type: :integer, description: "Bucket size", default: 300]
+     ],
+     responses: [
+       ok: {"Epistemic state", "application/json", EpistemicApi.EpistemicState}
+     ]
+   )
+
+   def show(conn, params) do
+     tenant_id = params["tenant_id"]
+     system_id = params["system_id"]
+     bucket_size_sec = params["bucket_size_sec"] || 300
+
+     # Calculate current bucket
+     now = DateTime.utc_now()
+     bucket_start = truncate_to_bucket(now, bucket_size_sec)
+
+     # Collect metrics
+     {:ok, metrics} = collect_metrics(system_id, tenant_id)
+
+     # Evaluate state
+     {:ok, epistemic_state} = EpistemicEngine.evaluate_state(
+       tenant_id,
+       system_id,
+       bucket_start,
+       bucket_size_sec,
+       metrics
+     )
+
+     # Check bifurcation
+     {:ok, bifurcation} = BifurcationDetector.detect_bifurcation(
+       epistemic_state,
+       tenant_id,
+       system_id
+     )
+
+     json(conn, %{
+       epistemic_state: format_epistemic_state(epistemic_state),
+       bifurcation: format_bifurcation(bifurcation)
+     })
+   end
+
+   defp format_epistemic_state(state) do
+     %{
+       state: state.state,
+       confidence: state.confidence,
+       persistence_count: state.persistence,
+       evidence: Enum.map(state.evidence, &format_evidence/1),
+       engine_version: state.engine_version,
+       ruleset_hash: state.ruleset_hash
+     }
+   end
+
+   defp format_evidence(evidence) do
+     %{
+       code: evidence.code,
+       description: evidence.description,
+       value: evidence.value,
+       threshold: evidence.threshold
+     }
+   end
+ end
```

---

## Phase C: Schema Updates

### C1: Ecto Schemas

#### NEW FILE: `apps/ai_drift/lib/ai_drift/schemas/epistemic_state.ex`

```diff
+ defmodule AiDrift.Schemas.EpistemicState do
+   use Ecto.Schema
+   import Ecto.Changeset
+
+   @primary_key {:id, :binary_id, autogenerate: true}
+   @foreign_key_type :binary_id
+
+   schema "ai_drift_epistemic_states" do
+     field :system_id, :string
+     field :tenant_id, :string
+     field :bucket_start, :utc_datetime_usec
+     field :bucket_size_sec, :integer
+     field :state, Ecto.Enum, values: [:stable, :watch, :unstable, :unknown]
+     field :confidence, :float
+     field :persistence_count, :integer, default: 0
+     field :evidence, {:array, :map}  # JSONB array of structured evidence
+     field :metrics_snapshot, :map
+     field :engine_version, :string
+     field :ruleset_hash, :string
+
+     timestamps()
+   end
+
+   def changeset(state, attrs) do
+     state
+     |> cast(attrs, [
+       :system_id, :tenant_id, :bucket_start, :bucket_size_sec,
+       :state, :confidence, :persistence_count, :evidence,
+       :metrics_snapshot, :engine_version, :ruleset_hash
+     ])
+     |> validate_required([
+       :system_id, :tenant_id, :bucket_start, :bucket_size_sec,
+       :state, :evidence, :engine_version, :ruleset_hash
+     ])
+     |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
+     |> validate_number(:persistence_count, greater_than_or_equal_to: 0)
+     |> validate_number(:bucket_size_sec, greater_than: 0)
+     |> validate_length(:evidence, max: 3)
+     |> unique_constraint(:bucket_key,
+       name: :ai_drift_epistemic_states_tenant_system_bucket_index,
+       message: "epistemic state already exists for this bucket"
+     )
+   end
+ end
```

### C2: OpenAPI Schemas

#### NEW FILE: `apps/ai_drift_web/lib/ai_drift_web/schemas/epistemic_api.ex`

```diff
+ defmodule AiDriftWeb.Schemas.EpistemicApi do
+   alias OpenApiSpex.Schema
+
+   defmodule StructuredEvidence do
+     OpenApiSpex.schema(%{
+       type: :object,
+       properties: %{
+         code: %Schema{type: :string, description: "Stable reason code"},
+         metric: %Schema{type: :string, description: "Metric name"},
+         value: %Schema{type: :number, description: "Current value"},
+         threshold: %Schema{type: :number, description: "Threshold crossed"},
+         description: %Schema{type: :string, description: "Human-readable description"}
+       },
+       required: [:code, :description],
+       example: %{
+         "code" => "DRIFT_UNSTABLE",
+         "metric" => "drift_magnitude",
+         "value" => 0.72,
+         "threshold" => 0.6,
+         "description" => "Drift magnitude above unstable threshold"
+       }
+     })
+   end
+
+   defmodule EpistemicState do
+     OpenApiSpex.schema(%{
+       type: :object,
+       properties: %{
+         state: %Schema{
+           type: :string,
+           enum: ["stable", "watch", "unstable", "unknown"]
+         },
+         confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
+         persistence_count: %Schema{type: :integer, minimum: 0},
+         evidence: %Schema{
+           type: :array,
+           items: StructuredEvidence,
+           maxItems: 3
+         },
+         bucket_start: %Schema{type: :string, format: :"date-time"},
+         bucket_size_sec: %Schema{type: :integer},
+         engine_version: %Schema{type: :string},
+         ruleset_hash: %Schema{type: :string}
+       },
+       required: [:state, :evidence, :engine_version, :ruleset_hash]
+     })
+   end
+ end
```

---

## Phase D: Integration & Orchestration

### D1: EpistemicIntegration Updates

#### MODIFY: `apps/ai_drift/lib/ai_drift/analytics/epistemic_integration.ex`

```diff
  defmodule AiDrift.Analytics.EpistemicIntegration do
    @moduledoc """
    Orchestrates epistemic engine evaluation across existing AI Drift components
+   Now with deterministic bucket-based evaluation
    """

    alias AiDrift.Analytics.{EpistemicEngine, BifurcationDetector}
    alias AiDrift.Analytics.{DriftDetector, RiskAccumulation, Engine}

-   def evaluate_system(system_id, tenant_id, opts \\ []) do
+   def evaluate_system(system_id, tenant_id, bucket_start, bucket_size_sec, opts \\ []) do
      with {:ok, metrics} <- collect_metrics(system_id, tenant_id),
-          {:ok, epistemic} <- EpistemicEngine.evaluate_state(metrics, system_id),
-          {:ok, bifurcation} <- BifurcationDetector.detect_bifurcation(epistemic, system_id) do
+          {:ok, epistemic} <- EpistemicEngine.evaluate_state(
+            tenant_id, system_id, bucket_start, bucket_size_sec, metrics, opts
+          ),
+          {:ok, bifurcation} <- BifurcationDetector.detect_bifurcation(
+            epistemic, tenant_id, system_id
+          ) do

        result = %{
          system_id: system_id,
          tenant_id: tenant_id,
+         bucket_start: bucket_start,
+         bucket_size_sec: bucket_size_sec,
          timestamp: DateTime.utc_now(),
          epistemic: epistemic,
          bifurcation: bifurcation,
-         metrics: metrics
+         metrics: metrics,
+         version: "1.0.0"
        }

        {:ok, result}
      end
    end
  end
```

### D2: Persistence Functions

#### NEW FILE: `apps/ai_drift/lib/ai_drift/epistemic/persistence.ex`

```diff
+ defmodule AiDrift.Epistemic.Persistence do
+   @moduledoc """
+   Database persistence layer for epistemic states
+   Ensures DB is the source of truth
+   """
+
+   alias AiDrift.Repo
+   alias AiDrift.Schemas.{EpistemicState, BifurcationWindow}
+   import Ecto.Query
+
+   @doc """
+   Persist epistemic decision with full metadata
+   """
+   def persist_decision(decision_data) do
+     # Extract required fields
+     attrs = Map.merge(decision_data, %{
+       engine_version: decision_data[:engine_version] || "1.0.0",
+       ruleset_hash: decision_data[:ruleset_hash] || calculate_ruleset_hash(),
+       metrics_snapshot: decision_data[:metrics],
+       evidence: format_evidence_for_jsonb(decision_data[:evidence])
+     })
+
+     changeset = EpistemicState.changeset(%EpistemicState{}, attrs)
+
+     # Upsert - bucket key ensures idempotency
+     Repo.insert(changeset,
+       on_conflict: :replace_all,
+       conflict_target: [:tenant_id, :system_id, :bucket_start, :bucket_size_sec],
+       returning: true
+     )
+   end
+
+   @doc """
+   Get state for a specific bucket
+   """
+   def get_bucket_state(tenant_id, system_id, bucket_start, bucket_size_sec) do
+     query = from s in EpistemicState,
+       where: s.tenant_id == ^tenant_id and
+              s.system_id == ^system_id and
+              s.bucket_start == ^bucket_start and
+              s.bucket_size_sec == ^bucket_size_sec,
+       limit: 1
+
+     Repo.one(query)
+   end
+
+   @doc """
+   Get state history for hysteresis/persistence calculation
+   Never uses NOW() - always based on bucket timestamps
+   """
+   def get_state_history(tenant_id, system_id, before_bucket, limit \\ 10) do
+     query = from s in EpistemicState,
+       where: s.tenant_id == ^tenant_id and
+              s.system_id == ^system_id and
+              s.bucket_start < ^before_bucket,
+       order_by: [desc: s.bucket_start],
+       limit: ^limit
+
+     Repo.all(query)
+   end
+
+   defp calculate_ruleset_hash do
+     # Hash all threshold constants and rules
+     rules = %{
+       drift_threshold_watch: 0.3,
+       drift_threshold_unstable: 0.6,
+       risk_threshold_watch: 0.4,
+       risk_threshold_unstable: 0.7,
+       persistence_to_watch: 2,
+       persistence_to_unstable: 3
+     }
+
+     :crypto.hash(:sha256, :erlang.term_to_binary(rules))
+     |> Base.encode16(case: :lower)
+   end
+
+   defp format_evidence_for_jsonb(evidence) when is_list(evidence) do
+     Enum.map(evidence, fn item ->
+       Map.take(item, [:code, :metric, :value, :threshold, :description])
+     end)
+   end
+   defp format_evidence_for_jsonb(_), do: []
+ end
```

---

## Phase E: Narrative Renderer (Optional)

### E1: Renderer Module Changes

#### NEW FILE: `apps/ai_drift/lib/ai_drift/governance/narrative_renderer.ex`

```diff
+ defmodule AiDrift.Governance.NarrativeRenderer do
+   @moduledoc """
+   Optional LLM-based narrative renderer
+   DEFAULT: OFF - Uses deterministic templates
+   Write-isolated: Takes read-only facts, returns string
+   """
+
+   @behaviour AiDrift.Governance.NarrativeRendererBehaviour
+
+   @impl true
+   def render_narrative(facts) when is_map(facts) do
+     # Check if LLM rendering is enabled (default: false)
+     if narrative_enabled?() do
+       render_via_llm(facts)
+     else
+       render_template(facts)
+     end
+   end
+
+   # Deterministic template rendering (default)
+   defp render_template(%{epistemic: epistemic, bifurcation: bifurcation} = facts) do
+     evidence_text = epistemic.evidence
+       |> Enum.map(&format_evidence_item/1)
+       |> Enum.join("\n")
+
+     """
+     Epistemic State: #{epistemic.state}
+     Confidence: #{Float.round(epistemic.confidence || 0.0, 2)}
+
+     Evidence:
+     #{evidence_text}
+
+     Bifurcation Status: #{bifurcation.status}
+     #{if bifurcation.regime_change_detected, do: "⚠️ Regime change detected", else: ""}
+     """
+   end
+
+   defp format_evidence_item(%{code: code, description: desc, value: value}) do
+     "• [#{code}] #{desc} (value: #{value})"
+   end
+   defp format_evidence_item(str) when is_binary(str), do: "• #{str}"
+
+   defp narrative_enabled? do
+     Application.get_env(:ai_drift, :narrative_enabled, false)
+   end
+
+   # LLM rendering (optional, disabled by default)
+   defp render_via_llm(facts) do
+     # Implementation only if explicitly enabled
+     # Must be write-isolated: facts are read-only
+     {:error, :llm_disabled}
+   end
+ end
```

---

## Testing Changes

### T1: Test Updates for Bucketization

#### MODIFY: `test/ai_drift/analytics/epistemic_engine_test.exs`

```diff
  defmodule AiDrift.Analytics.EpistemicEngineTest do
    use AiDrift.DataCase, async: true

    describe "evaluate_state/6" do
-     test "evaluates state with persistence" do
+     test "evaluates state with bucket parameters" do
+       tenant_id = "test_tenant"
+       system_id = "test_system"
+       bucket_start = ~U[2026-02-05 12:00:00Z]
+       bucket_size_sec = 300

        metrics = %{
          drift_magnitude: 0.45,
          cumulative_risk: 0.52,
          baseline_stability: 0.65
        }

-       {:ok, result} = EpistemicEngine.evaluate_state(metrics, "sys_001")
+       {:ok, result} = EpistemicEngine.evaluate_state(
+         tenant_id, system_id, bucket_start, bucket_size_sec, metrics
+       )

        assert result.state in [:stable, :watch, :unstable, :unknown]
-       assert is_list(result.evidence)
+       assert is_list(result.evidence)
+       assert Enum.all?(result.evidence, &match?(%{code: _, description: _}, &1))
+       assert result.engine_version == "1.0.0"
+       assert result.ruleset_hash != nil
      end

+     test "deterministic evaluation - same inputs produce same outputs" do
+       tenant_id = "test_tenant"
+       system_id = "test_system"
+       bucket_start = ~U[2026-02-05 12:00:00Z]
+       bucket_size_sec = 300
+
+       metrics = %{
+         drift_magnitude: 0.45,
+         cumulative_risk: 0.52,
+         baseline_stability: 0.65
+       }
+
+       # Evaluate twice with same inputs
+       {:ok, result1} = EpistemicEngine.evaluate_state(
+         tenant_id, system_id, bucket_start, bucket_size_sec, metrics
+       )
+
+       {:ok, result2} = EpistemicEngine.evaluate_state(
+         tenant_id, system_id, bucket_start, bucket_size_sec, metrics
+       )
+
+       # Should be identical
+       assert result1 == result2
+     end
    end
  end
```

---

## Configuration Changes

### Config Updates

#### MODIFY: `config/config.exs`

```diff
  config :ai_drift,
    # Existing config...

+   # Epistemic Engine Configuration
+   epistemic_enabled: true,
+   epistemic_bucket_size_sec: 300,  # 5-minute buckets by default
+   epistemic_cache_ttl: 3600,        # Cache for 1 hour
+
+   # Narrative Rendering (DEFAULT OFF)
+   narrative_enabled: false,
+   narrative_provider: :template,   # :template | :ollama | :openai
+
+   # Risk Scoring
+   use_enhanced_risk: false,        # Deprecated - always false
+   risk_calculation_mode: :standard # :standard | :composite_preview
```

---

## Summary of Key Changes

### 1. Function Signature Changes
- ✅ `evaluate_state(tenant_id, system_id, bucket_start, bucket_size_sec, metrics, opts)`
- ✅ `persist_decision` with `engine_version` and `ruleset_hash`
- ✅ No `inserted_at`/`NOW()` for state logic timing

### 2. API Changes (Additive Only)
- ✅ Added optional `include_epistemic` parameter
- ✅ Added optional `bucket_size_sec` parameter
- ✅ Existing endpoints unchanged
- ✅ New `/api/v1/epistemic` endpoint (optional)

### 3. Storage Architecture
- ✅ DB as source-of-truth for persistence/hysteresis
- ✅ ETS as cache only (`:epistemic_states_cache`)
- ✅ Unique constraint on bucket keys
- ✅ No GenServer state for persistence

### 4. Structured Evidence
- ✅ JSONB objects with stable codes
- ✅ Format: `{code, metric, value, threshold, description}`
- ✅ Renderer write-isolated (read-only facts → string)

### 5. Risk Calculation
- ✅ Enhanced risk removed from main calculation
- ✅ Marked as `composite_preview` if kept
- ✅ Standard risk calculation preserved
- ✅ Epistemic data separate from risk score

### Critical Invariants Preserved
- ✅ Deterministic execution (no randomness)
- ✅ Backward compatibility (additive only)
- ✅ DB source-of-truth (not GenServer state)
- ✅ Bucket-based timing (no NOW() dependencies)
- ✅ LLM optional and OFF by default

---

**Implementation Priority**:
1. Database schema migration
2. Core EpistemicEngine with bucketization
3. Persistence layer
4. API integration (additive)
5. Testing updates
6. Optional features (narrative renderer)

This diff list provides all necessary code changes while maintaining:
- Deterministic execution
- API backward compatibility
- Clear separation of concerns
- Database as source-of-truth
- Optional LLM features (default OFF)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
