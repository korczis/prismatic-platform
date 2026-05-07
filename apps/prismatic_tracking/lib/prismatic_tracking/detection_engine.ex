defmodule PrismaticTracking.DetectionEngine do
  @moduledoc """
  Core detection engine for the Passive Tracking Detection System.

  This GenServer orchestrates all tracking analysis operations including:
  - Browser fingerprinting analysis
  - Active tracker detection
  - Privacy protection assessment
  - OSINT risk evaluation

  The engine manages session state, coordinates between different analysis
  modules, and provides a unified interface for tracking detection operations.

  ## Architecture

  The detection engine follows a pipeline architecture:

  ```
  Browser Data → Fingerprint Analysis → Privacy Assessment → OSINT Risk → Results
  ```

  Each stage can run independently or as part of a comprehensive analysis pipeline.

  ## Session Management

  Sessions are identified by unique UUIDs and maintain state throughout the
  analysis process. Session data includes:

  - Browser characteristics and user agent information
  - Collected fingerprint vectors
  - Detected tracking mechanisms
  - Privacy protection assessment results
  - OSINT risk calculations
  - Analysis timestamps and metadata

  ## Telemetry

  The engine emits comprehensive telemetry events for monitoring:

  - `[:prismatic, :tracking, :session, :started]`
  - `[:prismatic, :tracking, :session, :completed]`
  - `[:prismatic, :tracking, :fingerprint, :collected]`
  - `[:prismatic, :tracking, :trackers, :detected]`
  - `[:prismatic, :tracking, :privacy, :assessed]`
  - `[:prismatic, :tracking, :osint_risk, :calculated]`
  """

  use GenServer
  require Logger

  alias PrismaticTracking.Fingerprint.Collector
  alias PrismaticTracking.OSINTRisk.Calculator
  alias PrismaticTracking.Privacy.Analyzer
  alias PrismaticTracking.Tracking.Detector

  @type session_id :: binary()
  @type session_data :: %{
          session_id: session_id(),
          started_at: DateTime.t(),
          browser_data: map(),
          fingerprint_analysis: map() | nil,
          tracking_detection: map() | nil,
          privacy_assessment: map() | nil,
          osint_risk: map() | nil,
          status: :initializing | :analyzing | :completed | :failed
        }

  # Session timeout in milliseconds (30 minutes)
  @session_timeout 30 * 60 * 1000

  ## Public API

  @doc """
  Starts the detection engine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a new tracking analysis session.

  Returns a unique session ID that should be used for all subsequent
  operations within this session.

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.DetectionEngine.start_session()
      iex> is_binary(session_id)
      true

  """
  @spec start_session() :: {:ok, session_id()}
  def start_session do
    GenServer.call(__MODULE__, :start_session, 5_000)
  end

  @doc """
  Analyze browser fingerprint for the given session.

  Collects comprehensive fingerprint data including canvas, WebGL,
  audio context, fonts, hardware, and behavioral characteristics.

  ## Examples

      iex> {:ok, session_id} = start_session()
      iex> browser_data = %{user_agent: "Mozilla/5.0...", ip_address: "192.168.1.1"}
      iex> {:ok, analysis} = analyze_fingerprint(session_id, browser_data)
      iex> Map.has_key?(analysis, :uniqueness_score)
      true

  """
  @spec analyze_fingerprint(session_id(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_fingerprint(session_id, browser_data) do
    GenServer.call(__MODULE__, {:analyze_fingerprint, session_id, browser_data}, 5_000)
  end

  @doc """
  Detect active trackers and tracking mechanisms.

  Analyzes the given URL for various tracking scripts, pixels,
  and fingerprinting attempts.

  ## Examples

      iex> {:ok, session_id} = start_session()
      iex> {:ok, detection} = analyze_trackers(session_id, "https://example.com")
      iex> Map.has_key?(detection, :detected_trackers)
      true

  """
  @spec analyze_trackers(session_id(), String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_trackers(session_id, url) do
    GenServer.call(__MODULE__, {:analyze_trackers, session_id, url}, 30_000)
  end

  @doc """
  Perform comprehensive analysis including all detection vectors.

  This is the main analysis function that orchestrates fingerprinting,
  tracker detection, privacy assessment, and OSINT risk calculation.

  ## Examples

      iex> {:ok, session_id} = start_session()
      iex> browser_data = %{user_agent: "Mozilla/5.0...", ip_address: "192.168.1.1"}
      iex> {:ok, results} = comprehensive_analysis(session_id, browser_data, "https://example.com")
      iex> Map.keys(results)
      [:fingerprint_analysis, :tracking_detection, :privacy_assessment, :osint_risk]

  """
  @spec comprehensive_analysis(session_id(), map(), String.t()) :: {:ok, map()} | {:error, term()}
  def comprehensive_analysis(session_id, browser_data, url) do
    GenServer.call(__MODULE__, {:comprehensive_analysis, session_id, browser_data, url}, 60_000)
  end

  @doc """
  Get comprehensive results for a session.

  Returns all available analysis data for the session including
  fingerprint analysis, tracking detection, privacy assessment,
  and OSINT risk evaluation.
  """
  @spec get_comprehensive_results(session_id()) :: {:ok, map()} | {:error, term()}
  def get_comprehensive_results(session_id) do
    GenServer.call(__MODULE__, {:get_results, session_id}, 5_000)
  end

  @doc """
  Stop and cleanup a session.

  Removes session data and frees resources.
  """
  @spec stop_session(session_id()) :: :ok
  def stop_session(session_id) do
    GenServer.cast(__MODULE__, {:stop_session, session_id})
  end

  @doc """
  Cleanup all active sessions.

  Used during application shutdown to properly cleanup resources.
  """
  @spec cleanup_all_sessions() :: :ok
  def cleanup_all_sessions do
    GenServer.cast(__MODULE__, :cleanup_all_sessions)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    # Schedule periodic cleanup of expired sessions
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    state = %{
      sessions: %{},
      session_count: 0
    }

    Logger.info("[PrismaticTracking.DetectionEngine] Detection engine started")
    {:ok, state}
  end

  @impl GenServer
  def handle_call(:start_session, _from, state) do
    session_id = generate_session_id()
    session_data = create_session(session_id)

    updated_state = %{
      state
      | sessions: Map.put(state.sessions, session_id, session_data),
        session_count: state.session_count + 1
    }

    emit_telemetry(:session_started, %{session_id: session_id})
    Logger.debug("[DetectionEngine] Started session: #{session_id}")

    {:reply, {:ok, session_id}, updated_state}
  end

  @impl GenServer
  def handle_call({:analyze_fingerprint, session_id, browser_data}, _from, state) do
    case get_session(state, session_id) do
      {:ok, session} ->
        case perform_fingerprint_analysis(session, browser_data) do
          {:ok, analysis, updated_session} ->
            updated_state = update_session(state, session_id, updated_session)
            emit_telemetry(:fingerprint_collected, %{session_id: session_id, vectors: map_size(analysis)})
            {:reply, {:ok, analysis}, updated_state}

          {:error, reason} ->
            Logger.error("[DetectionEngine] Fingerprint analysis failed for #{session_id}: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:analyze_trackers, session_id, url}, _from, state) do
    case get_session(state, session_id) do
      {:ok, session} ->
        case perform_tracker_analysis(session, url) do
          {:ok, detection, updated_session} ->
            updated_state = update_session(state, session_id, updated_session)
            emit_telemetry(:trackers_detected, %{session_id: session_id, tracker_count: length(detection.detected_trackers)})
            {:reply, {:ok, detection}, updated_state}

          {:error, reason} ->
            Logger.error("[DetectionEngine] Tracker analysis failed for #{session_id}: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:comprehensive_analysis, session_id, browser_data, url}, _from, state) do
    case get_session(state, session_id) do
      {:ok, session} ->
        case perform_comprehensive_analysis(session, browser_data, url) do
          {:ok, results, updated_session} ->
            updated_state = update_session(state, session_id, updated_session)
            emit_telemetry(:comprehensive_analysis_completed, %{session_id: session_id})
            {:reply, {:ok, results}, updated_state}

          {:error, reason} ->
            Logger.error("[DetectionEngine] Comprehensive analysis failed for #{session_id}: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_results, session_id}, _from, state) do
    case get_session(state, session_id) do
      {:ok, session} ->
        results = compile_session_results(session)
        {:reply, {:ok, results}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_cast({:stop_session, session_id}, state) do
    updated_state = %{state | sessions: Map.delete(state.sessions, session_id)}
    emit_telemetry(:session_stopped, %{session_id: session_id})
    Logger.debug("[DetectionEngine] Stopped session: #{session_id}")
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast(:cleanup_all_sessions, state) do
    Logger.info("[DetectionEngine] Cleaning up all sessions")
    {:noreply, %{state | sessions: %{}}}
  end

  @impl GenServer
  def handle_info(:cleanup_expired_sessions, state) do
    # Remove sessions older than timeout
    now = DateTime.utc_now()
    active_sessions =
      state.sessions
      |> Enum.reject(fn {_id, session} ->
        DateTime.diff(now, session.started_at, :millisecond) > @session_timeout
      end)
      |> Map.new()

    cleaned_count = map_size(state.sessions) - map_size(active_sessions)
    if cleaned_count > 0 do
      Logger.info("[DetectionEngine] Cleaned up #{cleaned_count} expired sessions")
    end

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    {:noreply, %{state | sessions: active_sessions}}
  end

  ## Private Functions

  @spec generate_session_id() :: session_id()
  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  @spec create_session(session_id()) :: session_data()
  defp create_session(session_id) do
    %{
      session_id: session_id,
      started_at: DateTime.utc_now(),
      browser_data: %{},
      fingerprint_analysis: nil,
      tracking_detection: nil,
      privacy_assessment: nil,
      osint_risk: nil,
      status: :initializing
    }
  end

  @spec get_session(map(), session_id()) :: {:ok, session_data()} | {:error, :session_not_found}
  defp get_session(state, session_id) do
    case Map.get(state.sessions, session_id) do
      nil -> {:error, :session_not_found}
      session -> {:ok, session}
    end
  end

  @spec update_session(map(), session_id(), session_data()) :: map()
  defp update_session(state, session_id, session_data) do
    %{state | sessions: Map.put(state.sessions, session_id, session_data)}
  end

  @spec perform_fingerprint_analysis(session_data(), map()) :: {:ok, map(), session_data()} | {:error, term()}
  defp perform_fingerprint_analysis(session, browser_data) do
    updated_session = %{session | browser_data: browser_data, status: :analyzing}

    case Collector.collect_comprehensive_fingerprint(session.session_id, browser_data) do
      {:ok, analysis} ->
        final_session = %{updated_session | fingerprint_analysis: analysis}
        {:ok, analysis, final_session}

      error ->
        error
    end
  end

  @spec perform_tracker_analysis(session_data(), String.t()) :: {:ok, map(), session_data()} | {:error, term()}
  defp perform_tracker_analysis(session, url) do
    case Detector.scan_for_trackers(session.session_id, url) do
      {:ok, detection} ->
        updated_session = %{session | tracking_detection: detection}
        {:ok, detection, updated_session}

      error ->
        error
    end
  end

  @spec perform_comprehensive_analysis(session_data(), map(), String.t()) :: {:ok, map(), session_data()} | {:error, term()}
  defp perform_comprehensive_analysis(session, browser_data, url) do
    with {:ok, fingerprint, session1} <- perform_fingerprint_analysis(session, browser_data),
         {:ok, tracking, session2} <- perform_tracker_analysis(session1, url),
         {:ok, privacy} <- Analyzer.evaluate_privacy_protection(session2.session_id),
         {:ok, osint_risk} <- Calculator.calculate_comprehensive_risk(session2.session_id) do

      final_session = %{session2 |
        privacy_assessment: privacy,
        osint_risk: osint_risk,
        status: :completed
      }

      results = %{
        fingerprint_analysis: fingerprint,
        tracking_detection: tracking,
        privacy_assessment: privacy,
        osint_risk: osint_risk
      }

      {:ok, results, final_session}
    else
      error -> error
    end
  end

  @spec compile_session_results(session_data()) :: map()
  defp compile_session_results(session) do
    %{
      session_id: session.session_id,
      started_at: session.started_at,
      status: session.status,
      fingerprint_analysis: session.fingerprint_analysis,
      tracking_detection: session.tracking_detection,
      privacy_assessment: session.privacy_assessment,
      osint_risk: session.osint_risk
    }
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute([:prismatic, :tracking, :detection_engine, event], %{count: 1}, metadata)
  end
end
