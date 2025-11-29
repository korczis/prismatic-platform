defmodule Prismatic.Investigations.EpistemicRun do
  @moduledoc """
  EpistemicRun schema for tracking OSINT investigation runs.

  An EpistemicRun represents a single execution of the epistemic investigation
  pipeline for a specific Case. It tracks progress, coordinates agents via MCP,
  and aggregates results into a final report.

  ## Lifecycle States

  - `:pending` - Run created, waiting to start
  - `:initializing` - Setting up agents and MCP coordination
  - `:collecting` - OSINT agents gathering data
  - `:analyzing` - IR/reasoning agents processing data
  - `:validating` - Quality validation and consistency checks
  - `:synthesizing` - Report generation
  - `:completed` - Run finished successfully
  - `:failed` - Run failed with errors
  - `:cancelled` - Run cancelled by user

  ## Progress Tracking

  The `progress` field contains a map with:
  - `current_phase` - Current pipeline phase
  - `completion_pct` - Overall completion percentage (0-100)
  - `agents_active` - List of currently active agent IDs
  - `agents_completed` - List of completed agent IDs
  - `artifacts_collected` - Count of artifacts collected

  ## MCP Coordination

  The `mcp_context` field stores:
  - `blackboard_key` - MCP blackboard coordination key
  - `society_id` - Agent society identifier
  - `run_metadata` - Additional coordination metadata

  ## Examples

      # Create new run
      %EpistemicRun{}
      |> EpistemicRun.changeset(%{
        case_id: case_id,
        status: :pending
      })
      |> Repo.insert()

      # Update progress
      run
      |> EpistemicRun.update_progress(:collecting, 35, %{
        agents_active: ["osint-1", "osint-2"]
      })
      |> Repo.update()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.Case

  @type status ::
          :pending
          | :initializing
          | :collecting
          | :analyzing
          | :validating
          | :synthesizing
          | :completed
          | :failed
          | :cancelled

  @type phase ::
          :init
          | :osint_collection
          | :ir_analysis
          | :quality_validation
          | :report_synthesis
          | :complete

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t(),
          status: status(),
          progress: map(),
          mcp_context: map(),
          agents_used: [String.t()],
          error_message: String.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "epistemic_runs" do
    belongs_to :case, Case

    field :status, Ecto.Enum,
      values: [
        :pending,
        :initializing,
        :collecting,
        :analyzing,
        :validating,
        :synthesizing,
        :completed,
        :failed,
        :cancelled
      ],
      default: :pending

    field :progress, :map,
      default: %{
        current_phase: :init,
        completion_pct: 0,
        agents_active: [],
        agents_completed: [],
        artifacts_collected: 0
      }

    field :mcp_context, :map, default: %{}
    field :agents_used, {:array, :string}, default: []
    field :error_message, :string
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :duration_ms, :integer
    field :metadata, :map, default: %{}

    # Associations
    has_many :ir_results, Prismatic.Investigations.IRResult, foreign_key: :run_id
    has_one :epistemic_report, Prismatic.Investigations.EpistemicReport, foreign_key: :run_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for an EpistemicRun.

  ## Validations

  - `case_id` - required, must reference existing case
  - `status` - optional, defaults to :pending
  - `agents_used` - optional, list of agent identifiers
  - `error_message` - optional, max 2000 characters

  ## Examples

      iex> EpistemicRun.changeset(%EpistemicRun{}, %{case_id: case_id})
      %Ecto.Changeset{valid?: true}

      iex> EpistemicRun.changeset(%EpistemicRun{}, %{})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, [
      :case_id,
      :status,
      :progress,
      :mcp_context,
      :agents_used,
      :error_message,
      :started_at,
      :completed_at,
      :duration_ms,
      :metadata
    ])
    |> validate_required([:case_id])
    |> validate_length(:error_message, max: 2000)
    |> validate_progress_structure()
    |> foreign_key_constraint(:case_id)
  end

  @doc """
  Start the run - transition to :initializing and set started_at.

  ## Examples

      iex> EpistemicRun.start(run)
      %Ecto.Changeset{valid?: true}
  """
  @spec start(t()) :: Ecto.Changeset.t()
  def start(run) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    run
    |> change(
      status: :initializing,
      started_at: now,
      updated_at: now
    )
  end

  @doc """
  Update run progress with phase and completion percentage.

  ## Examples

      iex> EpistemicRun.update_progress(run, :collecting, 50)
      %Ecto.Changeset{valid?: true}

      iex> EpistemicRun.update_progress(run, :collecting, 50, %{agents_active: ["osint-1"]})
      %Ecto.Changeset{valid?: true}
  """
  @spec update_progress(t(), phase(), integer(), map()) :: Ecto.Changeset.t()
  def update_progress(run, phase, completion_pct, extra_progress \\ %{}) do
    status = phase_to_status(phase)

    # Extract started_at from extra_progress if provided (top-level field)
    {started_at, progress_data} = Map.pop(extra_progress, :started_at)

    updated_progress =
      run.progress
      |> Map.put(:current_phase, phase)
      |> Map.put(:completion_pct, completion_pct)
      |> Map.merge(progress_data)

    changeset_attrs =
      %{
        status: status,
        progress: updated_progress,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
      |> maybe_put_started_at(started_at)

    change(run, changeset_attrs)
  end

  defp maybe_put_started_at(attrs, nil), do: attrs
  defp maybe_put_started_at(attrs, started_at), do: Map.put(attrs, :started_at, started_at)

  @doc """
  Complete the run successfully.

  ## Examples

      iex> EpistemicRun.complete(run)
      %Ecto.Changeset{valid?: true}
  """
  @spec complete(t()) :: Ecto.Changeset.t()
  def complete(run) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration = if run.started_at, do: calculate_duration(run.started_at, now), else: nil

    updated_progress =
      Map.merge(run.progress, %{
        current_phase: :complete,
        completion_pct: 100
      })

    run
    |> change(
      status: :completed,
      progress: updated_progress,
      completed_at: now,
      duration_ms: duration,
      updated_at: now
    )
  end

  @doc """
  Fail the run with error message.

  ## Examples

      iex> EpistemicRun.fail(run, "Agent timeout after 300s")
      %Ecto.Changeset{valid?: true}
  """
  @spec fail(t(), String.t()) :: Ecto.Changeset.t()
  def fail(run, error_message) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration = if run.started_at, do: calculate_duration(run.started_at, now), else: nil

    run
    |> change(
      status: :failed,
      error_message: error_message,
      completed_at: now,
      duration_ms: duration,
      updated_at: now
    )
  end

  @doc """
  Cancel the run.

  ## Examples

      iex> EpistemicRun.cancel(run)
      %Ecto.Changeset{valid?: true}
  """
  @spec cancel(t()) :: Ecto.Changeset.t()
  def cancel(run) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration = if run.started_at, do: calculate_duration(run.started_at, now), else: nil

    run
    |> change(
      status: :cancelled,
      completed_at: now,
      duration_ms: duration,
      updated_at: now
    )
  end

  @doc """
  Add MCP coordination context.

  ## Examples

      iex> EpistemicRun.set_mcp_context(run, %{blackboard_key: "run-123", society_id: "osint-society"})
      %Ecto.Changeset{valid?: true}
  """
  @spec set_mcp_context(t(), map()) :: Ecto.Changeset.t()
  def set_mcp_context(run, mcp_context) do
    run
    |> change(
      mcp_context: mcp_context,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
  end

  @doc """
  Add agent to agents_used list.

  ## Examples

      iex> EpistemicRun.add_agent(run, "osint-engines-specialist")
      %Ecto.Changeset{valid?: true}
  """
  @spec add_agent(t(), String.t()) :: Ecto.Changeset.t()
  def add_agent(run, agent_id) do
    agents = Enum.uniq([agent_id | run.agents_used])

    run
    |> change(agents_used: agents, updated_at: DateTime.utc_now() |> DateTime.truncate(:second))
  end

  # Private Functions

  @spec validate_progress_structure(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_progress_structure(changeset) do
    case get_field(changeset, :progress) do
      nil ->
        changeset

      progress when is_map(progress) ->
        if Map.has_key?(progress, :completion_pct) do
          validate_number(changeset, :progress,
            greater_than_or_equal_to: 0,
            less_than_or_equal_to: 100,
            message: "completion_pct must be between 0 and 100"
          )
        else
          changeset
        end

      _ ->
        add_error(changeset, :progress, "must be a map")
    end
  end

  @spec phase_to_status(phase()) :: status()
  defp phase_to_status(:init), do: :initializing
  defp phase_to_status(:agent_selection), do: :initializing
  defp phase_to_status(:osint_collection), do: :collecting
  defp phase_to_status(:ir_analysis), do: :analyzing
  defp phase_to_status(:quality_validation), do: :validating
  defp phase_to_status(:report_synthesis), do: :synthesizing
  defp phase_to_status(:completion), do: :completed
  defp phase_to_status(:cleanup), do: :completed
  defp phase_to_status(:complete), do: :completed

  @spec calculate_duration(DateTime.t(), DateTime.t()) :: integer()
  defp calculate_duration(started_at, ended_at) do
    DateTime.diff(ended_at, started_at, :millisecond)
  end
end
