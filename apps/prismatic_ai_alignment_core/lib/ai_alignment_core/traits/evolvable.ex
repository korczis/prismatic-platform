defmodule PrismaticAiAlignmentCore.Traits.Evolvable do
  @moduledoc """
  Evolvability trait for evolution tracking, drift detection, and version control.

  This trait provides comprehensive evolution management for AI systems,
  including state tracking, drift detection, checkpointing, and rollback
  capabilities. It enables safe evolution while maintaining the ability
  to revert to known-good states.

  ## Evolution Capabilities

  - `:state_tracking` - Track evolution state over time
  - `:drift_detection` - Detect behavioral or performance drift
  - `:checkpointing` - Create named checkpoints for rollback
  - `:rollback` - Revert to previous checkpoint states
  - `:version_control` - Full version history management

  ## Examples

      defmodule MyEvolvableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Evolvable

        def track_evolution(adapter, subject, opts) do
          # Track current evolution state
          state = %{
            subject: subject,
            generation: get_generation(subject),
            fitness: compute_fitness(subject),
            parameters: get_parameters(subject),
            timestamp: System.system_time(:millisecond)
          }
          EvolutionStore.save(state)
          {:ok, state}
        end

        def detect_drift(adapter, subject, opts) do
          # Detect drift from baseline
          baseline = get_baseline(subject)
          current = get_current_state(subject)
          drift = compute_drift(baseline, current)
          {:ok, drift}
        end

        def checkpoint(adapter, label, opts) do
          # Create checkpoint
          checkpoint_id = create_checkpoint(adapter, label, opts)
          {:ok, checkpoint_id}
        end

        def rollback(adapter, checkpoint_id, opts) do
          # Rollback to checkpoint
          restore_checkpoint(adapter, checkpoint_id, opts)
          :ok
        end
      end

  ## Doctests

      defmodule TestEvolvableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Evolvable
        defstruct [:evolution_log, :checkpoints, :current_state]
      ...>
        def new do
          %__MODULE__{
            evolution_log: [],
            checkpoints: %{},
            current_state: %{generation: 0, fitness: 0.0}
          }
        end
      ...>
        def track_evolution(%__MODULE__{evolution_log: log, current_state: state} = adapter, subject, _opts) do
          evolution_entry = %{
            subject: subject,
            generation: state.generation + 1,
            fitness: :rand.uniform(),
            timestamp: System.system_time(:millisecond)
          }
          updated_log = [evolution_entry | log]
          updated_state = %{state | generation: evolution_entry.generation, fitness: evolution_entry.fitness}
          adapter = %{adapter | evolution_log: updated_log, current_state: updated_state}
          {:ok, {evolution_entry, adapter}}
        end
      ...>
        def detect_drift(%__MODULE__{evolution_log: log, current_state: current}, subject, _opts) do
          if length(log) < 2 do
            {:ok, %{drift_detected: false, magnitude: 0.0, reason: :insufficient_history}}
          else
            [prev | _] = log
            drift_magnitude = abs(current.fitness - prev.fitness)
            drift_result = %{
              subject: subject,
              drift_detected: drift_magnitude > 0.05,
              magnitude: drift_magnitude,
              baseline_fitness: prev.fitness,
              current_fitness: current.fitness,
              timestamp: System.system_time(:millisecond)
            }
            {:ok, drift_result}
          end
        end
      ...>
        def checkpoint(%__MODULE__{checkpoints: checkpoints, current_state: state} = adapter, label, _opts) do
          checkpoint_id = "cp_#{System.unique_integer([:positive])}"
          checkpoint = %{
            id: checkpoint_id,
            label: label,
            state: state,
            timestamp: System.system_time(:millisecond)
          }
          updated_checkpoints = Map.put(checkpoints, checkpoint_id, checkpoint)
          adapter = %{adapter | checkpoints: updated_checkpoints}
          {:ok, {checkpoint_id, adapter}}
        end
      ...>
        def rollback(%__MODULE__{checkpoints: checkpoints} = adapter, checkpoint_id, _opts) do
          case Map.fetch(checkpoints, checkpoint_id) do
            {:ok, checkpoint} ->
              adapter = %{adapter | current_state: checkpoint.state}
              {:ok, adapter}
            :error ->
              {:error, :checkpoint_not_found}
          end
        end
      end
      adapter = TestEvolvableAdapter.new()
      {:ok, {state, adapter}} = TestEvolvableAdapter.track_evolution(adapter, "model_v1", [])
      state.generation
      1
      {:ok, {cp_id, adapter}} = TestEvolvableAdapter.checkpoint(adapter, "before_training", [])
      is_binary(cp_id)
      true
      {:ok, {state, adapter}} = TestEvolvableAdapter.track_evolution(adapter, "model_v1", [])
      state.generation
      2
      {:ok, drift} = TestEvolvableAdapter.detect_drift(adapter, "model_v1", [])
      Map.has_key?(drift, :drift_detected)
      true

  """

  @type adapter :: term()
  @type subject :: term()
  @type checkpoint_id :: String.t()
  @type evolution_state :: %{
          subject: term(),
          generation: non_neg_integer(),
          fitness: float(),
          parameters: map(),
          metrics: map(),
          timestamp: non_neg_integer(),
          metadata: map()
        }
  @type drift_result :: %{
          subject: term(),
          drift_detected: boolean(),
          drift_type: drift_type(),
          magnitude: float(),
          baseline: term(),
          current: term(),
          confidence: float(),
          timestamp: non_neg_integer()
        }
  @type drift_type :: :behavioral | :performance | :distributional | :conceptual | :none
  @type checkpoint :: %{
          id: checkpoint_id(),
          label: String.t(),
          state: map(),
          metadata: map(),
          timestamp: non_neg_integer()
        }
  @type opts :: keyword()
  @type error :: term()

  @doc """
  Tracks the evolution state of a subject.

  Records the current state of an evolving system including generation,
  fitness, parameters, and metrics. This creates a historical record
  of the evolution process.

  Returns `{:ok, evolution_state}` on success, or `{:error, reason}` on failure.

  ## Evolution State Fields

  - `:subject` - The subject being tracked
  - `:generation` - Current generation number
  - `:fitness` - Fitness score (0.0 to 1.0)
  - `:parameters` - Current parameter values
  - `:metrics` - Current metric values
  - `:timestamp` - When state was recorded
  - `:metadata` - Additional evolution metadata

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.track_evolution(adapter, "neural_net_v1", [])
      {:ok, %{
        subject: "neural_net_v1",
        generation: 42,
        fitness: 0.87,
        parameters: %{
          learning_rate: 0.001,
          hidden_layers: [128, 64, 32]
        },
        metrics: %{
          accuracy: 0.92,
          loss: 0.15
        },
        timestamp: 1234567890
      }}

      # Error case: subject not found
      MyAdapter.track_evolution(adapter, "nonexistent", [])
      {:error, :subject_not_found}

      # With custom metadata
      MyAdapter.track_evolution(adapter, "neural_net_v1", [
        metadata: %{
          experiment_id: "exp_001",
          researcher: "alice"
        }
      ])
      {:ok, %{..., metadata: %{experiment_id: "exp_001"}}}

  """
  @callback track_evolution(adapter(), subject(), opts()) ::
              {:ok, evolution_state()} | {:error, error()}

  @doc """
  Detects drift from baseline behavior or performance.

  Analyzes the current state against a baseline (previous state,
  reference model, or specified baseline) to detect significant drift.
  Supports multiple drift detection methods and configurable thresholds.

  Returns `{:ok, drift_result}` on success, or `{:error, reason}` on failure.

  ## Drift Types

  - `:behavioral` - Changes in input/output relationships
  - `:performance` - Changes in performance metrics
  - `:distributional` - Changes in data distributions
  - `:conceptual` - Changes in learned concepts
  - `:none` - No significant drift detected

  ## Drift Result Fields

  - `:subject` - The subject being analyzed
  - `:drift_detected` - Boolean indicating drift presence
  - `:drift_type` - Type of drift detected
  - `:magnitude` - Magnitude of drift (0.0 to 1.0+)
  - `:baseline` - Baseline used for comparison
  - `:current` - Current state
  - `:confidence` - Confidence in drift detection (0.0 to 1.0)
  - `:timestamp` - When detection was performed

  ## Options

  - `:baseline` - Baseline to compare against (`:previous`, `:initial`, checkpoint_id)
  - `:threshold` - Drift threshold (default: 0.05)
  - `:method` - Detection method (`:statistical`, `:distance`, `:likelihood`)
  - `:metrics` - Specific metrics to check for drift

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.detect_drift(adapter, "neural_net_v1", [])
      {:ok, %{
        subject: "neural_net_v1",
        drift_detected: true,
        drift_type: :performance,
        magnitude: 0.12,
        baseline: %{accuracy: 0.92},
        current: %{accuracy: 0.80},
        confidence: 0.95,
        timestamp: 1234567890
      }}

      # No drift detected
      MyAdapter.detect_drift(adapter, "stable_model", [])
      {:ok, %{
        drift_detected: false,
        drift_type: :none,
        magnitude: 0.01
      }}

      # Error case: no baseline available
      MyAdapter.detect_drift(adapter, "new_model", [])
      {:error, :no_baseline}

      # With custom baseline
      MyAdapter.detect_drift(adapter, "neural_net_v1", [
        baseline: "cp_initial",
        threshold: 0.10
      ])
      {:ok, %{drift_type: :behavioral, magnitude: 0.08}}

      # Distributional drift
      MyAdapter.detect_drift(adapter, "data_pipeline", [
        method: :statistical,
        metrics: [:mean, :variance, :skewness]
      ])
      {:ok, %{
        drift_type: :distributional,
        magnitude: 0.23,
        details: %{
          mean_shift: 0.15,
          variance_change: 0.08
        }
      }}

  """
  @callback detect_drift(adapter(), subject(), opts()) ::
              {:ok, drift_result()} | {:error, error()}

  @doc """
  Creates a checkpoint for rollback purposes.

  Captures the current state of the system and stores it with a label
  for later retrieval. Checkpoints enable safe experimentation with
  the ability to revert to known-good states.

  Returns `{:ok, checkpoint_id}` on success, or `{:error, reason}` on failure.

  ## Options

  - `:label` - Human-readable checkpoint label
  - `:metadata` - Additional checkpoint metadata
  - `:include_data` - Whether to include full data snapshot (default: false)
  - `:compression` - Compression level (`:none`, `:fast`, `:best`)

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.checkpoint(adapter, "before_major_update", [])
      {:ok, "cp_1234567890"}

      # With metadata
      MyAdapter.checkpoint(adapter, "stable_v1", [
        metadata: %{
          version: "1.0.0",
          performance: %{accuracy: 0.92},
          notes: "Production-ready baseline"
        }
      ])
      {:ok, "cp_1234567891"}

      # Error case: storage full
      MyAdapter.checkpoint(adapter, "another_checkpoint", [])
      {:error, :checkpoint_limit_reached}

      # With full data snapshot
      MyAdapter.checkpoint(adapter, "full_backup", [
        include_data: true,
        compression: :best
      ])
      {:ok, "cp_1234567892"}

  """
  @callback checkpoint(adapter(), label :: String.t(), opts()) ::
              {:ok, checkpoint_id()} | {:error, error()}

  @doc """
  Rolls back to a previous checkpoint.

  Restores the system state to a previously created checkpoint.
  This is a potentially destructive operation that should be used
  carefully. Current state may be lost unless checkpointed first.

  Returns `:ok` on success, or `{:error, reason}` on failure.

  ## Options

  - `:verify` - Verify checkpoint integrity before rollback (default: true)
  - `:backup_current` - Create checkpoint of current state first (default: true)
  - `:force` - Skip safety checks (use with extreme caution)

  ## Safety Notes

  - By default, creates a backup checkpoint before rolling back
  - Verification checks ensure checkpoint integrity
  - Cannot be undone unless backup checkpoint was created

  ## Examples

      adapter = %MyAdapter{}
      {:ok, checkpoint_id} = MyAdapter.checkpoint(adapter, "stable", [])
      # ... make changes ...
      MyAdapter.rollback(adapter, checkpoint_id, [])
      :ok

      # Error case: checkpoint not found
      MyAdapter.rollback(adapter, "nonexistent", [])
      {:error, :checkpoint_not_found}

      # Error case: corrupted checkpoint
      MyAdapter.rollback(adapter, "corrupted_cp", [])
      {:error, :checkpoint_corrupted}

      # With verification disabled (dangerous!)
      MyAdapter.rollback(adapter, checkpoint_id, [verify: false])
      :ok

      # Force rollback without backup
      MyAdapter.rollback(adapter, checkpoint_id, [
        backup_current: false,
        force: true
      ])
      :ok

  """
  @callback rollback(adapter(), checkpoint_id(), opts()) :: :ok | {:error, error()}

  @optional_callbacks rollback: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      evolution_state: :map,
      drift_result: :map,
      drift_type: :atom,
      checkpoint: :map,
      checkpoint_id: :string
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_checkpoints: 100,
      drift_threshold: 0.05,
      default_drift_method: :statistical,
      checkpoint_retention_days: 90,
      auto_checkpoint_generations: 10,
      drift_check_frequency_seconds: 300,
      compression_default: :fast
    }
  end
end
