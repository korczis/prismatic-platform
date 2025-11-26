defmodule Prismatic.SessionContext do
  @moduledoc """
  Canonical SessionContext for OSINT investigations.

  This is the foundational mycelial hub that coordinates all aspects of an OSINT investigation,
  serving as the central integration point for:

  - Investigation state and lifecycle management
  - IR/PVM runtime state persistence
  - Detection Engine signal flow coordination
  - Blackboard memory persistence and query
  - LiveView UI real-time synchronization
  - Telemetry and performance monitoring

  ## Mycelial Integration Points

  The SessionContext acts as the "root mycelium" that connects all subsystems:

  1. **IR/PVM Bridge** - Persists reasoning state for resume/replay capability
  2. **Detection Engine** - Coordinates signal generation and artifact collection
  3. **Blackboard** - Stores investigation memory and enables cross-run queries
  4. **OSINT Pipeline** - Orchestrates multi-phase investigation workflow
  5. **LiveView** - Broadcasts real-time progress updates to UI
  6. **Telemetry** - Emits performance metrics and health events

  ## Architecture

  ```
  SessionContext (Mycelial Hub)
       |
       ├─→ IR/PVM Runtime State (reasoning persistence)
       ├─→ Detection Engine Signals (artifact collection)
       ├─→ Blackboard Memory (investigation memory)
       ├─→ Pipeline Orchestration (workflow coordination)
       ├─→ LiveView Updates (real-time UI sync)
       └─→ Telemetry Events (monitoring & observability)
  ```

  ## Investigation Types

  Supports multiple investigation target types:

  - `:email` - Email address investigation (breaches, reputation, WHOIS)
  - `:url` - URL/domain investigation (DNS, SSL, hosting, content)
  - `:domain` - Domain-specific investigation (WHOIS, DNS, subdomains)
  - `:ip` - IP address investigation (geolocation, ASN, reputation)
  - `:phone` - Phone number investigation (carrier, location, OSINT)
  - `:generic` - Generic investigation (custom identifier)

  ## Lifecycle States

  Investigation progresses through well-defined states:

  - `:created` - Initial state after creation
  - `:running` - Investigation actively executing
  - `:paused` - Investigation paused (manual or system)
  - `:completed` - Successfully completed
  - `:failed` - Failed with error
  - `:timeout` - Investigation timed out

  ## Storage Strategy

  Dual-storage architecture for performance and persistence:

  - **Primary**: ETS (in-memory, <1ms latency) - active investigations
  - **Secondary**: PostgreSQL (persistent, <10ms latency) - all investigations
  - **Sync**: Background sync ensures consistency every 60 seconds

  ## Usage Examples

      # Create email investigation
      {:ok, ctx} = SessionContext.create(:email, "target@example.com", tags: ["phishing"])

      # Update progress during investigation
      {:ok, ctx} = SessionContext.update_progress(ctx, 50, "detection_phase")

      # Mark investigation complete
      {:ok, ctx} = SessionContext.complete(ctx)

      # Handle failure
      {:ok, ctx} = SessionContext.fail(ctx, "API timeout")

      # Query investigations
      active_investigations = SessionContext.list(status: :running)
      email_investigations = SessionContext.list(investigation_type: :email)

  ## Mycelial State Fields

  The SessionContext maintains separate state maps for each integration point:

  - `ir_state` - IR/PVM graph snapshot, execution state, reasoning history
  - `detection_state` - Active detectors, signal buffer, artifact counts
  - `blackboard_state` - Memory keys, query cache, access patterns
  - `pipeline_state` - Current phase, agent statuses, coordination state

  This separation enables independent evolution of each subsystem while maintaining
  a unified coordination layer.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type investigation_type :: :email | :url | :domain | :ip | :phone | :generic
  @type status :: :created | :running | :paused | :completed | :failed | :timeout

  @type t :: %__MODULE__{
          id: binary(),
          investigation_type: investigation_type(),
          identifier: String.t(),
          status: status(),
          metadata: map(),
          tags: [String.t()],
          ir_state: map(),
          detection_state: map(),
          blackboard_state: map(),
          pipeline_state: map(),
          progress_percentage: integer(),
          current_phase: String.t() | nil,
          error_message: String.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "session_contexts" do
    # Core identification
    field :investigation_type, Ecto.Enum, values: [:email, :url, :domain, :ip, :phone, :generic]

    field :identifier, :string
    field :status, Ecto.Enum, values: [:created, :running, :paused, :completed, :failed, :timeout]

    # Metadata
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []

    # Mycelial state (each subsystem maintains its own state map)
    field :ir_state, :map, default: %{}
    field :detection_state, :map, default: %{}
    field :blackboard_state, :map, default: %{}
    field :pipeline_state, :map, default: %{}

    # Progress tracking
    field :progress_percentage, :integer, default: 0
    field :current_phase, :string
    field :error_message, :string

    # Timing
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :duration_ms, :integer

    # Relationships (M1.4 - investigation integration)
    has_many :investigations, Prismatic.Investigations.Investigation

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a new SessionContext for an investigation.

  ## Parameters

  - `investigation_type` - Type of investigation (`:email`, `:url`, `:domain`, `:ip`, `:phone`, `:generic`)
  - `identifier` - Target identifier (email address, URL, domain, IP, phone number, etc.)
  - `opts` - Optional keyword list with:
    - `:metadata` - Custom metadata map
    - `:tags` - List of tags for categorization

  ## Examples

      iex> SessionContext.create(:email, "test@example.com")
      {:ok, %SessionContext{investigation_type: :email, identifier: "test@example.com", status: :created}}

      iex> SessionContext.create(:url, "https://example.com", tags: ["phishing", "urgent"])
      {:ok, %SessionContext{tags: ["phishing", "urgent"]}}

      iex> SessionContext.create(:email, "invalid-email")
      {:error, %Ecto.Changeset{}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec create(investigation_type(), String.t(), keyword()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create(investigation_type, identifier, opts \\ []) do
    params = %{
      investigation_type: investigation_type,
      identifier: identifier,
      status: :created,
      metadata: Keyword.get(opts, :metadata, %{}),
      tags: Keyword.get(opts, :tags, []),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %__MODULE__{}
    |> changeset(params)
    |> Prismatic.Repo.insert()
  end

  # ============================================================================
  # CANONICAL LOAD/SAVE/PATCH API (Integration with Store)
  # ============================================================================

  @doc """
  Load SessionContext by ID from high-performance dual-storage (ETS + PostgreSQL).

  Uses the Store module for optimized caching with <1ms ETS hit latency.

  ## Examples

      iex> SessionContext.load("550e8400-e29b-41d4-a716-446655440000")
      {:ok, %SessionContext{...}}

      iex> SessionContext.load("invalid-id")
      {:error, :not_found}

  ## Performance

  - ETS cache hit: <1ms
  - PostgreSQL fallback: <50ms

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, :not_found}` if not found
  """
  @spec load(binary()) :: {:ok, t()} | {:error, :not_found}
  def load(session_id) when is_binary(session_id) do
    alias Prismatic.SessionContext.Store
    Store.load_session(session_id)
  end

  @doc """
  Load SessionContext by ID, raising on error.

  ## Examples

      iex> SessionContext.load!("550e8400-e29b-41d4-a716-446655440000")
      %SessionContext{...}

      iex> SessionContext.load!("invalid-id")
      ** (RuntimeError) SessionContext not found: invalid-id

  ## Returns

  - SessionContext struct
  - Raises RuntimeError if not found
  """
  @spec load!(binary()) :: t()
  def load!(session_id) when is_binary(session_id) do
    case load(session_id) do
      {:ok, ctx} -> ctx
      {:error, :not_found} -> raise "SessionContext not found: #{session_id}"
    end
  end

  @doc """
  Alias for `load/1` - get SessionContext by ID.

  Provided for compatibility with IR/PVM pipeline code.

  ## Examples

      iex> SessionContext.get("550e8400-e29b-41d4-a716-446655440000")
      {:ok, %SessionContext{...}}

  """
  @spec get(binary()) :: {:ok, t()} | {:error, :not_found}
  defdelegate get(session_id), to: __MODULE__, as: :load

  @doc """
  Save SessionContext to dual-storage (create or update).

  Uses Store module for write-through caching (PostgreSQL → ETS).

  ## Examples

      # Create new
      iex> ctx = %SessionContext{investigation_type: :email, identifier: "test@example.com", status: :created}
      iex> SessionContext.save(ctx)
      {:ok, %SessionContext{id: "...", ...}}

      # Update existing
      iex> {:ok, updated} = SessionContext.save(existing_ctx)

  ## Performance

  - PostgreSQL write: <20ms
  - ETS cache update: <1ms (after PostgreSQL success)

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec save(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def save(%__MODULE__{} = session_context) do
    alias Prismatic.SessionContext.Store
    Store.save_session(session_context)
  end

  @doc """
  Save SessionContext, raising on error.

  ## Examples

      iex> SessionContext.save!(ctx)
      %SessionContext{id: "...", ...}

      iex> SessionContext.save!(invalid_ctx)
      ** (RuntimeError) Failed to save SessionContext: ...

  ## Returns

  - SessionContext struct
  - Raises RuntimeError on validation failure
  """
  @spec save!(t()) :: t()
  def save!(%__MODULE__{} = session_context) do
    case save(session_context) do
      {:ok, ctx} -> ctx
      {:error, changeset} -> raise "Failed to save SessionContext: #{inspect(changeset.errors)}"
    end
  end

  @doc """
  Patch SessionContext with partial updates (optimized for mycelial state updates).

  Only updates specified fields, preserves rest of state. Common for:
  - IR/PVM state updates (ir_state)
  - Detection Engine signals (detection_state)
  - Blackboard memory (blackboard_state)
  - Pipeline progress (pipeline_state, progress_percentage)

  ## Examples

      # Update IR state and progress
      iex> SessionContext.patch(session_id, %{
      ...>   ir_state: %{graph_snapshot: updated_graph, execution_depth: 5},
      ...>   progress_percentage: 50,
      ...>   current_phase: "ir_reasoning"
      ...> })
      {:ok, %SessionContext{...}}

      # Add detection signals
      iex> SessionContext.patch(session_id, %{
      ...>   detection_state: %{"signals" => [new_signal | existing_signals]}
      ...> })
      {:ok, %SessionContext{...}}

  ## Performance

  - Load: <1ms (ETS hit) or <50ms (PostgreSQL)
  - Patch: <20ms (PostgreSQL update + ETS cache)

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, :not_found}` if session doesn't exist
  - `{:error, changeset}` on validation failure
  """
  @spec patch(binary(), map()) :: {:ok, t()} | {:error, :not_found | Ecto.Changeset.t()}
  def patch(session_id, updates) when is_binary(session_id) and is_map(updates) do
    alias Prismatic.SessionContext.Store
    Store.patch_session(session_id, updates)
  end

  @doc """
  Patch SessionContext, raising on error.

  ## Examples

      iex> SessionContext.patch!(session_id, %{progress_percentage: 75})
      %SessionContext{progress_percentage: 75, ...}

      iex> SessionContext.patch!("invalid-id", %{progress: 50})
      ** (RuntimeError) Failed to patch SessionContext: not found

  ## Returns

  - SessionContext struct
  - Raises RuntimeError on error
  """
  @spec patch!(binary(), map()) :: t()
  def patch!(session_id, updates) when is_binary(session_id) and is_map(updates) do
    case patch(session_id, updates) do
      {:ok, ctx} -> ctx
      {:error, :not_found} -> raise "Failed to patch SessionContext: not found"
      {:error, changeset} -> raise "Failed to patch SessionContext: #{inspect(changeset.errors)}"
    end
  end

  # ============================================================================
  # OSINT INVESTIGATION ORCHESTRATION API
  # ============================================================================

  @doc """
  Start an OSINT investigation with SessionContext initialization.

  Creates a SessionContext, initializes all mycelial states, and returns ready-to-use context.

  ## Parameters

  - `investigation_type` - Type of investigation (`:email`, `:url`, `:domain`, `:ip`, `:phone`, `:generic`)
  - `identifier` - Target identifier
  - `opts` - Optional keyword list with:
    - `:metadata` - Custom metadata map
    - `:tags` - List of tags
    - `:initialize_ir` - Initialize IR/PVM state (default: false)
    - `:initialize_detection` - Initialize detection state (default: true)

  ## Examples

      iex> {:ok, ctx} = SessionContext.start_investigation(:email, "target@example.com", tags: ["phishing"])
      iex> ctx.status
      :running

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, term}` on failure
  """
  @spec start_investigation(investigation_type(), String.t(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def start_investigation(investigation_type, identifier, opts \\ []) do
    # Create SessionContext
    with {:ok, ctx} <- create(investigation_type, identifier, opts) do
      # Initialize IR state if requested
      ctx =
        if Keyword.get(opts, :initialize_ir, false) do
          {:ok, ctx_with_ir} = start_reasoning(ctx)
          ctx_with_ir
        else
          ctx
        end

      # Initialize detection state if requested
      ctx =
        if Keyword.get(opts, :initialize_detection, true) do
          initialized_detection_state = %{
            "signals" => [],
            "artifacts" => [],
            "detectors_active" => [],
            "started_at" =>
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }

          {:ok, ctx_with_detection} = update(ctx, %{detection_state: initialized_detection_state})
          ctx_with_detection
        else
          ctx
        end

      # Update status to running
      {:ok, running_ctx} = update(ctx, %{status: :running})
      {:ok, running_ctx}
    end
  end

  @doc """
  Complete an OSINT investigation.

  Marks investigation as completed, finalizes all mycelial states, calculates duration.

  ## Examples

      iex> {:ok, ctx} = SessionContext.complete_investigation(ctx)
      iex> ctx.status
      :completed

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, term}` on failure
  """
  @spec complete_investigation(t()) :: {:ok, t()} | {:error, term()}
  def complete_investigation(%__MODULE__{} = ctx) do
    # Complete IR reasoning if active
    ctx =
      if get_in(ctx.ir_state, ["status"]) in ["initialized", "running"] do
        {:ok, ctx_with_completed_ir} = complete_reasoning(ctx)
        ctx_with_completed_ir
      else
        ctx
      end

    # Complete the overall investigation
    complete(ctx)
  end

  @doc """
  Add OSINT result to investigation.

  Stores OSINT data as artifact in detection_state and optionally as signal.

  ## Parameters

  - `ctx` - SessionContext instance
  - `result` - OSINT result map with:
    - `:source` - Data source (e.g., "haveibeenpwned", "shodan")
    - `:data` - Result data
    - `:type` - Result type (e.g., "breach", "reputation")
    - `:metadata` - Additional metadata
    - `:create_signal` - Create detection signal (default: false)
    - `:signal_score` - Signal score if creating signal (0.0-1.0)

  ## Examples

      iex> result = %{
      ...>   source: "haveibeenpwned",
      ...>   type: "breach",
      ...>   data: %{breaches: ["LinkedIn", "Adobe"]},
      ...>   metadata: %{found_at: DateTime.utc_now()}
      ...> }
      iex> {:ok, ctx} = SessionContext.add_osint_result(ctx, result)

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, term}` on failure
  """
  @spec add_osint_result(t(), map()) :: {:ok, t()} | {:error, term()}
  def add_osint_result(%__MODULE__{} = ctx, result) when is_map(result) do
    # Add as artifact
    artifact = %{
      "source" => Map.get(result, :source),
      "type" => Map.get(result, :type),
      "data" => Map.get(result, :data),
      "metadata" => Map.get(result, :metadata, %{}),
      "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    {:ok, ctx_with_artifact} = add_artifact(ctx, artifact)

    # Optionally create detection signal
    if Map.get(result, :create_signal, false) do
      alias Prismatic.Detection.Signal

      # Signal.new/1 expects keyword list, not map
      signal_params = [
        score: Map.get(result, :signal_score, 0.5),
        category: Map.get(result, :signal_category, :indicator),
        severity: Map.get(result, :signal_severity, :medium),
        source: Map.get(result, :source, "osint"),
        labels: Map.get(result, :signal_labels, []),
        evidence: [artifact],
        metadata: Map.get(result, :metadata, %{})
      ]

      {:ok, signal} = Signal.new(signal_params)
      add_signals(ctx_with_artifact, [signal])
    else
      {:ok, ctx_with_artifact}
    end
  end

  @doc """
  Get investigation status summary.

  Returns comprehensive investigation status including progress, signals, IR state, and timing.

  ## Examples

      iex> status = SessionContext.get_investigation_status(ctx)
      iex> status
      %{
        investigation_id: "...",
        status: :running,
        progress_percentage: 75,
        current_phase: "analysis",
        signal_count: 12,
        artifact_count: 8,
        ir_status: "running",
        duration_ms: 45000,
        started_at: ~U[...],
        estimated_completion: ~U[...]
      }

  ## Returns

  - Status summary map
  """
  @spec get_investigation_status(t()) :: map()
  def get_investigation_status(%__MODULE__{} = ctx) do
    signal_count = length(Map.get(ctx.detection_state, "signals", []))
    artifact_count = length(Map.get(ctx.detection_state, "artifacts", []))

    duration_ms =
      if ctx.started_at do
        now = DateTime.utc_now()
        DateTime.diff(now, ctx.started_at, :millisecond)
      else
        0
      end

    estimated_completion =
      if ctx.progress_percentage > 0 and ctx.progress_percentage < 100 do
        # Simple linear extrapolation
        estimated_total_ms = div(duration_ms * 100, ctx.progress_percentage)
        remaining_ms = estimated_total_ms - duration_ms

        DateTime.utc_now()
        |> DateTime.add(remaining_ms, :millisecond)
      else
        nil
      end

    %{
      investigation_id: ctx.id,
      investigation_type: ctx.investigation_type,
      identifier: ctx.identifier,
      status: ctx.status,
      progress_percentage: ctx.progress_percentage,
      current_phase: ctx.current_phase,
      signal_count: signal_count,
      artifact_count: artifact_count,
      ir_status: get_in(ctx.ir_state, ["status"]),
      ir_phase: get_in(ctx.ir_state, ["reasoning_phase"]),
      duration_ms: duration_ms,
      started_at: ctx.started_at,
      completed_at: ctx.completed_at,
      estimated_completion: estimated_completion,
      tags: ctx.tags,
      error_message: ctx.error_message
    }
  end

  @doc """
  Get all signals from investigation.

  Returns Signal structs for analysis, correlation, or export.

  ## Examples

      iex> signals = SessionContext.get_all_signals(ctx)
      iex> length(signals)
      15

  ## Returns

  - List of Signal structs
  """
  @spec get_all_signals(t()) :: [Prismatic.Detection.Signal.t()]
  def get_all_signals(%__MODULE__{} = ctx) do
    get_signals(ctx)
  end

  @doc """
  Export investigation data for reporting or archival.

  Returns comprehensive investigation data including all signals, artifacts, IR state, and metadata.

  ## Examples

      iex> export = SessionContext.export_investigation_data(ctx)
      iex> export
      %{
        investigation: %{...},
        signals: [...],
        artifacts: [...],
        ir_state: %{...},
        summary: %{...}
      }

  ## Returns

  - Export data map
  """
  @spec export_investigation_data(t()) :: map()
  def export_investigation_data(%__MODULE__{} = ctx) do
    signals = get_signals(ctx)
    signal_maps = Enum.map(signals, &Prismatic.Detection.Signal.to_map/1)

    %{
      investigation: %{
        id: ctx.id,
        investigation_type: ctx.investigation_type,
        identifier: ctx.identifier,
        status: ctx.status,
        started_at: ctx.started_at,
        completed_at: ctx.completed_at,
        duration_ms: ctx.duration_ms,
        tags: ctx.tags,
        metadata: ctx.metadata
      },
      progress: %{
        percentage: ctx.progress_percentage,
        current_phase: ctx.current_phase
      },
      signals: signal_maps,
      artifacts: Map.get(ctx.detection_state, "artifacts", []),
      ir_state: ctx.ir_state,
      blackboard_state: ctx.blackboard_state,
      pipeline_state: ctx.pipeline_state,
      summary: %{
        total_signals: length(signals),
        total_artifacts: length(Map.get(ctx.detection_state, "artifacts", [])),
        signal_aggregation: aggregate_signals(ctx)
      },
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Adds an artifact to the detection state.

  Artifacts are investigation outputs from Detection Engine (signals, evidence, metadata).

  ## Examples

      iex> SessionContext.add_artifact(ctx, %{type: "email_breach", source: "haveibeenpwned"})
      {:ok, %SessionContext{detection_state: %{artifacts: [%{...}]}}}

  """
  @spec add_artifact(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def add_artifact(%__MODULE__{} = ctx, artifact) when is_map(artifact) do
    artifacts = Map.get(ctx.detection_state, "artifacts", [])
    updated_artifacts = [artifact | artifacts]

    updated_detection_state = Map.put(ctx.detection_state, "artifacts", updated_artifacts)

    update(ctx, %{detection_state: updated_detection_state})
  end

  @doc """
  Adds a signal to the detection state.

  Signals are real-time events/notifications from Detection Engine.

  ## Examples

      iex> SessionContext.add_signal(ctx, %{type: "breach_detected", severity: "high"})
      {:ok, %SessionContext{detection_state: %{signals: [%{...}]}}}

  """
  @spec add_signal(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def add_signal(%__MODULE__{} = ctx, signal) when is_map(signal) do
    signals = Map.get(ctx.detection_state, "signals", [])
    updated_signals = [signal | signals]

    updated_detection_state = Map.put(ctx.detection_state, "signals", updated_signals)

    update(ctx, %{detection_state: updated_detection_state})
  end

  @doc """
  Updates SessionContext with new state.

  Supports partial updates to any field. Commonly used for updating mycelial state fields.

  ## Examples

      iex> SessionContext.update(ctx, %{metadata: %{priority: "high"}})
      {:ok, %SessionContext{metadata: %{priority: "high"}}}

      iex> SessionContext.update(ctx, %{ir_state: %{graph_snapshot: graph}})
      {:ok, %SessionContext{ir_state: %{graph_snapshot: ...}}}

  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update(%__MODULE__{} = session_context, attrs) do
    session_context
    |> changeset(attrs)
    |> Prismatic.Repo.update()
  end

  @doc """
  Retrieves SessionContext by ID.

  ## Examples

      iex> SessionContext.get(ctx.id)
      {:ok, %SessionContext{}}

      iex> SessionContext.get("nonexistent-id")
      {:error, :not_found}

  """
  @spec get(binary()) :: {:ok, t()} | {:error, :not_found}
  def get(id) when is_binary(id) do
    case Prismatic.Repo.get(__MODULE__, id) do
      nil -> {:error, :not_found}
      session_context -> {:ok, session_context}
    end
  rescue
    # Handle invalid UUID format gracefully
    Ecto.Query.CastError -> {:error, :not_found}
  end

  @doc """
  Lists all SessionContexts matching optional filters.

  ## Filters

  - `:investigation_type` - Filter by investigation type
  - `:status` - Filter by status
  - `:tags` - Filter by tags (matches any)

  ## Examples

      iex> SessionContext.list()
      [%SessionContext{}, ...]

      iex> SessionContext.list(status: :running)
      [%SessionContext{status: :running}, ...]

      iex> SessionContext.list(investigation_type: :email, status: :completed)
      [%SessionContext{investigation_type: :email, status: :completed}, ...]

  """
  @spec list(keyword()) :: [t()]
  def list(filters \\ []) do
    import Ecto.Query

    query = from(s in __MODULE__, as: :session_context)

    query =
      Enum.reduce(filters, query, fn
        {:investigation_type, type}, q ->
          from s in q, where: s.investigation_type == ^type

        {:status, status}, q ->
          from s in q, where: s.status == ^status

        {:tags, tags}, q when is_list(tags) ->
          from s in q, where: fragment("? && ?", s.tags, ^tags)

        _, q ->
          q
      end)

    Prismatic.Repo.all(query)
  end

  @doc """
  Updates progress percentage and current phase.

  Used by OSINT pipeline to report real-time progress to UI via LiveView.

  Automatically transitions to `:completed` status when progress reaches 100%.

  ## Examples

      iex> SessionContext.update_progress(ctx, 50, "detection_phase")
      {:ok, %SessionContext{progress_percentage: 50, current_phase: "detection_phase", status: :running}}

      iex> SessionContext.update_progress(ctx, 100, "complete")
      {:ok, %SessionContext{progress_percentage: 100, status: :completed}}

  """
  @spec update_progress(t(), integer(), String.t()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_progress(%__MODULE__{} = ctx, percentage, phase) when is_integer(percentage) do
    update(ctx, %{
      progress_percentage: percentage,
      current_phase: phase,
      status: if(percentage == 100, do: :completed, else: :running)
    })
  end

  @doc """
  Marks SessionContext as failed with error message.

  ## Examples

      iex> SessionContext.fail(ctx, "API timeout after 30 seconds")
      {:ok, %SessionContext{status: :failed, error_message: "API timeout after 30 seconds"}}

  """
  @spec fail(t(), String.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def fail(%__MODULE__{} = ctx, error_message) do
    update(ctx, %{
      status: :failed,
      error_message: error_message,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Completes SessionContext successfully.

  Calculates investigation duration and marks as completed.

  ## Examples

      iex> SessionContext.complete(ctx)
      {:ok, %SessionContext{status: :completed, duration_ms: 12543, progress_percentage: 100}}

  """
  @spec complete(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def complete(%__MODULE__{} = ctx) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration_ms =
      if ctx.started_at do
        DateTime.diff(now, ctx.started_at, :millisecond)
      else
        nil
      end

    update(ctx, %{
      status: :completed,
      completed_at: now,
      duration_ms: duration_ms,
      progress_percentage: 100
    })
  end

  @doc """
  Runs detection for the SessionContext identifier and integrates signals into detection_state.

  This is the primary mycelial integration point for the Detection Engine.
  It runs detection based on the SessionContext's investigation type and identifier,
  then seamlessly merges the results into the detection_state JSONB field.

  ## Usage

      # Run detection for email investigation
      {:ok, updated_ctx} = SessionContext.run_detection(email_ctx)

      # Run detection with specific options
      {:ok, updated_ctx} = SessionContext.run_detection(ctx, %{
        mode: :parallel,
        timeout: 15_000
      })

  ## Returns

  - `{:ok, updated_context}` - SessionContext with signals merged into detection_state
  - `{:error, reason}` - If detection fails or SessionContext is invalid

  ## Examples

      iex> {:ok, ctx} = SessionContext.create(:email, "suspect@example.com")
      iex> {:ok, ctx_with_signals} = SessionContext.run_detection(ctx)
      iex> ctx_with_signals.detection_state["signals"]
      [%{"id" => "signal_...", "score" => 0.85, "category" => :threat, ...}]

  """
  @spec run_detection(t(), map()) :: {:ok, t()} | {:error, term()}
  def run_detection(%__MODULE__{} = ctx, opts \\ %{}) do
    alias Prismatic.Detection.Universal

    # Build input based on investigation type and identifier
    input = build_detection_input(ctx)

    # Run detection via Universal Detector
    with {:ok, updated_session_map} <- Universal.detect_for_session(ctx, input, opts) do
      # Update SessionContext with new detection_state
      update(ctx, %{detection_state: updated_session_map.detection_state})
    end
  end

  @doc """
  Adds new signals to the SessionContext detection_state.

  This enables manual signal injection or signals from external sources
  to be integrated into the mycelial signal flow.

  ## Parameters

  - `ctx` - SessionContext struct
  - `signals` - List of Signal structs or signal maps to add

  ## Examples

      iex> {:ok, signal} = Signal.new(score: 0.9, category: :threat, severity: :critical, source: "manual")
      iex> {:ok, updated_ctx} = SessionContext.add_signals(ctx, [signal])

  """
  @spec add_signals(t(), [Prismatic.Detection.Signal.t() | map()]) ::
          {:ok, t()} | {:error, term()}
  def add_signals(%__MODULE__{} = ctx, signals) when is_list(signals) do
    alias Prismatic.Detection.Signal

    # Convert Signal structs to maps
    signal_maps =
      Enum.map(signals, fn
        %Signal{} = signal -> Signal.to_map(signal)
        signal_map when is_map(signal_map) -> signal_map
      end)

    # Get current detection_state or initialize
    current_state = ctx.detection_state || %{}
    existing_signals = Map.get(current_state, "signals", [])

    # Merge new signals
    updated_state = Map.put(current_state, "signals", existing_signals ++ signal_maps)

    # Update SessionContext
    update(ctx, %{detection_state: updated_state})
  end

  @doc """
  Correlates existing signals in SessionContext with new signals.

  This enables correlation analysis between previously collected signals
  and new detection results, supporting progressive intelligence building.

  ## Examples

      iex> {:ok, new_signals} = Universal.run_detection(%{email: "related@example.com"})
      iex> {:ok, correlations} = SessionContext.correlate_signals(ctx, new_signals)
      iex> correlations
      [%{signal1: %{...}, signal2: %{...}, correlation_score: 0.78, ...}]

  """
  @spec correlate_signals(t(), [Prismatic.Detection.Signal.t()]) ::
          {:ok, [map()]} | {:error, term()}
  def correlate_signals(%__MODULE__{} = ctx, new_signals) when is_list(new_signals) do
    alias Prismatic.Detection.{Universal, Signal}

    # Extract existing signals from detection_state
    existing_signal_maps = get_in(ctx, [Access.key(:detection_state), "signals"]) || []

    # Convert existing signal maps back to Signal structs
    existing_signals =
      Enum.map(existing_signal_maps, fn signal_map ->
        {:ok, signal} = Signal.from_map(signal_map)
        signal
      end)

    # Run correlation analysis
    Universal.correlate_with_existing(new_signals, existing_signals)
  end

  @doc """
  Gets all signals from the SessionContext detection_state.

  Returns signals as Signal structs for further analysis or correlation.

  ## Examples

      iex> signals = SessionContext.get_signals(ctx)
      iex> length(signals)
      5
      iex> hd(signals)
      %Signal{id: "signal_...", score: 0.85, ...}

  """
  @spec get_signals(t()) :: [Prismatic.Detection.Signal.t()]
  def get_signals(%__MODULE__{} = ctx) do
    alias Prismatic.Detection.Signal

    signal_maps = get_in(ctx, [Access.key(:detection_state), "signals"]) || []

    Enum.map(signal_maps, fn signal_map ->
      {:ok, signal} = Signal.from_map(signal_map)
      signal
    end)
  end

  @doc """
  Aggregates all signals in the SessionContext for summary reporting.

  Returns aggregated signal statistics including counts, average scores,
  severity distribution, and category breakdown.

  ## Examples

      iex> aggregation = SessionContext.aggregate_signals(ctx)
      iex> aggregation
      %{
        total_signals: 8,
        average_score: 0.72,
        max_score: 0.95,
        categories: %{threat: 3, anomaly: 2, indicator: 3},
        severity_distribution: %{critical: 1, high: 2, medium: 3, low: 2}
      }

  """
  @spec aggregate_signals(t()) :: map()
  def aggregate_signals(%__MODULE__{} = ctx) do
    alias Prismatic.Detection.Signal

    signals = get_signals(ctx)
    Signal.aggregate_signals(signals)
  end

  @doc """
  Updates the detection phase progress and merges phase-specific signals.

  This is used by the OSINT pipeline to report detection progress and
  integrate phase-specific signal results into the overall detection_state.

  ## Parameters

  - `ctx` - SessionContext struct
  - `phase` - Current detection phase (e.g., "breach_detection", "reputation_analysis")
  - `progress` - Progress percentage (0-100)
  - `phase_signals` - Signals generated in this detection phase

  ## Examples

      iex> phase_signals = [breach_signal, reputation_signal]
      iex> {:ok, updated_ctx} = SessionContext.update_detection_progress(ctx, "breach_detection", 75, phase_signals)

  """
  @spec update_detection_progress(t(), String.t(), integer(), [Prismatic.Detection.Signal.t()]) ::
          {:ok, t()} | {:error, term()}
  def update_detection_progress(%__MODULE__{} = ctx, phase, progress, phase_signals)
      when is_binary(phase) and is_integer(progress) and is_list(phase_signals) do
    # First, add the phase signals
    with {:ok, ctx_with_signals} <- add_signals(ctx, phase_signals) do
      # Update overall progress and current phase
      update_progress(ctx_with_signals, progress, phase)
    end
  end

  @doc """
  Enables real-time signal streaming for LiveView integration.

  Returns a stream of signals as they are added to the SessionContext,
  enabling real-time UI updates during investigation progression.

  ## Usage

      # In LiveView
      def mount(_, _, socket) do
        ctx = get_session_context(socket)
        stream = SessionContext.stream_signals(ctx)

        {:ok, socket |> stream_configure(:signals, stream)}
      end

  """
  @spec stream_signals(t()) :: Enumerable.t()
  def stream_signals(%__MODULE__{} = ctx) do
    signals = get_signals(ctx)
    Stream.map(signals, fn signal -> {signal.id, signal} end)
  end

  # IR/PVM State Management Functions

  @doc """
  Initializes IR/PVM reasoning state for the session.

  Sets up the initial IR state structure with empty graph, runtime tracking,
  and reasoning history. This should be called when starting IR-based reasoning.

  ## Examples

      iex> SessionContext.start_reasoning(ctx, %{model: "claude-3-5-sonnet-20241022"})
      {:ok, %SessionContext{ir_state: %{"status" => "initialized", ...}}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec start_reasoning(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def start_reasoning(%__MODULE__{} = ctx, opts \\ %{}) do
    initial_ir_state = %{
      "status" => "initialized",
      "reasoning_phase" => "startup",
      "graph" => %{"nodes" => [], "edges" => []},
      "runtime" => %{
        "registers" => %{},
        "instruction_pointer" => 0,
        "audit_trail" => [],
        "errors" => []
      },
      "history" => [],
      "metadata" =>
        Map.merge(
          %{
            "started_at" =>
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            "model" => Map.get(opts, :model, "claude-3-5-sonnet-20241022")
          },
          opts
        )
    }

    update(ctx, %{ir_state: initial_ir_state})
  end

  @doc """
  Updates the reasoning state during IR/PVM execution.

  Records state transitions, graph updates, and execution progress.

  ## Parameters

  - `ctx` - SessionContext instance
  - `phase` - Current reasoning phase (string, e.g., "ir_construction", "pvm_execution")
  - `state_update` - Map with state updates (graph, runtime, etc.)

  ## Examples

      iex> SessionContext.update_reasoning_state(ctx, "ir_construction", %{
      ...>   graph: %{nodes: [...], edges: [...]},
      ...>   progress: 35
      ...> })
      {:ok, %SessionContext{ir_state: %{"reasoning_phase" => "ir_construction", ...}}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec update_reasoning_state(t(), String.t(), map()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_reasoning_state(%__MODULE__{} = ctx, phase, state_update)
      when is_binary(phase) and is_map(state_update) do
    current_ir_state = ctx.ir_state || %{}

    # Record history entry
    history_entry = %{
      "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "phase" => phase,
      "update" => state_update
    }

    updated_history = [history_entry | Map.get(current_ir_state, "history", [])]

    # Merge state updates
    updated_ir_state =
      current_ir_state
      |> Map.put("reasoning_phase", phase)
      |> Map.put("status", "running")
      |> Map.put("history", updated_history)
      |> deep_merge(state_update)

    update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Records a PVM execution trace event.

  Logs PVM instruction execution, register updates, and audit trail events
  for debugging and replay capability.

  ## Parameters

  - `ctx` - SessionContext instance
  - `trace_event` - Map with trace details (instruction_id, registers, timestamp, etc.)

  ## Examples

      iex> SessionContext.record_pvm_trace(ctx, %{
      ...>   instruction_id: "instr_5",
      ...>   registers: %{"r1" => data},
      ...>   duration_ms: 45
      ...> })
      {:ok, %SessionContext{ir_state: %{"runtime" => %{"audit_trail" => [...]}}}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec record_pvm_trace(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def record_pvm_trace(%__MODULE__{} = ctx, trace_event) when is_map(trace_event) do
    current_ir_state = ctx.ir_state || %{}
    current_runtime = Map.get(current_ir_state, "runtime", %{})
    current_audit_trail = Map.get(current_runtime, "audit_trail", [])

    # Add timestamp if not present
    enhanced_trace =
      trace_event
      |> Map.put_new(
        "timestamp",
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )
      |> Map.put_new("status", "completed")

    updated_audit_trail = [enhanced_trace | current_audit_trail]

    updated_runtime = Map.put(current_runtime, "audit_trail", updated_audit_trail)
    updated_ir_state = Map.put(current_ir_state, "runtime", updated_runtime)

    update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Marks IR/PVM reasoning as complete.

  Finalizes reasoning state, calculates duration, and sets status to completed.

  ## Examples

      iex> SessionContext.complete_reasoning(ctx)
      {:ok, %SessionContext{ir_state: %{"status" => "completed", ...}}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec complete_reasoning(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def complete_reasoning(%__MODULE__{} = ctx) do
    current_ir_state = ctx.ir_state || %{}
    started_at_str = get_in(current_ir_state, ["metadata", "started_at"])

    duration_ms =
      if started_at_str do
        {:ok, started_at, 0} = DateTime.from_iso8601(started_at_str)
        now = DateTime.utc_now()
        DateTime.diff(now, started_at, :millisecond)
      else
        0
      end

    updated_ir_state =
      current_ir_state
      |> Map.put("status", "completed")
      |> Map.put("reasoning_phase", "finished")
      |> put_in(
        ["metadata", "completed_at"],
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )
      |> put_in(["metadata", "duration_ms"], duration_ms)

    update(ctx, %{ir_state: updated_ir_state})
  end

  @doc """
  Marks IR/PVM reasoning as failed with error message.

  ## Parameters

  - `ctx` - SessionContext instance
  - `error_message` - Error description string

  ## Examples

      iex> SessionContext.fail_reasoning(ctx, "PVM execution timeout")
      {:ok, %SessionContext{ir_state: %{"status" => "failed", ...}}}

  ## Returns

  - `{:ok, session_context}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec fail_reasoning(t(), String.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def fail_reasoning(%__MODULE__{} = ctx, error_message) when is_binary(error_message) do
    current_ir_state = ctx.ir_state || %{}

    updated_ir_state =
      current_ir_state
      |> Map.put("status", "failed")
      |> Map.put("reasoning_phase", "error")
      |> put_in(["metadata", "error_message"], error_message)
      |> put_in(
        ["metadata", "failed_at"],
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    update(ctx, %{ir_state: updated_ir_state, error_message: error_message})
  end

  @doc """
  Retrieves the current IR/PVM state.

  ## Examples

      iex> SessionContext.get_ir_state(ctx)
      %{"status" => "running", "reasoning_phase" => "ir_construction", ...}

  ## Returns

  - IR state map (empty map if not initialized)
  """
  @spec get_ir_state(t()) :: map()
  def get_ir_state(%__MODULE__{} = ctx) do
    ctx.ir_state || %{}
  end

  @doc """
  Retrieves the current PVM runtime state (registers, instruction pointer, audit trail).

  ## Examples

      iex> SessionContext.get_pvm_runtime(ctx)
      %{"registers" => %{...}, "instruction_pointer" => 5, "audit_trail" => [...]}

  ## Returns

  - PVM runtime map (empty map if not initialized)
  """
  @spec get_pvm_runtime(t()) :: map()
  def get_pvm_runtime(%__MODULE__{} = ctx) do
    get_in(ctx.ir_state || %{}, ["runtime"]) || %{}
  end

  # Private detection helper functions

  @spec build_detection_input(t()) :: map()
  defp build_detection_input(%__MODULE__{} = ctx) do
    case ctx.investigation_type do
      :email -> %{email: ctx.identifier}
      :url -> %{url: ctx.identifier}
      :domain -> %{domain: ctx.identifier}
      :ip -> %{ip: ctx.identifier}
      :phone -> %{phone: ctx.identifier}
      :generic -> %{identifier: ctx.identifier}
    end
  end

  # Private functions

  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  defp changeset(session_context, attrs) do
    session_context
    |> cast(attrs, [
      :investigation_type,
      :identifier,
      :status,
      :metadata,
      :tags,
      :ir_state,
      :detection_state,
      :blackboard_state,
      :pipeline_state,
      :progress_percentage,
      :current_phase,
      :error_message,
      :started_at,
      :completed_at,
      :duration_ms
    ])
    |> validate_required([:investigation_type, :identifier, :status])
    |> validate_number(:progress_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_identifier()
  end

  defp validate_identifier(changeset) do
    identifier = get_field(changeset, :identifier)
    investigation_type = get_field(changeset, :investigation_type)

    case {investigation_type, identifier} do
      {:email, email} when is_binary(email) ->
        if String.contains?(email, "@"),
          do: changeset,
          else: add_error(changeset, :identifier, "invalid email format")

      {:url, url} when is_binary(url) ->
        if String.starts_with?(url, ["http://", "https://"]),
          do: changeset,
          else: add_error(changeset, :identifier, "invalid URL format")

      {_, _} ->
        changeset
    end
  end

  # Deep merge two maps recursively
  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn
      _key, left_val, right_val when is_map(left_val) and is_map(right_val) ->
        deep_merge(left_val, right_val)

      _key, _left_val, right_val ->
        right_val
    end)
  end

  defp deep_merge(_left, right), do: right
end
