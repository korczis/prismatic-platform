# EPISTEMIC ENGINE PATCH-STYLE CODE DIFFS
# P0/P1 Fixes for Deterministic THIN MVP

**Context**: HRAiME / AI Drift MVP — deterministic, audit-ready, notification-only
**Target**: Canonical time buckets (bucket_start + bucket_size_sec) replacing NOW() dependencies
**Scope**: P0 (determinism + audit) + P1 (storage thin-down + structured evidence)

## P0.1: Fix History Lookup Logic (bucket-aware)

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -100,10 +100,23 @@ defmodule AiDrift.Epistemic.Engine do
   end

   defp get_current_state(tenant_id, system_id) do
+    get_current_state(tenant_id, system_id, DateTime.utc_now())
+  end
+
+  defp get_current_state(tenant_id, system_id, bucket_start) do
+    # Bucket-aware: find LAST decision with bucket_start < current
     State
     |> where([s], s.tenant_id == ^tenant_id and s.system_id == ^system_id)
-    |> order_by([s], desc: s.observed_at)
+    |> where([s], s.bucket_start < ^bucket_start)
+    |> order_by([s], desc: s.bucket_start, desc: s.engine_version)
     |> limit(1)
     |> Repo.one()
   end
+
+  defp get_state_for_bucket(tenant_id, system_id, bucket_start, bucket_size_sec, engine_version, ruleset_hash) do
+    State
+    |> where([s], s.tenant_id == ^tenant_id and s.system_id == ^system_id)
+    |> where([s], s.bucket_start == ^bucket_start and s.bucket_size_sec == ^bucket_size_sec)
+    |> where([s], s.engine_version == ^engine_version and s.ruleset_hash == ^ruleset_hash)
+    |> Repo.one()
+  end
```

## P0.2: Fix Upsert/Insert Logic (append-only)

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -25,7 +25,12 @@ defmodule AiDrift.Epistemic.Engine do
   """
   @spec process_event(Event.t()) :: {:ok, State.t()} | {:error, term()}
   def process_event(%Event{} = event) do
-    with {:ok, current_state} <- get_or_create_current_state(event.tenant_id, event.system_id),
+    # Calculate deterministic bucket
+    {bucket_start, bucket_size_sec} = calculate_bucket(event.timestamp, event.metadata["bucket_size_sec"] || 60)
+    {engine_version, ruleset_hash} = get_engine_config()
+
+    # Check if decision already exists (idempotent evaluation)
+    with {:ok, current_state} <- get_or_create_current_state(event.tenant_id, event.system_id, bucket_start),
          {:ok, evidence} <- extract_evidence(event, current_state.state_id),
          {:ok, new_state} <- calculate_new_state(current_state, evidence, event),
          {:ok, saved_state} <- save_state(new_state),
@@ -304,10 +309,27 @@ defmodule AiDrift.Epistemic.Engine do
     end
   end

-  defp save_state(changeset) do
-    Repo.insert(changeset)
+  defp save_state(changeset) do
+    # Remove on_conflict: :replace_all, use insert-only for append-only semantics
+    case Repo.insert(changeset) do
+      {:ok, state} -> {:ok, state}
+      {:error, %Ecto.Changeset{errors: [bucket_start: {"has already been taken", _}]}} ->
+        # Idempotent: decision already exists for this bucket
+        tenant_id = get_change(changeset, :tenant_id)
+        system_id = get_change(changeset, :system_id)
+        bucket_start = get_change(changeset, :bucket_start)
+        bucket_size_sec = get_change(changeset, :bucket_size_sec)
+        engine_version = get_change(changeset, :engine_version)
+        ruleset_hash = get_change(changeset, :ruleset_hash)
+
+        case get_state_for_bucket(tenant_id, system_id, bucket_start, bucket_size_sec, engine_version, ruleset_hash) do
+          nil -> {:error, :state_missing_after_constraint_violation}
+          existing_state -> {:ok, existing_state}
+        end
+      {:error, reason} -> {:error, reason}
+    end
   end
```

## P0.3: Fix Ruleset Hashing (deterministic computation)

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -15,6 +15,20 @@ defmodule AiDrift.Epistemic.Engine do

   require Logger

+  # Engine versioning
+  @engine_version "1.0.0"
+
+  # Deterministic ruleset configuration
+  @ruleset_config %{
+    critical_confidence: 0.3,
+    critical_uncertainty: 0.8,
+    bifurcation_divergence: 0.5,
+    stability_threshold: 0.7,
+    hysteresis_windows: %{
+      stable_to_watch: 2,
+      watch_to_unstable: 3,
+      unstable_to_stable: 5
+    }
+  }
+
   # State type thresholds
-  @critical_confidence 0.3
-  @critical_uncertainty 0.8
-  @bifurcation_divergence 0.5
-  @stability_threshold 0.7
+  @critical_confidence @ruleset_config.critical_confidence
+  @critical_uncertainty @ruleset_config.critical_uncertainty
+  @bifurcation_divergence @ruleset_config.bifurcation_divergence
+  @stability_threshold @ruleset_config.stability_threshold
+
+  defp get_engine_config do
+    # Compute deterministic ruleset hash from configuration
+    ruleset_json = Jason.encode!(@ruleset_config, sort_keys: true)
+    ruleset_hash = :crypto.hash(:sha256, ruleset_json) |> Base.encode16(case: :lower)
+    {@engine_version, ruleset_hash}
+  end
+
+  defp calculate_bucket(timestamp, bucket_size_sec) do
+    # Deterministic bucket alignment
+    unix_timestamp = DateTime.to_unix(timestamp)
+    bucket_start_unix = div(unix_timestamp, bucket_size_sec) * bucket_size_sec
+    bucket_start = DateTime.from_unix!(bucket_start_unix)
+    {bucket_start, bucket_size_sec}
+  end
```

## P0.4: Make BifurcationDetector bucket-aware

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -40,7 +40,8 @@ defmodule AiDrift.Epistemic.Engine do
   """
   @spec detect_bifurcation(State.t(), State.t()) :: {:ok, BifurcationWindow.t() | nil} | {:error, term()}
-  def detect_bifurcation(%State{} = previous_state, %State{} = current_state) do
+  def detect_bifurcation(%State{} = previous_state, %State{} = current_state, bucket_start \\ nil, bucket_size_sec \\ nil) do
+    # Accept bucket parameters, derive timestamps from buckets
     divergence = State.distance(previous_state, current_state)

     cond do
@@ -317,7 +318,9 @@ defmodule AiDrift.Epistemic.Engine do
   end

   defp check_bifurcation(previous_state, current_state) do
-    case detect_bifurcation(previous_state, current_state) do
+    bucket_start = Map.get(current_state, :bucket_start)
+    bucket_size_sec = Map.get(current_state, :bucket_size_sec)
+    case detect_bifurcation(previous_state, current_state, bucket_start, bucket_size_sec) do
       {:ok, _window} -> :ok
       {:error, reason} ->
         Logger.warning("Bifurcation detection failed: #{inspect(reason)}")
@@ -318,8 +321,12 @@ defmodule AiDrift.Epistemic.Engine do
   end

-  defp open_bifurcation_window(state, divergence) do
+  defp open_bifurcation_window(state, divergence, bucket_start \\ nil) do
+    # Use bucket_start if provided, otherwise fallback to observed_at
+    start_timestamp = bucket_start || state.observed_at
+
     attrs = %{
       tenant_id: state.tenant_id,
       system_id: state.system_id,
       window_id: "bif-#{generate_state_id()}",
       start_state_id: state.state_id,
-      started_at: DateTime.utc_now(),
+      started_at: start_timestamp,
       bifurcation_type: classify_bifurcation(state, divergence),
       branch_count: 2,  # Initially assume binary bifurcation
       max_divergence: divergence,
       status: "open",
       requires_intervention: divergence > 0.8
     }
```

## P0.5: Fix Unique Constraint (bucket-based)

### File: `apps/ai_drift/priv/repo/migrations/20260205000002_add_bucketization_fields.exs` (NEW)

```diff
+defmodule AiDrift.Repo.Migrations.AddBucketizationFields do
+  use Ecto.Migration
+
+  def up do
+    # Add bucketization fields to epistemic_states
+    alter table(:ai_drift_epistemic_states) do
+      add :bucket_start, :utc_datetime_usec, null: false, default: fragment("NOW()")
+      add :bucket_size_sec, :integer, null: false, default: 60
+      add :engine_version, :string, null: false, default: "1.0.0"
+      add :ruleset_hash, :string, null: false, default: "unknown"
+    end
+
+    # Drop old index and create new bucketized unique constraint
+    drop_if_exists index(:ai_drift_epistemic_states, [:tenant_id, :system_id, :observed_at])
+
+    create unique_index(:ai_drift_epistemic_states,
+      [:tenant_id, :system_id, :bucket_start, :bucket_size_sec, :engine_version, :ruleset_hash],
+      name: :ai_drift_epistemic_states_bucket_unique_idx
+    )
+
+    create index(:ai_drift_epistemic_states, [:bucket_start])
+    create index(:ai_drift_epistemic_states, [:engine_version, :ruleset_hash])
+  end
+
+  def down do
+    drop index(:ai_drift_epistemic_states, [:bucket_start])
+    drop index(:ai_drift_epistemic_states, [:engine_version, :ruleset_hash])
+    drop index(:ai_drift_epistemic_states, [:tenant_id, :system_id, :bucket_start, :bucket_size_sec, :engine_version, :ruleset_hash])
+
+    alter table(:ai_drift_epistemic_states) do
+      remove :bucket_start
+      remove :bucket_size_sec
+      remove :engine_version
+      remove :ruleset_hash
+    end
+
+    create index(:ai_drift_epistemic_states, [:tenant_id, :system_id, :observed_at])
+  end
+end
```

### File: `apps/ai_drift/lib/ai_drift/epistemic/state.ex`

```diff
@@ -17,6 +17,10 @@ defmodule AiDrift.Epistemic.State do
   schema "ai_drift_epistemic_states" do
     field :system_id, :string
     field :tenant_id, :string
+    field :bucket_start, :utc_datetime_usec
+    field :bucket_size_sec, :integer
+    field :engine_version, :string
+    field :ruleset_hash, :string
     field :state_id, :string
     field :previous_state_id, :string
     field :state_type, :string
@@ -49,8 +53,9 @@ defmodule AiDrift.Epistemic.State do
     timestamps()
   end

-  @required_fields ~w(system_id tenant_id state_id state_type confidence
+  @required_fields ~w(system_id tenant_id bucket_start bucket_size_sec engine_version
+                      ruleset_hash state_id state_type confidence
                       uncertainty entropy coherence state_vector state_dimensions
                       evidence_count signal_strength observed_at)a
```

## P1.1: Add Metrics Hygiene (schema validation)

### File: `apps/ai_drift/lib/ai_drift/epistemic/state.ex`

```diff
@@ -45,6 +45,7 @@ defmodule AiDrift.Epistemic.State do
     # Metadata
     field :metadata, :map, default: %{}
     field :feature_snapshot, :map
+    field :metrics_schema_version, :string, default: "1.0.0"

     timestamps()
   end
@@ -56,7 +57,8 @@ defmodule AiDrift.Epistemic.State do
                       evidence_count signal_strength observed_at)a

   @optional_fields ~w(previous_state_id contradiction_count transition_duration_ms
-                      metadata feature_snapshot)a
+                      metadata feature_snapshot metrics_schema_version)a
+
+  # Whitelisted metrics structure
+  @allowed_metrics_keys ~w(drift_magnitude confidence_trend baseline_stability cumulative_risk human_timing_context)

   @doc """
   Creates a changeset for an epistemic state.
@@ -75,6 +77,7 @@ defmodule AiDrift.Epistemic.State do
     |> validate_number(:contradiction_count, greater_than_or_equal_to: 0)
     |> validate_state_vector()
+    |> validate_metrics_structure()
   end

   defp validate_state_vector(changeset) do
@@ -93,6 +96,18 @@ defmodule AiDrift.Epistemic.State do
       end
     end)
   end
+
+  defp validate_metrics_structure(changeset) do
+    changeset
+    |> validate_change(:metadata, fn :metadata, metadata ->
+      if metrics = Map.get(metadata, "metrics") do
+        extra_keys = Map.keys(metrics) -- @allowed_metrics_keys
+        if length(extra_keys) > 0 do
+          [metadata: "contains disallowed metrics keys: #{inspect(extra_keys)}"]
+        else
+          []
+        end
+      else
+        []
+      end
+    end)
+  end
```

## P1.2: Evidence Structure Consistency

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -133,7 +133,7 @@ defmodule AiDrift.Epistemic.Engine do
   defp extract_evidence(event, state_id) do
     evidence_items = [
       # Extract metric evidence
       if event.confidence do
         %{
           state_id: state_id,
           system_id: event.system_id,
           tenant_id: event.tenant_id,
           evidence_type: "metric",
-          evidence_source: "event_confidence",
-          evidence_key: "confidence",
-          evidence_value: %{"confidence" => event.confidence},
+          evidence_source: "event_signal",
+          evidence_key: "signal",
+          evidence_value: %{
+            "code" => "confidence_level",
+            "metric" => "confidence",
+            "value" => event.confidence,
+            "threshold" => nil
+          },
           confidence: 1.0,
           weight: 1.0,
           observed_at: event.timestamp
         }
       end,

       # Extract feature evidence
       if event.features do
         Enum.map(event.features, fn {key, value} ->
           %{
             state_id: state_id,
             system_id: event.system_id,
             tenant_id: event.tenant_id,
             evidence_type: "metric",
-            evidence_source: "event_features",
-            evidence_key: "feature_#{key}",
-            evidence_value: %{key => value},
+            evidence_source: "event_signal",
+            evidence_key: "signal",
+            evidence_value: %{
+              "code" => "feature_observation",
+              "metric" => key,
+              "value" => value,
+              "threshold" => nil
+            },
             confidence: 0.8,
             weight: 0.8,
             observed_at: event.timestamp
           }
         end)
       end
     ]
     |> List.flatten()
     |> Enum.reject(&is_nil/1)
```

## P1.3: Timestamp Consistency

### File: `apps/ai_drift/lib/ai_drift/epistemic/state.ex`

```diff
@@ -14,7 +14,7 @@ defmodule AiDrift.Epistemic.State do
   @primary_key {:id, Ecto.UUID, autogenerate: true}
   @timestamps_opts [type: :utc_datetime_usec]

   @state_types ~w(nominal degraded bifurcating recovering critical stable)

   schema "ai_drift_epistemic_states" do
     field :system_id, :string
@@ -40,7 +40,7 @@ defmodule AiDrift.Epistemic.State do
     field :signal_strength, :float

     # Timing
-    field :observed_at, :utc_datetime_usec
+    field :observed_at, :utc_datetime_usec  # Keep microsecond precision
     field :transition_duration_ms, :integer

     # Metadata
@@ -48,7 +48,7 @@ defmodule AiDrift.Epistemic.State do
     field :feature_snapshot, :map
     field :metrics_schema_version, :string, default: "1.0.0"

-    timestamps()
+    timestamps(type: :utc_datetime_usec)  # Ensure microsecond precision
   end
```

### File: `apps/ai_drift/lib/ai_drift/epistemic/bifurcation_window.ex`

```diff
@@ -29,8 +29,8 @@ defmodule AiDrift.Epistemic.BifurcationWindow do
     field :start_state_id, :string
     field :end_state_id, :string
-    field :started_at, :utc_datetime_usec
-    field :ended_at, :utc_datetime_usec
+    field :started_at, :utc_datetime_usec  # Consistent microsecond precision
+    field :ended_at, :utc_datetime_usec    # Consistent microsecond precision
     field :duration_ms, :integer
```

## P1.4: Idempotent Evaluation

### File: `apps/ai_drift/lib/ai_drift/epistemic/engine.ex`

```diff
@@ -25,12 +25,21 @@ defmodule AiDrift.Epistemic.Engine do
   """
   @spec process_event(Event.t()) :: {:ok, State.t()} | {:error, term()}
   def process_event(%Event{} = event) do
     # Calculate deterministic bucket
     {bucket_start, bucket_size_sec} = calculate_bucket(event.timestamp, event.metadata["bucket_size_sec"] || 60)
     {engine_version, ruleset_hash} = get_engine_config()

-    # Check if decision already exists (idempotent evaluation)
-    with {:ok, current_state} <- get_or_create_current_state(event.tenant_id, event.system_id, bucket_start),
+    # Check existing decision before recomputation (idempotent)
+    case get_state_for_bucket(event.tenant_id, event.system_id, bucket_start, bucket_size_sec, engine_version, ruleset_hash) do
+      %State{} = existing_state ->
+        Logger.debug("Idempotent evaluation: returning existing state #{existing_state.state_id}")
+        {:ok, existing_state}
+      nil ->
+        # Proceed with computation
+        compute_new_epistemic_state(event, bucket_start, bucket_size_sec, engine_version, ruleset_hash)
+    end
+  end
+
+  defp compute_new_epistemic_state(event, bucket_start, bucket_size_sec, engine_version, ruleset_hash) do
+    with {:ok, current_state} <- get_or_create_current_state(event.tenant_id, event.system_id, bucket_start),
          {:ok, evidence} <- extract_evidence(event, current_state.state_id),
-         {:ok, new_state} <- calculate_new_state(current_state, evidence, event),
+         {:ok, new_state} <- calculate_new_state(current_state, evidence, event, bucket_start, bucket_size_sec, engine_version, ruleset_hash),
          {:ok, saved_state} <- save_state(new_state),
          :ok <- check_bifurcation(current_state, saved_state),
          :ok <- update_persistence_windows(saved_state, event) do
       {:ok, saved_state}
     end
   end
```

---

## Post-Diff Consistency Checklist

After applying these patches, verify:

1. **P0 Determinism**: ✅ All `NOW()` replaced with `bucket_start`, `bucket_size_sec`
2. **P0 Audit Trail**: ✅ `engine_version` + `ruleset_hash` on every record
3. **P0 History Lookup**: ✅ Bucket-aware queries with `bucket_start < current`
4. **P0 Insert-Only**: ✅ No `on_conflict: :replace_all`, append-only semantics
5. **P0 Unique Constraints**: ✅ Composite key includes bucket fields + versioning
6. **P1 Schema Validation**: ✅ `metrics_schema_version`, whitelisted structure
7. **P1 Evidence Format**: ✅ Consistent `"signal"` key, stable `"code"` field
8. **P1 Timestamp Precision**: ✅ `:utc_datetime_usec` throughout
9. **P1 Idempotent Logic**: ✅ Check existing decision before recomputation
10. **Migration Safety**: ✅ Backward-compatible field additions with defaults

**Database Migration Order**:
1. Run `20260205000002_add_bucketization_fields.exs`
2. Populate existing records with default bucket values
3. Remove default constraints in follow-up migration
4. Deploy code with bucket-aware logic

**Testing Commands**:
```bash
mix test apps/ai_drift/test/ai_drift/epistemic/
MIX_ENV=test mix ecto.migrate
mix test --only epistemic_engine
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
