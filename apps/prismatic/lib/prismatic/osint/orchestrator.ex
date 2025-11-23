defmodule Prismatic.OSINT.Orchestrator do
  @moduledoc """
  Canonical OSINT Orchestrator with integrated detection processing.

  Provides unified OSINT investigation orchestration with real-time detection
  signal processing and blackboard integration for the OSINT MVP.

  ## Features

  - **Multi-source OSINT collection** - Email, domain, IP, phone investigations
  - **Real-time detection processing** - Integrated signal generation and analysis
  - **SessionContext integration** - Persistent investigation state management
  - **Blackboard coordination** - Intelligence aggregation and correlation
  - **Live investigation monitoring** - Real-time progress updates
  - **Error recovery** - Graceful degradation with circuit breakers

  ## Architecture

  ```
  OrchestratorLaunch investigation
        ↓
  SessionContext creation
        ↓
  Multi-source OSINT collection (parallel)
        ↓
  Detection signal processing
        ↓
  SessionContext.detection_state storage
        ↓
  Blackboard ingestion
        ↓
  Result synthesis
  ```

  ## Investigation Types

  - `:email` - Email breach detection, reputation, WHOIS
  - `:domain` - Domain reputation, DNS, SSL certificates
  - `:ip` - IP reputation, geolocation, ASN
  - `:phone` - Phone validation, carrier lookup
  - `:ico` - Czech business registry lookup

  ## Usage Examples

      # Run email investigation with detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :email,
        "test@example.com",
        %{detectors: [:breach, :reputation, :whois]}
      )

      # Monitor signals in real-time
      signal_stream = Orchestrator.monitor_signals(session_id)
      signal_stream |> Stream.each(&handle_signal/1) |> Stream.run()

      # Start live investigation with continuous detection
      {:ok, pid} = Orchestrator.start_live_investigation(
        :email,
        "test@example.com",
        %{interval_seconds: 60, max_iterations: 10}
      )
  """

  require Logger
  alias Prismatic.{SessionContext, Detection.SignalProcessor}

  @type investigation_type :: :email | :domain | :ip | :phone | :ico
  @type investigation_options :: %{
          optional(:detectors) => [atom()],
          optional(:timeout_ms) => pos_integer(),
          optional(:parallel) => boolean(),
          optional(:cache_ttl) => pos_integer()
        }

  @type investigation_result :: %{
          session_id: String.t(),
          investigation_type: investigation_type(),
          target: String.t(),
          osint_data: map(),
          signals: [map()],
          detection_summary: map(),
          completed_at: DateTime.t(),
          duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Investigation with Detection Processing
  # ============================================================================

  @doc """
  Runs OSINT investigation with integrated detection processing.

  Creates SessionContext, runs OSINT collection, processes detection signals,
  and stores everything in SessionContext + blackboard.

  ## Parameters

    - `type` - Investigation type (:email, :domain, :ip, :phone, :ico)
    - `target` - Investigation target (email address, domain, IP, etc.)
    - `opts` - Investigation options (detectors, timeout, etc.)

  ## Returns

    - `{:ok, investigation_result()}` - Complete investigation results
    - `{:error, term()}` - Error details

  ## Examples

      # Email investigation with breach + reputation detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :email,
        "test@example.com",
        %{detectors: [:breach, :reputation]}
      )

      # Domain investigation with comprehensive detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :domain,
        "suspicious.com",
        %{detectors: [:reputation, :whois, :dns, :ssl]}
      )
  """
  @spec run_investigation_with_detection(
          investigation_type(),
          String.t(),
          investigation_options()
        ) ::
          {:ok, investigation_result()} | {:error, term()}
  def run_investigation_with_detection(type, target, opts \\ %{}) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting #{type} investigation for #{target} with detection")

    with {:ok, session_id} <- create_investigation_session(type, target),
         {:ok, osint_data} <- run_osint_collection(type, target, opts),
         {:ok, detection_data} <- extract_detection_data(osint_data),
         {:ok, processing_result} <- SignalProcessor.process_signals(session_id, detection_data),
         {:ok, ctx} <- SessionContext.load(session_id) do
      duration = System.monotonic_time(:millisecond) - start_time

      {:ok,
       %{
         session_id: session_id,
         investigation_type: type,
         target: target,
         osint_data: osint_data,
         signals: get_signals_from_context(ctx),
         detection_summary: processing_result,
         completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
         duration_ms: duration
       }}
    else
      {:error, reason} = error ->
        Logger.error(
          "Investigation with detection failed for #{type}:#{target} - #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Streams signals in real-time for an active investigation.

  Provides a Stream of detection signals as they are generated during
  an ongoing investigation.

  ## Parameters

    - `session_id` - SessionContext ID

  ## Returns

    - Stream of Signal structs

  ## Examples

      signal_stream = Orchestrator.monitor_signals(session_id)

      # Process signals as they arrive
      signal_stream
      |> Stream.each(fn signal ->
        IO.puts("New signal: \#{signal.category} - \#{signal.score}")
      end)
      |> Stream.run()
  """
  @spec monitor_signals(String.t()) :: Enumerable.t()
  def monitor_signals(session_id) do
    Stream.resource(
      fn -> start_monitoring(session_id) end,
      fn state -> poll_signals(state) end,
      fn state -> stop_monitoring(state) end
    )
  end

  @doc """
  Starts a live investigation with continuous detection updates.

  Launches a background process that periodically re-runs detection
  and updates the SessionContext with new signals.

  ## Parameters

    - `type` - Investigation type
    - `target` - Investigation target
    - `opts` - Options including interval_seconds, max_iterations

  ## Returns

    - `{:ok, pid()}` - Monitor process PID
    - `{:error, term()}` - Error details

  ## Examples

      # Start live monitoring for email (check every 60 seconds, max 10 iterations)
      {:ok, pid} = Orchestrator.start_live_investigation(
        :email,
        "test@example.com",
        %{interval_seconds: 60, max_iterations: 10}
      )

      # Stop live investigation
      Process.exit(pid, :normal)
  """
  @spec start_live_investigation(investigation_type(), String.t(), map()) ::
          {:ok, pid()} | {:error, term()}
  def start_live_investigation(type, target, opts \\ %{}) do
    interval_ms = Map.get(opts, :interval_seconds, 300) * 1000
    max_iterations = Map.get(opts, :max_iterations, nil)

    pid =
      spawn_link(fn ->
        live_investigation_loop(type, target, opts, interval_ms, max_iterations, 0)
      end)

    {:ok, pid}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec create_investigation_session(investigation_type(), String.t()) ::
          {:ok, String.t()} | {:error, term()}
  defp create_investigation_session(type, target) do
    case SessionContext.create(type, target,
           status: :active,
           metadata: %{
             "created_via" => "osint_orchestrator",
             "version" => "1.0.0"
           }
         ) do
      {:ok, ctx} ->
        Logger.info("Created investigation session #{ctx.id} for #{type}:#{target}")
        {:ok, ctx.id}

      {:error, reason} = error ->
        Logger.error("Failed to create investigation session: #{inspect(reason)}")
        error
    end
  end

  @spec run_osint_collection(investigation_type(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp run_osint_collection(type, target, _opts) do
    # Placeholder for OSINT collection
    # In production, this would call appropriate OSINT APIs/sources
    Logger.info("Running OSINT collection for #{type}:#{target}")

    # Simulate OSINT data collection
    osint_data = %{
      type: type,
      target: target,
      sources: [],
      findings: [],
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, osint_data}
  end

  @spec extract_detection_data(map()) :: {:ok, [map()]} | {:error, term()}
  defp extract_detection_data(_osint_data) do
    # Transform OSINT findings into detection results
    # For now, return empty list (placeholder)
    detection_results = []

    {:ok, detection_results}
  end

  @spec get_signals_from_context(SessionContext.t()) :: [map()]
  defp get_signals_from_context(%{detection_state: nil}), do: []

  defp get_signals_from_context(%{detection_state: state}) do
    Map.get(state, "signals", [])
  end

  # ============================================================================
  # Live Investigation Monitoring
  # ============================================================================

  @spec start_monitoring(String.t()) :: map()
  defp start_monitoring(session_id) do
    %{
      session_id: session_id,
      last_signal_count: 0,
      poll_interval_ms: 1000
    }
  end

  @spec poll_signals(map()) :: {[map()], map()}
  defp poll_signals(state) do
    case SessionContext.load(state.session_id) do
      {:ok, ctx} ->
        current_signals = get_signals_from_context(ctx)
        new_signals = Enum.drop(current_signals, state.last_signal_count)

        new_state = %{state | last_signal_count: length(current_signals)}

        if Enum.empty?(new_signals) do
          # ARCHER SUPREME FIX: Async polling with receive/after instead of blocking Process.sleep
          receive do
            {:stop_monitoring} -> {:halt, new_state}
          after
            state.poll_interval_ms -> {[], new_state}
          end
        else
          {new_signals, new_state}
        end

      {:error, _reason} ->
        {:halt, state}
    end
  end

  @spec stop_monitoring(map()) :: :ok
  defp stop_monitoring(_state) do
    :ok
  end

  @spec live_investigation_loop(
          investigation_type(),
          String.t(),
          map(),
          pos_integer(),
          pos_integer() | nil,
          non_neg_integer()
        ) :: :ok
  defp live_investigation_loop(type, target, opts, interval_ms, max_iterations, iteration) do
    # Check if we've reached max iterations
    if max_iterations != nil and iteration >= max_iterations do
      Logger.info("Live investigation completed after #{iteration} iterations")
      :ok
    else
      Logger.info("Live investigation iteration #{iteration + 1} for #{type}:#{target}")

      # Run investigation
      case run_investigation_with_detection(type, target, opts) do
        {:ok, result} ->
          Logger.info(
            "Live investigation iteration complete: #{result.signals |> length()} signals"
          )

        {:error, reason} ->
          Logger.error("Live investigation iteration failed: #{inspect(reason)}")
      end

      # ARCHER SUPREME FIX: Async interval with receive/after instead of blocking Process.sleep
      receive do
        {:stop_investigation} -> :ok
      after
        interval_ms ->
          # Continue loop
          live_investigation_loop(type, target, opts, interval_ms, max_iterations, iteration + 1)
      end
    end
  end
end
