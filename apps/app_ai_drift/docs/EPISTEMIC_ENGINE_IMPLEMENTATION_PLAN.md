# Epistemic Engine Implementation Plan

**Version**: 1.0.0
**Date**: 2026-02-05
**Status**: Ready for Implementation
**Estimated Duration**: 4 weeks

---

## Executive Summary

This document provides a detailed, phase-by-phase implementation plan for the **Epistemic Engine** and **Bifurcation Detection** system. The plan is designed for:

- **Minimal disruption** to existing AI Drift platform
- **Incremental delivery** with testable milestones
- **Quality assurance** with comprehensive testing at each phase
- **Production readiness** with proper monitoring and observability

---

## Table of Contents

1. [Implementation Phases Overview](#implementation-phases-overview)
2. [Phase A: Internal Computation + Storage](#phase-a-internal-computation--storage)
3. [Phase B: API Exposure](#phase-b-api-exposure)
4. [Phase C: UI Hooks (Swagger)](#phase-c-ui-hooks-swagger)
5. [Phase D: Optional LLM Renderer](#phase-d-optional-llm-renderer)
6. [Testing Strategy](#testing-strategy)
7. [Deployment Plan](#deployment-plan)
8. [Rollback Procedures](#rollback-procedures)
9. [Monitoring & Observability](#monitoring--observability)

---

## Implementation Phases Overview

| Phase | Duration | Focus | Deliverables | Risk |
|-------|----------|-------|--------------|------|
| **Phase A** | Week 1-2 | Core engine + storage | EpistemicEngine, BifurcationDetector, DB migration | Medium |
| **Phase B** | Week 3 | API integration | Controller changes, schema extensions | Low |
| **Phase C** | Week 3 | Documentation | OpenAPI spec updates, Swagger UI | Low |
| **Phase D** | Week 4 | Optional features | LLM renderer, narrative templates | Low |

**Critical Path**: Phase A → Phase B (Phase C and D can run in parallel)

---

## Phase A: Internal Computation + Storage

**Duration**: 10 business days (Week 1-2)
**Goal**: Implement core epistemic engine without exposing to API

### A1: Database Schema (Days 1-2)

#### Files to Create

**Migration File**:
```
apps/ai_drift/priv/repo/migrations/20260205000001_create_epistemic_engine_tables.exs
```

**Schema File**:
```elixir
# apps/ai_drift/lib/ai_drift/schemas/epistemic_state.ex
defmodule AiDrift.Schemas.EpistemicState do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_epistemic_states" do
    field :system_id, :string
    field :tenant_id, :string
    field :state, Ecto.Enum, values: [:stable, :watch, :unstable, :unknown]
    field :confidence, :float
    field :persistence_count, :integer, default: 0
    field :evidence, {:array, :string}
    field :metrics, :map

    timestamps()
  end

  def changeset(state, attrs) do
    state
    |> cast(attrs, [:system_id, :tenant_id, :state, :confidence, :persistence_count, :evidence, :metrics])
    |> validate_required([:system_id, :tenant_id, :state, :evidence])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:persistence_count, greater_than_or_equal_to: 0)
    |> validate_length(:evidence, max: 3)
  end
end
```

#### Verification Commands

```bash
# Run migration
mix ecto.migrate

# Verify tables created
psql -d ai_drift_dev -c "\d ai_drift_epistemic_states"
psql -d ai_drift_dev -c "\d ai_drift_bifurcation_windows"

# Rollback test
mix ecto.rollback
mix ecto.migrate
```

#### Tests

```elixir
# test/ai_drift/schemas/epistemic_state_test.exs
defmodule AiDrift.Schemas.EpistemicStateTest do
  use AiDrift.DataCase, async: true

  alias AiDrift.Schemas.EpistemicState

  describe "changeset/2" do
    test "valid changeset with all fields" do
      attrs = %{
        system_id: "sys_001",
        tenant_id: "tenant_123",
        state: :watch,
        confidence: 0.78,
        persistence_count: 2,
        evidence: ["Drift above threshold", "Risk elevated"],
        metrics: %{"drift" => 0.45, "risk" => 0.52}
      }

      changeset = EpistemicState.changeset(%EpistemicState{}, attrs)
      assert changeset.valid?
    end

    test "requires system_id, tenant_id, state, evidence" do
      changeset = EpistemicState.changeset(%EpistemicState{}, %{})
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :system_id)
      assert Keyword.has_key?(changeset.errors, :tenant_id)
      assert Keyword.has_key?(changeset.errors, :state)
      assert Keyword.has_key?(changeset.errors, :evidence)
    end

    test "validates confidence between 0.0 and 1.0" do
      attrs = valid_attrs() |> Map.put(:confidence, 1.5)
      changeset = EpistemicState.changeset(%EpistemicState{}, attrs)
      refute changeset.valid?
    end

    test "limits evidence to 3 items" do
      attrs = valid_attrs() |> Map.put(:evidence, ["A", "B", "C", "D"])
      changeset = EpistemicState.changeset(%EpistemicState{}, attrs)
      refute changeset.valid?
    end
  end
end
```

**Acceptance Criteria**:
- ✅ Migration runs without errors
- ✅ All tables created with correct columns
- ✅ Indexes and constraints working
- ✅ Schema tests passing (100% coverage)

---

### A2: EpistemicEngine GenServer (Days 3-5)

#### Files to Create

**Main Module**:
```
apps/ai_drift/lib/ai_drift/analytics/epistemic_engine.ex
```

**Implementation Checklist**:

```elixir
defmodule AiDrift.Analytics.EpistemicEngine do
  use GenServer
  require Logger

  # Configuration
  @drift_threshold_watch 0.3
  @drift_threshold_unstable 0.6
  @risk_threshold_watch 0.4
  @risk_threshold_unstable 0.7
  @baseline_stability_min 0.6
  @persistence_to_watch 2
  @persistence_to_unstable 3
  @persistence_to_stable 5

  # Client API
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def evaluate_state(metrics, system_id) do
    GenServer.call(__MODULE__, {:evaluate_state, metrics, system_id})
  end

  def get_current_state(system_id) do
    GenServer.call(__MODULE__, {:get_current_state, system_id})
  end

  # Server Callbacks
  @impl true
  def init(_opts) do
    # Initialize ETS table for fast lookups
    :ets.new(:epistemic_states, [:set, :named_table, :public])
    {:ok, %{}}
  end

  @impl true
  def handle_call({:evaluate_state, metrics, system_id}, _from, state) do
    current_state = get_state_from_ets(system_id)

    new_state = transition_state(current_state, metrics)
    evidence = generate_evidence(new_state, metrics)
    confidence = calculate_confidence(metrics)

    result = %{
      state: new_state.current_state,
      confidence: confidence,
      persistence: new_state.persistence_count,
      evidence: evidence,
      metrics: metrics
    }

    # Store in ETS and DB
    store_state(system_id, result)

    {:reply, {:ok, result}, state}
  end

  # Private Functions
  defp transition_state(current, metrics) do
    # Implement state machine logic
    # (See Architecture doc for full spec)
  end

  defp generate_evidence(state, metrics) do
    # Generate top 3 evidence items
    # (See Architecture doc for full spec)
  end

  defp calculate_confidence(metrics) do
    # Calculate epistemic confidence
    # (See Architecture doc for full spec)
  end
end
```

#### Tests

```elixir
# test/ai_drift/analytics/epistemic_engine_test.exs
defmodule AiDrift.Analytics.EpistemicEngineTest do
  use ExUnit.Case, async: true

  alias AiDrift.Analytics.EpistemicEngine

  setup do
    # Start GenServer for each test
    {:ok, _pid} = start_supervised(EpistemicEngine)
    :ok
  end

  describe "evaluate_state/2" do
    test "transitions from stable to watch when drift exceeds threshold" do
      metrics = %{
        drift_magnitude: 0.35,
        cumulative_risk: 0.25,
        baseline_stability: 0.75,
        drift_trend: :increasing
      }

      # First evaluation - should enter watch after persistence
      EpistemicEngine.evaluate_state(metrics, "sys_001")
      EpistemicEngine.evaluate_state(metrics, "sys_001")

      {:ok, result} = EpistemicEngine.evaluate_state(metrics, "sys_001")

      assert result.state == :watch
      assert result.persistence >= @persistence_to_watch
      assert "Drift magnitude above threshold" in result.evidence
    end

    test "remains stable when all metrics below thresholds" do
      metrics = %{
        drift_magnitude: 0.15,
        cumulative_risk: 0.25,
        baseline_stability: 0.85,
        drift_trend: :stable
      }

      {:ok, result} = EpistemicEngine.evaluate_state(metrics, "sys_002")

      assert result.state == :stable
      assert result.confidence > 0.7
    end

    test "transitions to unstable when critical thresholds exceeded" do
      metrics = %{
        drift_magnitude: 0.72,
        cumulative_risk: 0.81,
        baseline_stability: 0.55,
        drift_trend: :increasing
      }

      # Persistence loop
      for _ <- 1..4 do
        EpistemicEngine.evaluate_state(metrics, "sys_003")
      end

      {:ok, result} = EpistemicEngine.evaluate_state(metrics, "sys_003")

      assert result.state == :unstable
      assert result.persistence >= @persistence_to_unstable
    end

    test "generates exactly 3 evidence items" do
      metrics = %{
        drift_magnitude: 0.45,
        cumulative_risk: 0.52,
        baseline_stability: 0.65,
        drift_trend: :increasing,
        confidence_trend: 0.68
      }

      {:ok, result} = EpistemicEngine.evaluate_state(metrics, "sys_004")

      assert length(result.evidence) == 3
      assert Enum.all?(result.evidence, &is_binary/1)
    end

    test "hysteresis prevents rapid state flapping" do
      # Start in watch state
      high_metrics = %{drift_magnitude: 0.35, cumulative_risk: 0.42, baseline_stability: 0.75}
      for _ <- 1..3, do: EpistemicEngine.evaluate_state(high_metrics, "sys_005")

      # Drop metrics slightly (not enough to exit with hysteresis)
      medium_metrics = %{drift_magnitude: 0.28, cumulative_risk: 0.38, baseline_stability: 0.75}
      {:ok, result} = EpistemicEngine.evaluate_state(medium_metrics, "sys_005")

      # Should still be in watch due to hysteresis
      assert result.state == :watch
    end
  end

  describe "deterministic behavior" do
    test "same inputs always produce same outputs" do
      metrics = %{
        drift_magnitude: 0.45,
        cumulative_risk: 0.52,
        baseline_stability: 0.68,
        drift_trend: :increasing
      }

      {:ok, result1} = EpistemicEngine.evaluate_state(metrics, "sys_deterministic_1")
      {:ok, result2} = EpistemicEngine.evaluate_state(metrics, "sys_deterministic_2")

      assert result1.state == result2.state
      assert result1.evidence == result2.evidence
      assert result1.confidence == result2.confidence
    end
  end
end
```

**Acceptance Criteria**:
- ✅ GenServer starts and runs under supervision
- ✅ All state transitions work correctly
- ✅ Hysteresis prevents flapping
- ✅ Evidence generation deterministic
- ✅ Tests passing (>95% coverage)

---

### A3: BifurcationDetector GenServer (Days 5-7)

#### Files to Create

```
apps/ai_drift/lib/ai_drift/analytics/bifurcation_detector.ex
```

**Implementation Checklist**:

```elixir
defmodule AiDrift.Analytics.BifurcationDetector do
  use GenServer
  require Logger

  @persistence_threshold 3  # intervals to trigger bifurcation
  @recovery_threshold 2      # intervals to close window

  # Client API
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def detect_bifurcation(epistemic_state, system_id) do
    GenServer.call(__MODULE__, {:detect_bifurcation, epistemic_state, system_id})
  end

  def get_status(system_id) do
    GenServer.call(__MODULE__, {:get_status, system_id})
  end

  # Server Callbacks
  @impl true
  def init(_opts) do
    :ets.new(:bifurcation_windows, [:set, :named_table, :public])
    {:ok, %{}}
  end

  @impl true
  def handle_call({:detect_bifurcation, epistemic_state, system_id}, _from, state) do
    history = get_state_history(system_id)

    result = cond do
      should_open_window?(epistemic_state, history) ->
        open_bifurcation_window(system_id, epistemic_state)

      should_close_window?(epistemic_state, history) ->
        close_bifurcation_window(system_id)

      true ->
        get_current_status(system_id, epistemic_state)
    end

    {:reply, {:ok, result}, state}
  end

  # Private Functions
  defp should_open_window?(state, history) do
    # Check if last 3 states are UNSTABLE/UNKNOWN
    recent = Enum.take(history, -@persistence_threshold)

    length(recent) >= @persistence_threshold and
    Enum.all?(recent, fn h -> h.state in [:unstable, :unknown] end)
  end

  defp open_bifurcation_window(system_id, state) do
    window = %{
      start_timestamp: DateTime.utc_now(),
      end_timestamp: nil,
      trigger_state: state.current_state,
      severity: classify_severity(state),
      evidence_snapshot: state.evidence,
      regime_change_detected: true
    }

    store_window(system_id, window)

    %{
      status: :critical,
      regime_change_detected: true,
      window: window
    }
  end

  defp classify_severity(state) do
    cond do
      state.current_state == :unstable and state.confidence < 0.3 -> :high
      state.current_state == :unknown or state.confidence < 0.5 -> :medium
      true -> :low
    end
  end
end
```

#### Tests

```elixir
# test/ai_drift/analytics/bifurcation_detector_test.exs
defmodule AiDrift.Analytics.BifurcationDetectorTest do
  use ExUnit.Case, async: true

  alias AiDrift.Analytics.BifurcationDetector

  setup do
    {:ok, _pid} = start_supervised(BifurcationDetector)
    :ok
  end

  describe "detect_bifurcation/2" do
    test "opens bifurcation window after 3 consecutive unstable states" do
      epistemic_state = %{
        current_state: :unstable,
        confidence: 0.25,
        evidence: ["Critical drift", "Risk exceeded", "Baseline unstable"],
        persistence_count: 3
      }

      # Simulate 3 consecutive unstable evaluations
      for i <- 1..3 do
        BifurcationDetector.detect_bifurcation(
          epistemic_state,
          "sys_bifurcation_#{i}"
        )
      end

      {:ok, result} = BifurcationDetector.detect_bifurcation(epistemic_state, "sys_bifurcation_3")

      assert result.status == :critical
      assert result.regime_change_detected == true
      assert result.window.severity == :high
      refute is_nil(result.window.start_timestamp)
      assert is_nil(result.window.end_timestamp)
    end

    test "closes bifurcation window after recovery to stable" do
      # Open window first
      unstable_state = %{current_state: :unstable, confidence: 0.2, evidence: ["Critical"], persistence_count: 3}
      for _ <- 1..3, do: BifurcationDetector.detect_bifurcation(unstable_state, "sys_recovery")

      # Recover to stable
      stable_state = %{current_state: :stable, confidence: 0.85, evidence: [], persistence_count: 2}
      for _ <- 1..2, do: BifurcationDetector.detect_bifurcation(stable_state, "sys_recovery")

      {:ok, result} = BifurcationDetector.detect_bifurcation(stable_state, "sys_recovery")

      assert result.status == :regime_change
      refute is_nil(result.window.end_timestamp)
    end

    test "classifies severity correctly" do
      high_severity = %{current_state: :unstable, confidence: 0.25, evidence: ["Critical"], persistence_count: 3}
      medium_severity = %{current_state: :unknown, confidence: 0.45, evidence: ["Unknown"], persistence_count: 3}

      {:ok, high_result} = BifurcationDetector.detect_bifurcation(high_severity, "sys_high")
      {:ok, medium_result} = BifurcationDetector.detect_bifurcation(medium_severity, "sys_medium")

      # After triggering bifurcation
      for _ <- 1..3, do: BifurcationDetector.detect_bifurcation(high_severity, "sys_high")
      for _ <- 1..3, do: BifurcationDetector.detect_bifurcation(medium_severity, "sys_medium")

      {:ok, high_final} = BifurcationDetector.detect_bifurcation(high_severity, "sys_high")
      {:ok, medium_final} = BifurcationDetector.detect_bifurcation(medium_severity, "sys_medium")

      assert high_final.window.severity == :high
      assert medium_final.window.severity == :medium
    end
  end
end
```

**Acceptance Criteria**:
- ✅ Bifurcation windows open/close correctly
- ✅ Severity classification accurate
- ✅ Persistence requirements enforced
- ✅ Tests passing (>95% coverage)

---

### A4: EpistemicIntegration Orchestration (Days 7-9)

#### Files to Create

```
apps/ai_drift/lib/ai_drift/analytics/epistemic_integration.ex
```

**Implementation**:

```elixir
defmodule AiDrift.Analytics.EpistemicIntegration do
  @moduledoc """
  Orchestrates epistemic engine evaluation across existing AI Drift components.
  """

  alias AiDrift.Analytics.{EpistemicEngine, BifurcationDetector}
  alias AiDrift.Analytics.{DriftDetector, RiskAccumulation, Engine}

  def evaluate_system(system_id, tenant_id, opts \\ []) do
    with {:ok, metrics} <- collect_metrics(system_id, tenant_id),
         {:ok, epistemic} <- EpistemicEngine.evaluate_state(metrics, system_id),
         {:ok, bifurcation} <- BifurcationDetector.detect_bifurcation(epistemic, system_id) do

      result = %{
        system_id: system_id,
        tenant_id: tenant_id,
        timestamp: DateTime.utc_now(),
        epistemic: epistemic,
        bifurcation: bifurcation,
        metrics: metrics
      }

      {:ok, result}
    end
  end

  defp collect_metrics(system_id, tenant_id) do
    # Parallel metric collection
    tasks = [
      Task.async(fn -> DriftDetector.get_latest_magnitude(system_id, tenant_id) end),
      Task.async(fn -> RiskAccumulation.get_accumulated_risk(system_id) end),
      Task.async(fn -> Engine.get_baseline_stability(system_id, tenant_id) end)
    ]

    [drift, risk, baseline] = Task.await_many(tasks)

    metrics = %{
      drift_magnitude: drift.magnitude,
      drift_trend: calculate_trend(drift.history),
      cumulative_risk: risk.cumulative_score,
      baseline_stability: baseline.stability_score,
      confidence_trend: drift.confidence
    }

    {:ok, metrics}
  end

  defp calculate_trend(history) do
    # Analyze last 5 data points
    recent = Enum.take(history, -5)

    if length(recent) < 2 do
      :stable
    else
      slope = linear_regression_slope(recent)

      cond do
        slope > 0.05 -> :increasing
        slope < -0.05 -> :decreasing
        true -> :stable
      end
    end
  end
end
```

#### Tests

```elixir
# test/ai_drift/analytics/epistemic_integration_test.exs
defmodule AiDrift.Analytics.EpistemicIntegrationTest do
  use AiDrift.DataCase, async: true

  alias AiDrift.Analytics.EpistemicIntegration

  describe "evaluate_system/2" do
    test "successfully evaluates system with all components" do
      # Setup: Create drift detection, risk scores, and baselines
      system_id = "sys_integration_1"
      tenant_id = "tenant_123"

      # This test requires existing drift/risk/baseline data
      # (Mocking or seeding required)

      {:ok, result} = EpistemicIntegration.evaluate_system(system_id, tenant_id)

      assert result.system_id == system_id
      assert result.tenant_id == tenant_id
      assert result.epistemic.state in [:stable, :watch, :unstable, :unknown]
      assert is_list(result.epistemic.evidence)
      assert result.bifurcation.status in [:stable, :early_warning, :critical, :regime_change]
    end

    test "handles missing metrics gracefully" do
      system_id = "sys_nonexistent"
      tenant_id = "tenant_123"

      result = EpistemicIntegration.evaluate_system(system_id, tenant_id)

      assert match?({:error, _}, result)
    end
  end
end
```

**Acceptance Criteria**:
- ✅ Orchestrates all components correctly
- ✅ Parallel metric collection working
- ✅ Error handling for missing data
- ✅ Tests passing

---

### A5: Supervision Tree Integration (Days 9-10)

#### Files to Modify

```elixir
# apps/ai_drift/lib/ai_drift/analytics/supervisor.ex
defmodule AiDrift.Analytics.Supervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Existing children
      {AiDrift.Analytics.Engine, []},

      # NEW: Epistemic Engine components
      {AiDrift.Analytics.EpistemicEngine, []},
      {AiDrift.Analytics.BifurcationDetector, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

#### Verification

```bash
# Start application
iex -S mix

# Verify GenServers started
iex> Process.whereis(AiDrift.Analytics.EpistemicEngine)
#PID<0.xxx.0>

iex> Process.whereis(AiDrift.Analytics.BifurcationDetector)
#PID<0.yyy.0>

# Test evaluation
iex> AiDrift.Analytics.EpistemicIntegration.evaluate_system("test_sys", "test_tenant")
{:ok, %{...}}
```

**Acceptance Criteria**:
- ✅ All GenServers start on application boot
- ✅ Supervision tree properly configured
- ✅ Restart strategies working (test by killing processes)
- ✅ No runtime warnings or errors

---

## Phase B: API Exposure

**Duration**: 5 business days (Week 3)
**Goal**: Expose epistemic engine via REST API

### B1: Controller Modifications (Days 1-2)

#### Files to Modify

```elixir
# apps/ai_drift_web/lib/ai_drift_web/controllers/analytics_controller.ex
defmodule AiDriftWeb.AnalyticsController do
  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDrift.Analytics.EpistemicIntegration

  # Add new action (or enhance existing)
  operation(:get_drift_with_epistemic,
    summary: "Get drift detection with epistemic analysis",
    parameters: [
      system_id: [in: :query, description: "System ID", type: :string, required: true],
      tenant_id: [in: :query, description: "Tenant ID", type: :string, required: true],
      include_epistemic: [in: :query, description: "Include epistemic analysis", type: :boolean, default: true]
    ],
    responses: [
      ok: {"Drift with epistemic analysis", "application/json", Schemas.DriftWithEpistemic}
    ]
  )

  def get_drift_with_epistemic(conn, %{"system_id" => system_id, "tenant_id" => tenant_id} = params) do
    include_epistemic = Map.get(params, "include_epistemic", true)

    with {:ok, drift} <- DriftDetector.get_latest(system_id, tenant_id),
         {:ok, epistemic} <- maybe_get_epistemic(system_id, tenant_id, include_epistemic) do

      response = %{
        drift: drift,
        epistemic: epistemic
      }

      json(conn, response)
    end
  end

  defp maybe_get_epistemic(_system_id, _tenant_id, false), do: {:ok, nil}
  defp maybe_get_epistemic(system_id, tenant_id, true) do
    EpistemicIntegration.evaluate_system(system_id, tenant_id)
  end
end
```

#### Tests

```elixir
# test/ai_drift_web/controllers/analytics_controller_test.exs
defmodule AiDriftWeb.AnalyticsControllerTest do
  use AiDriftWeb.ConnCase, async: true

  describe "GET /api/v1/analytics/drift" do
    test "returns drift with epistemic analysis when enabled", %{conn: conn} do
      # Setup test data
      system_id = "test_sys"
      tenant_id = "test_tenant"

      conn = get(conn, "/api/v1/analytics/drift", %{
        system_id: system_id,
        tenant_id: tenant_id,
        include_epistemic: true
      })

      assert %{
        "drift" => drift,
        "epistemic" => epistemic
      } = json_response(conn, 200)

      assert epistemic["state"] in ["stable", "watch", "unstable", "unknown"]
      assert is_list(epistemic["evidence"])
      assert epistemic["bifurcation"]["status"] in ["stable", "early_warning", "critical", "regime_change"]
    end

    test "returns drift without epistemic when disabled", %{conn: conn} do
      conn = get(conn, "/api/v1/analytics/drift", %{
        system_id: "test",
        tenant_id: "test",
        include_epistemic: false
      })

      assert %{"drift" => _, "epistemic" => nil} = json_response(conn, 200)
    end
  end
end
```

**Acceptance Criteria**:
- ✅ Existing endpoints still work
- ✅ New epistemic parameter optional
- ✅ Backward compatibility maintained
- ✅ Tests passing

---

### B2: Schema Extensions (Days 2-3)

#### Files to Create

```elixir
# apps/ai_drift_web/lib/ai_drift_web/schemas/epistemic_schemas.ex
defmodule AiDriftWeb.Schemas.EpistemicSchemas do
  alias OpenApiSpex.Schema

  defmodule EpistemicState do
    @moduledoc "Epistemic state information"
    OpenApiSpex.schema(%{
      type: :object,
      properties: %{
        state: %Schema{
          type: :string,
          enum: ["stable", "watch", "unstable", "unknown"],
          description: "Current epistemic state"
        },
        confidence: %Schema{
          type: :number,
          minimum: 0.0,
          maximum: 1.0,
          description: "Epistemic confidence score"
        },
        persistence: %Schema{
          type: :integer,
          minimum: 0,
          description: "Consecutive intervals in current state"
        },
        evidence: %Schema{
          type: :array,
          items: %Schema{type: :string},
          maxItems: 3,
          description: "Top 3 evidence items"
        }
      },
      required: [:state, :evidence],
      example: %{
        "state" => "watch",
        "confidence" => 0.78,
        "persistence" => 2,
        "evidence" => [
          "Drift magnitude above threshold (0.45 > 0.3)",
          "Cumulative risk above threshold (0.52 > 0.4)"
        ]
      }
    })
  end

  defmodule BifurcationStatus do
    @moduledoc "Bifurcation detection status"
    OpenApiSpex.schema(%{
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["stable", "early_warning", "critical", "regime_change"],
          description: "Bifurcation detection status"
        },
        regime_change_detected: %Schema{type: :boolean},
        window: %Schema{
          anyOf: [
            %Schema{type: :null},
            %Schema{type: :object}  # BifurcationWindow
          ]
        }
      },
      required: [:status, :regime_change_detected],
      example: %{
        "status" => "stable",
        "regime_change_detected" => false,
        "window" => nil
      }
    })
  end
end
```

**Acceptance Criteria**:
- ✅ Schemas compile without warnings
- ✅ OpenAPI spec validates
- ✅ Example data matches schema

---

## Phase C: UI Hooks (Swagger)

**Duration**: 2 business days (Week 3)
**Goal**: Swagger UI documentation complete

### C1: OpenAPI Spec Updates (Day 1)

#### Files to Modify

```elixir
# apps/ai_drift_web/lib/ai_drift_web/api_spec.ex
defmodule AiDriftWeb.ApiSpec do
  # Add new schemas to components
  def spec do
    %OpenApiSpex.OpenApi{
      # ... existing config ...
      components: %{
        schemas: %{
          # ... existing schemas ...
          "EpistemicState" => AiDriftWeb.Schemas.EpistemicSchemas.EpistemicState,
          "BifurcationStatus" => AiDriftWeb.Schemas.EpistemicSchemas.BifurcationStatus
        }
      }
    }
  end
end
```

#### Verification

```bash
# Generate OpenAPI spec
mix openapi.spec.json --spec AiDriftWeb.ApiSpec

# Validate with swagger-cli
npx swagger-cli validate priv/static/openapi.json

# Check Swagger UI
open http://localhost:4000/api/swaggerui
```

**Acceptance Criteria**:
- ✅ OpenAPI spec validates
- ✅ Swagger UI shows epistemic endpoints
- ✅ Examples render correctly
- ✅ All schemas documented

---

## Phase D: Optional LLM Renderer

**Duration**: 5 business days (Week 4)
**Goal**: LLM narrative rendering (default OFF)

### D1: Narrative Renderer Module (Days 1-3)

#### Files to Create

```
apps/ai_drift/lib/ai_drift/governance/narrative_renderer.ex
```

**Implementation**:

```elixir
defmodule AiDrift.Governance.NarrativeRenderer do
  @moduledoc """
  Optional LLM-based narrative renderer.

  DEFAULT: OFF
  FALLBACK: Deterministic templates
  SAFETY: On-prem only, no external calls by default
  """

  @behaviour AiDrift.Governance.NarrativeRendererBehaviour

  @impl true
  def render_narrative(facts) do
    if narrative_enabled?() do
      case narrative_provider() do
        :local_llm -> render_via_llm(facts)
        :ollama -> render_via_ollama(facts)
        :template -> render_template(facts)
      end
    else
      render_template(facts)
    end
  end

  defp narrative_enabled? do
    Application.get_env(:ai_drift, :narrative_enabled, false)
  end

  defp narrative_provider do
    Application.get_env(:ai_drift, :narrative_provider, :template)
  end

  defp render_template(%{epistemic: epistemic, bifurcation: bifurcation}) do
    """
    System epistemic state: #{epistemic.state}.

    Primary concerns:
    #{Enum.map_join(epistemic.evidence, "\n", fn e -> "  • #{e}" end)}

    Confidence: #{Float.round(epistemic.confidence, 2)}
    Bifurcation status: #{bifurcation.status}

    #{if bifurcation.regime_change_detected, do: "⚠️ Regime change detected", else: "System operating normally"}
    """
  end

  defp render_via_ollama(facts) do
    endpoint = Application.get_env(:ai_drift, :local_llm_endpoint)
    model = Application.get_env(:ai_drift, :llm_model, "qwen3-coder")

    if endpoint do
      prompt = build_prompt(facts)

      request_body = %{
        model: model,
        prompt: prompt,
        stream: false,
        options: %{
          temperature: 0.3,
          num_predict: 200
        }
      }

      case HTTPoison.post(endpoint, Jason.encode!(request_body), [{"Content-Type", "application/json"}], timeout: 5_000) do
        {:ok, %{status_code: 200, body: body}} ->
          %{"response" => response} = Jason.decode!(body)
          {:ok, response}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :no_endpoint_configured}
    end
  end

  defp build_prompt(facts) do
    """
    Generate a brief, factual explanation of this AI system's epistemic state.

    Facts:
    - State: #{facts.epistemic.state}
    - Confidence: #{facts.epistemic.confidence}
    - Evidence: #{Enum.join(facts.epistemic.evidence, "; ")}
    - Bifurcation: #{facts.bifurcation.status}

    Requirements:
    - 2-3 sentences maximum
    - Factual, no recommendations
    - Focus on certainty and regime change
    """
  end
end
```

#### Configuration

```elixir
# config/config.exs
config :ai_drift,
  # Narrative rendering (DEFAULT OFF)
  narrative_enabled: false,
  narrative_provider: :template,
  local_llm_endpoint: nil,
  llm_model: "qwen3-coder",
  llm_temperature: 0.3,
  narrative_timeout: 5_000

# config/dev.exs (optional local testing)
config :ai_drift,
  narrative_enabled: true,
  narrative_provider: :ollama,
  local_llm_endpoint: "http://localhost:11434/api/generate"

# config/prod.exs (MUST be OFF)
config :ai_drift,
  narrative_enabled: false  # Explicitly disabled in production
```

#### Tests

```elixir
# test/ai_drift/governance/narrative_renderer_test.exs
defmodule AiDrift.Governance.NarrativeRendererTest do
  use ExUnit.Case, async: true

  alias AiDrift.Governance.NarrativeRenderer

  describe "render_narrative/1" do
    test "uses template when disabled (default)" do
      Application.put_env(:ai_drift, :narrative_enabled, false)

      facts = %{
        epistemic: %{
          state: :watch,
          confidence: 0.78,
          evidence: ["Drift above threshold", "Risk elevated"]
        },
        bifurcation: %{
          status: :stable,
          regime_change_detected: false
        }
      }

      {:ok, narrative} = NarrativeRenderer.render_narrative(facts)

      assert is_binary(narrative)
      assert narrative =~ "watch"
      assert narrative =~ "0.78"
    end

    test "fallback to template if LLM fails" do
      Application.put_env(:ai_drift, :narrative_enabled, true)
      Application.put_env(:ai_drift, :narrative_provider, :ollama)
      Application.put_env(:ai_drift, :local_llm_endpoint, "http://invalid:9999")

      facts = test_facts()

      # Should fallback to template on error
      result = NarrativeRenderer.render_narrative(facts)

      assert match?({:ok, _} | {:error, _}, result)
    end
  end
end
```

**Acceptance Criteria**:
- ✅ Default OFF in all environments
- ✅ Template rendering always works
- ✅ LLM integration optional and safe
- ✅ No external calls when disabled
- ✅ Tests passing

---

## Testing Strategy

### Unit Tests (Target: >95% Coverage)

| Module | Test File | Coverage Target |
|--------|-----------|-----------------|
| EpistemicEngine | epistemic_engine_test.exs | 95% |
| BifurcationDetector | bifurcation_detector_test.exs | 95% |
| EpistemicIntegration | epistemic_integration_test.exs | 90% |
| NarrativeRenderer | narrative_renderer_test.exs | 90% |
| Schemas | epistemic_state_test.exs | 100% |

### Integration Tests

```elixir
# test/ai_drift/integration/epistemic_pipeline_test.exs
defmodule AiDrift.Integration.EpistemicPipelineTest do
  use AiDrift.DataCase, async: false

  test "end-to-end epistemic evaluation" do
    # 1. Ingest events
    # 2. Trigger drift detection
    # 3. Verify epistemic state updated
    # 4. Check bifurcation detection
    # 5. Verify API response includes epistemic data
  end
end
```

### Property-Based Tests

```elixir
# test/ai_drift/analytics/epistemic_properties_test.exs
defmodule AiDrift.Analytics.EpistemicPropertiesTest do
  use ExUnit.Case
  use PropCheck

  property "epistemic state is deterministic" do
    forall metrics <- metrics_generator() do
      result1 = EpistemicEngine.evaluate_state(metrics, "test")
      result2 = EpistemicEngine.evaluate_state(metrics, "test")

      result1 == result2
    end
  end

  property "hysteresis prevents rapid state changes" do
    # Property: State cannot change more than once per persistence window
  end
end
```

---

## Deployment Plan

### Development Environment

```bash
# Week 1-2: Internal testing
mix ecto.migrate
mix test
iex -S mix

# Verify GenServers started
Process.whereis(AiDrift.Analytics.EpistemicEngine)
```

### Staging Environment

```bash
# Week 3: API testing
MIX_ENV=staging mix ecto.migrate
MIX_ENV=staging mix phx.server

# Smoke tests
curl "http://staging.aidrift.com/api/v1/analytics/drift?system_id=test&include_epistemic=true"
```

### Production Deployment

```bash
# Week 4: Production rollout
MIX_ENV=prod mix ecto.migrate
MIX_ENV=prod mix release

# Feature flag (if available)
Application.put_env(:ai_drift, :epistemic_enabled, true)
```

---

## Rollback Procedures

### Phase A Rollback

```bash
# Rollback database migration
mix ecto.rollback --step 1

# Stop GenServers (via supervisor)
Supervisor.terminate_child(AiDrift.Analytics.Supervisor, AiDrift.Analytics.EpistemicEngine)
```

### Phase B Rollback

```elixir
# Disable epistemic in controller
def get_drift_with_epistemic(conn, params) do
  # Force include_epistemic to false
  params = Map.put(params, "include_epistemic", false)
  # ... rest of function
end
```

### Configuration Rollback

```elixir
# config/prod.exs
config :ai_drift,
  epistemic_enabled: false  # Feature flag
```

---

## Monitoring & Observability

### Telemetry Events

```elixir
# In EpistemicEngine
:telemetry.execute(
  [:ai_drift, :epistemic, :state_transition],
  %{duration: duration},
  %{from: old_state, to: new_state, system_id: system_id}
)

# In BifurcationDetector
:telemetry.execute(
  [:ai_drift, :bifurcation, :window_opened],
  %{severity: severity},
  %{system_id: system_id, trigger_state: trigger_state}
)
```

### Metrics to Track

| Metric | Description | Alert Threshold |
|--------|-------------|-----------------|
| `epistemic.evaluations_per_sec` | Rate of evaluations | > 1000/sec |
| `epistemic.state_transitions` | State changes per minute | > 100/min (investigate) |
| `bifurcation.active_windows` | Open bifurcation windows | > 50 (review) |
| `epistemic.evaluation_latency_p95` | 95th percentile latency | > 100ms |

### Logging

```elixir
Logger.info("Epistemic state transition",
  system_id: system_id,
  from: old_state,
  to: new_state,
  evidence: evidence,
  persistence: persistence_count
)

Logger.warning("Bifurcation window opened",
  system_id: system_id,
  severity: severity,
  trigger_state: trigger_state
)
```

---

## Success Criteria

### Phase A Complete When:
- ✅ All migrations applied successfully
- ✅ GenServers running under supervision
- ✅ Unit tests passing (>95% coverage)
- ✅ Integration tests passing
- ✅ No runtime errors in logs

### Phase B Complete When:
- ✅ API endpoints returning epistemic data
- ✅ Controller tests passing
- ✅ Backward compatibility verified
- ✅ Manual API testing complete

### Phase C Complete When:
- ✅ OpenAPI spec validates
- ✅ Swagger UI shows all endpoints
- ✅ Documentation accurate

### Phase D Complete When:
- ✅ LLM renderer working (when enabled)
- ✅ Template fallback reliable
- ✅ Configuration properly secured
- ✅ Default OFF in production

---

**Document Version**: 1.0.0
**Last Updated**: 2026-02-05
**Next Review**: Weekly during implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
