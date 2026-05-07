# TACH:EXEMPT - GenServer with runtime state, log-level-only change
defmodule PrismaticQuantumSecurity.TrinityGate.Layer14 do
  @moduledoc """
  Trinity Gate Layer 14 Quantum Cryptographic Validation GenServer.

  This GenServer orchestrates the three-phase quantum cryptographic validation
  pipeline for Trinity Gate Layer 14, integrating with the Trinity Bridge
  components (Lean4, Prolog, KuzuDB) to provide comprehensive validation.

  ## Responsibilities

  - Run three-phase validation on all registered algorithms
  - Aggregate proof evidence from Trinity Bridge components
  - Cache validation results in ETS for fast access
  - Emit telemetry events for monitoring and observability
  - Auto-validate periodically to catch algorithm changes

  ## Validation Phases

  1. **Structural Phase**: Schema and field validation
  2. **Cryptographic Phase**: Security parameter consistency
  3. **Quantum Resistance Phase**: NIST compliance and quantum safety

  ## Trinity Bridge Integration

  - **Lean4**: Formal mathematical proofs of validation correctness
  - **Prolog**: Logical inference rules for algorithm compliance
  - **KuzuDB**: Graph constraints for structural integrity

  ## Usage

      # Manual validation
      {:ok, report} = TrinityGate.Layer14.validate()

      # Check validation status
      :passed = TrinityGate.Layer14.status()

      # Get latest results
      %Layer14Report{} = TrinityGate.Layer14.last_result()

      # Force re-validation
      {:ok, report} = TrinityGate.Layer14.force_revalidate()
  """

  use GenServer

  require Logger

  alias PrismaticQuantumSecurity.AlgorithmRegistry
  alias PrismaticQuantumSecurity.TrinityGate.{ValidationProtocol, ProofAggregator, Layer14Report}

  @table_name_prefix :layer14_validation_cache
  # 5 minutes
  @auto_validate_interval_ms 300_000

  defstruct [
    :table,
    :auto_validate_timer,
    :started_at,
    status: :idle,
    last_validation: nil,
    validation_result: nil,
    validation_count: 0,
    failure_count: 0
  ]

  @type state :: %__MODULE__{
          table: :ets.tab(),
          auto_validate_timer: reference() | nil,
          started_at: DateTime.t(),
          status: :idle | :validating | :passed | :failed | :degraded,
          last_validation: DateTime.t() | nil,
          validation_result: Layer14Report.t() | nil,
          validation_count: non_neg_integer(),
          failure_count: non_neg_integer()
        }

  # Client API

  @doc """
  Start the Trinity Gate Layer 14 GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Run complete Layer 14 validation on all registered algorithms.

  ## Returns

  - `{:ok, Layer14Report.t()}` - Validation completed successfully
  - `{:error, reason}` - Validation failed or system not ready

  ## Examples

      iex> {:ok, report} = TrinityGate.Layer14.validate()
      iex> Layer14Report.passed?(report)
      true
  """
  @spec validate() :: {:ok, Layer14Report.t()} | {:error, term()}
  def validate do
    # 30-second timeout
    GenServer.call(__MODULE__, :validate, 30_000)
  end

  @doc """
  Validate a single algorithm by its identifier.

  ## Parameters

  - `algorithm_slug` - Algorithm identifier (e.g., "kyber512")

  ## Returns

  - `{:ok, validation_result}` - Single algorithm validation result
  - `{:error, reason}` - Algorithm not found or validation failed

  ## Examples

      iex> {:ok, result} = TrinityGate.Layer14.validate_algorithm("kyber512")
      iex> result.overall_verdict
      :passed
  """
  @spec validate_algorithm(String.t()) :: {:ok, map()} | {:error, term()}
  def validate_algorithm(algorithm_slug) when is_binary(algorithm_slug) do
    GenServer.call(__MODULE__, {:validate_algorithm, algorithm_slug}, 15_000)
  end

  @doc """
  Get current validation status.

  ## Returns

  Current status atom: `:idle | :validating | :passed | :failed | :degraded`

  ## Examples

      iex> TrinityGate.Layer14.status()
      :passed
  """
  @spec status() :: atom()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc """
  Get the last validation result.

  Fast ETS lookup - does not invoke GenServer call.

  ## Returns

  - `Layer14Report.t()` - Most recent validation report
  - `nil` - No validation has been run yet

  ## Examples

      iex> report = TrinityGate.Layer14.last_result()
      iex> Layer14Report.summary(report)
      "Trinity Gate Layer 14: PASSED (8/8 algorithms, 95% confidence, 42ms)"
  """
  @spec last_result() :: Layer14Report.t() | nil
  def last_result do
    try do
      # Try to call the main registered GenServer
      case GenServer.whereis(__MODULE__) do
        # No main process running
        nil ->
          nil

        pid ->
          # Get the table reference from the GenServer state
          case Process.info(pid, :dictionary) do
            {:dictionary, dict} ->
              case Keyword.get(dict, :layer14_table) do
                nil ->
                  nil

                table ->
                  case :ets.lookup(table, :latest_result) do
                    [{:latest_result, report}] -> report
                    [] -> nil
                  end
              end

            _ ->
              nil
          end
      end
    rescue
      # Any error, return nil
      _ -> nil
    end
  end

  @doc """
  Force complete re-validation by clearing cache.

  ## Returns

  - `{:ok, Layer14Report.t()}` - Fresh validation results
  - `{:error, reason}` - Validation failed

  ## Examples

      iex> {:ok, report} = TrinityGate.Layer14.force_revalidate()
      iex> report.timestamp
      ~U[2026-03-12 02:30:00.000000Z]
  """
  @spec force_revalidate() :: {:ok, Layer14Report.t()} | {:error, term()}
  def force_revalidate do
    GenServer.call(__MODULE__, :force_revalidate, 30_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("[TrinityGate.Layer14] Initializing Trinity Gate Layer 14 validator")

    # Create ETS table for validation cache
    # Generate unique table name to avoid conflicts in tests
    table_suffix = :erlang.unique_integer([:positive])
    # ZERO:ATOM_OK - Internal ETS table name, bounded by GenServer lifecycle (one per process)
    table_name = :"#{@table_name_prefix}_#{table_suffix}"

    table = :ets.new(table_name, [:set, :protected, :named_table])

    # Store table reference for last_result/0 function
    Process.put(:layer14_table, table)

    # Schedule initial validation (delayed start)
    Process.send_after(self(), :auto_validate, 5_000)

    state = %__MODULE__{
      table: table,
      auto_validate_timer: nil,
      started_at: DateTime.utc_now(),
      status: :idle
    }

    Logger.info("[TrinityGate.Layer14] Trinity Gate Layer 14 initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:validate, _from, state) do
    Logger.debug("[TrinityGate.Layer14] Running validation requested")

    new_state = %{state | status: :validating}

    case run_validation() do
      {:ok, report} ->
        # Cache result
        :ets.insert(state.table, {:latest_result, report})

        # Update state
        final_state = %{
          new_state
          | status: report_to_status(report),
            last_validation: DateTime.utc_now(),
            validation_result: report,
            validation_count: state.validation_count + 1
        }

        # Emit telemetry
        emit_validation_telemetry(:validated, report)

        Logger.info("[TrinityGate.Layer14] Validation completed: #{report.overall_verdict}")

        {:reply, {:ok, report}, final_state}

      {:error, reason} ->
        # Update failure state
        final_state = %{new_state | status: :failed, failure_count: state.failure_count + 1}

        # Emit telemetry
        emit_validation_telemetry(:validation_failed, %{reason: reason})

        Logger.error("[TrinityGate.Layer14] Validation failed: #{inspect(reason)}")

        {:reply, {:error, reason}, final_state}
    end
  end

  @impl GenServer
  def handle_call({:validate_algorithm, algorithm_slug}, _from, state) do
    Logger.debug("[TrinityGate.Layer14] Validating single algorithm: #{algorithm_slug}")

    case get_algorithm_config(algorithm_slug) do
      {:ok, config} ->
        case ValidationProtocol.validate_algorithm(config) do
          {:ok, result} ->
            Logger.debug(
              "[TrinityGate.Layer14] Algorithm #{algorithm_slug} validation: #{result.overall_verdict}"
            )

            {:reply, {:ok, result}, state}

          {:error, reason} ->
            Logger.warning(
              "[TrinityGate.Layer14] Algorithm #{algorithm_slug} validation failed: #{inspect(reason)}"
            )

            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    {:reply, state.status, state}
  end

  @impl GenServer
  def handle_call(:force_revalidate, _from, state) do
    Logger.info("[TrinityGate.Layer14] Force revalidation requested")

    # Clear cache
    :ets.delete_all_objects(state.table)

    # Run validation
    handle_call(:validate, self(), state)
  end

  @impl GenServer
  def handle_info(:auto_validate, state) do
    Logger.debug("[TrinityGate.Layer14] Auto-validation triggered")

    # Run validation (but don't reply to anyone)
    new_state =
      case run_validation() do
        {:ok, report} ->
          :ets.insert(state.table, {:latest_result, report})

          Logger.debug(
            "[TrinityGate.Layer14] Auto-validation completed: #{report.overall_verdict}"
          )

          %{
            state
            | status: report_to_status(report),
              last_validation: DateTime.utc_now(),
              validation_result: report,
              validation_count: state.validation_count + 1
          }

        {:error, :no_algorithms_registered} ->
          # Expected state when no quantum algorithms are configured - not a failure
          Logger.debug("[TrinityGate.Layer14] No algorithms registered, skipping validation")
          state

        {:error, reason} ->
          Logger.warning("[TrinityGate.Layer14] Auto-validation failed: #{inspect(reason)}")
          %{state | status: :failed, failure_count: state.failure_count + 1}
      end

    # Schedule next auto-validation
    timer = Process.send_after(self(), :auto_validate, @auto_validate_interval_ms)

    {:noreply, %{new_state | auto_validate_timer: timer}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[TrinityGate.Layer14] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("[TrinityGate.Layer14] Terminating: #{inspect(reason)}")

    # Cancel timer
    if state.auto_validate_timer do
      Process.cancel_timer(state.auto_validate_timer)
    end

    # Clean up ETS table
    if state.table do
      :ets.delete(state.table)
    end

    :ok
  end

  # Private Implementation

  defp run_validation do
    with {:ok, algorithms} <- get_all_algorithms(),
         {:ok, validation_results} <- ValidationProtocol.run_full_validation(algorithms),
         {:ok, proof_bundle} <- ProofAggregator.aggregate(validation_results) do
      metadata = %{
        validator_version: "1.0.0",
        elixir_node: Node.self(),
        timestamp: DateTime.utc_now()
      }

      report = Layer14Report.build(validation_results, proof_bundle, metadata)

      {:ok, report}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_all_algorithms do
    try do
      algorithms = AlgorithmRegistry.list_algorithms()

      case algorithms do
        [] ->
          Logger.debug("[TrinityGate.Layer14] No algorithms registered in AlgorithmRegistry")
          {:error, :no_algorithms_registered}

        list when is_list(list) ->
          Logger.debug("[TrinityGate.Layer14] Found #{length(list)} algorithms for validation")
          {:ok, list}

        {:ok, []} ->
          Logger.debug("[TrinityGate.Layer14] No algorithms registered in AlgorithmRegistry")
          {:error, :no_algorithms_registered}

        {:ok, list} when is_list(list) ->
          Logger.debug("[TrinityGate.Layer14] Found #{length(list)} algorithms for validation")
          {:ok, list}

        {:error, reason} ->
          {:error, {:algorithm_registry_error, reason}}

        other ->
          Logger.warning(
            "[TrinityGate.Layer14] Unexpected result from AlgorithmRegistry: #{inspect(other)}"
          )

          {:error, {:unexpected_registry_response, other}}
      end
    rescue
      error ->
        Logger.error("[TrinityGate.Layer14] Error calling AlgorithmRegistry: #{inspect(error)}")
        {:error, {:algorithm_registry_call_failed, error}}
    end
  end

  defp get_algorithm_config(algorithm_slug) do
    case AlgorithmRegistry.get_algorithm(algorithm_slug) do
      {:ok, config} -> {:ok, config}
      {:error, :not_found} -> {:error, {:algorithm_not_found, algorithm_slug}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp report_to_status(%Layer14Report{overall_verdict: :passed}), do: :passed
  defp report_to_status(%Layer14Report{overall_verdict: :partial}), do: :degraded
  defp report_to_status(%Layer14Report{overall_verdict: :failed}), do: :failed

  defp emit_validation_telemetry(event_name, metadata) do
    measurements =
      case metadata do
        %Layer14Report{} = report ->
          %{
            algorithms_validated: report.algorithms_validated || 0,
            duration_ms: report.duration_ms || 0,
            confidence_score: report.proof_bundle.confidence_score || 0.0
          }

        %{reason: _reason} ->
          %{validation_failures: 1}

        _ ->
          %{}
      end

    event_metadata =
      case metadata do
        %Layer14Report{} = report ->
          %{
            overall_verdict: report.overall_verdict,
            passed_count: get_in(report.validation_results, [:passed_count]) || 0,
            failed_count: get_in(report.validation_results, [:failed_count]) || 0
          }

        %{reason: reason} ->
          %{failure_reason: reason}

        _ ->
          %{}
      end

    :telemetry.execute(
      [:prismatic_quantum_security, :trinity_gate, :layer14, event_name],
      measurements,
      event_metadata
    )
  end
end
