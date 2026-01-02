defmodule PrismaticClaude.AutoHealing.Schema.HealingAttempt do
  @moduledoc """
  Ecto schema for healing_attempts table.

  Tracks healing execution attempts for the Auto-Healing Engine (STEROID 6).
  Each record represents a single healing execution with full context,
  actions taken, and results.

  ## Fields

  - `id` - UUID primary key (auto-generated)
  - `correlation_id` - String for distributed tracing, links related healing attempts
  - `component` - Component being healed (:database, :ets, :redis, :mcp_server, etc.)
  - `issue` - Description of the issue being addressed
  - `protocol` - Recovery protocol used (:restart, :reconnect, :cleanup, etc.)
  - `status` - Healing outcome (:success, :partial_success, :failed, :skipped)
  - `started_at` - When healing started (UTC datetime with microseconds)
  - `completed_at` - When healing completed (UTC datetime with microseconds)
  - `duration_ms` - Healing duration in milliseconds
  - `attempts` - Number of retry attempts made
  - `actions_taken` - JSONB array of actions performed during healing
  - `error_message` - Error details when healing fails
  - `metadata` - Additional metadata (JSONB)
  - `inserted_at` - Record creation timestamp
  - `updated_at` - Record update timestamp

  ## Associations

  None - self-contained record.

  ## Examples

      # Create healing attempt record
      %HealingAttempt{}
      |> HealingAttempt.changeset(%{
        correlation_id: "corr_123",
        component: "database",
        issue: "Connection pool exhausted",
        protocol: "restart",
        status: "success",
        started_at: ~U[2025-11-23 23:00:00.000000Z],
        completed_at: ~U[2025-11-23 23:00:05.123456Z],
        duration_ms: 5123,
        attempts: 1,
        actions_taken: [
          %{action: "connection_pool_drain", result: "success"},
          %{action: "connection_pool_restart", result: "success"}
        ],
        metadata: %{pool_size: 10, active_connections: 0}
      })
      |> Repo.insert()

      # Query by correlation ID
      Repo.all(from(h in HealingAttempt, where: h.correlation_id == ^correlation_id))

      # Query recent failures
      Repo.all(
        from h in HealingAttempt,
        where: h.status == "failed" and h.started_at > ago(24, "hour"),
        order_by: [desc: h.started_at]
      )

  ## Database Schema

  Table: `healing_attempts`
  Indexes:
  - `healing_attempts_component_index` - Component queries
  - `healing_attempts_status_index` - Status filtering
  - `healing_attempts_started_at_index` - Time-based queries
  - `healing_attempts_component_started_at_index` - Composite queries
  - `healing_attempts_correlation_id_index` - Correlation tracing
  - `healing_attempts_correlation_id_started_at_index` - Composite tracing
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type status :: :success | :partial_success | :failed | :skipped
  @type component ::
          :database
          | :ets
          | :redis
          | :mcp_server
          | :blackboard
          | :oban
          | :phoenix
          | :finch
          | :telemetry
          | String.t()
  @type protocol ::
          :restart
          | :reconnect
          | :cleanup
          | :reset
          | :reload
          | :auto_detect
          | String.t()

  @type action :: %{
          action: String.t(),
          result: String.t(),
          details: map() | nil,
          timestamp: DateTime.t() | nil
        }

  @type t :: %__MODULE__{
          id: binary(),
          correlation_id: String.t() | nil,
          component: String.t(),
          issue: String.t() | nil,
          protocol: String.t(),
          status: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          attempts: integer(),
          actions_taken: [action()],
          error_message: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "healing_attempts" do
    field :correlation_id, :string
    field :component, :string
    field :issue, :string
    field :protocol, :string
    field :status, :string
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_ms, :integer
    field :attempts, :integer, default: 1
    field :actions_taken, {:array, :map}, default: []
    field :error_message, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a healing attempt.

  ## Required Fields
  - `:component` - Component being healed
  - `:protocol` - Recovery protocol
  - `:status` - Healing outcome
  - `:started_at` - Start timestamp

  ## Optional Fields
  - `:correlation_id` - For distributed tracing
  - `:issue` - Issue description
  - `:completed_at` - Completion timestamp
  - `:duration_ms` - Duration in milliseconds
  - `:attempts` - Retry attempts (default: 1)
  - `:actions_taken` - Actions performed (default: [])
  - `:error_message` - Error details for failures
  - `:metadata` - Additional metadata (default: %{})

  ## Validations
  - Component: required, max 255 chars
  - Protocol: required, max 255 chars
  - Status: required, one of [:success, :partial_success, :failed, :skipped]
  - Started at: required
  - Attempts: >= 0
  - Duration: >= 0 (if provided)
  - Actions taken: must be valid JSON array
  - Error message: max 10,000 chars
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.changeset(arg_1, %{})
    result

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.changeset(arg_2, %{})
    result

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.changeset(arg_3, %{})
    result
  """
  def changeset(healing_attempt, attrs) do
    healing_attempt
    |> cast(attrs, [
      :correlation_id,
      :component,
      :issue,
      :protocol,
      :status,
      :started_at,
      :completed_at,
      :duration_ms,
      :attempts,
      :actions_taken,
      :error_message,
      :metadata
    ])
    |> validate_required([:component, :protocol, :status, :started_at])
    |> validate_length(:component, max: 255)
    |> validate_length(:protocol, max: 255)
    |> validate_length(:correlation_id, max: 255)
    |> validate_length(:error_message, max: 10_000)
    |> validate_inclusion(:status, ["success", "partial_success", "failed", "skipped"])
    |> validate_number(:attempts, greater_than_or_equal_to: 0)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> validate_actions_taken()
    |> maybe_calculate_duration()
    |> validate_completed_after_started()
  end

  @doc """
  Changeset for quick creation from healing engine internal format.

  Accepts the healing attempt map structure used internally by the healing engine
  and converts it to a database-ready changeset.

  ## Example

      healing_attempt = %{
        id: "heal_123_1700000000",
        correlation_id: "corr_123",
        component: :database,
        issue: "Connection pool exhausted",
        protocol: "restart",
        status: :success,
        started_at: ~U[2025-11-23 23:00:00.000000Z],
        completed_at: ~U[2025-11-23 23:00:05.123456Z],
        duration_ms: 5123,
        attempts: 1,
        actions_taken: ["connection_pool_drain", "connection_pool_restart"],
        metadata: %{pool_size: 10}
      }

      %HealingAttempt{} |> HealingAttempt.from_healing_engine(healing_attempt)
  """
  @spec from_healing_engine(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Creates from healing engine given healing attempt and given attrs.

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.from_healing_engine(arg_1, %{})
    created_value

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.from_healing_engine(arg_2, %{})
    created_value

    iex> PrismaticClaude.AutoHealing.Schema.HealingAttempt.from_healing_engine(arg_3, %{})
    created_value
  """
  def from_healing_engine(healing_attempt, attrs) do
    # Convert atoms to strings
    normalized_attrs =
      attrs
      |> normalize_component()
      |> normalize_protocol()
      |> normalize_status()
      |> normalize_actions_taken()

    changeset(healing_attempt, normalized_attrs)
  end

  # Private Helpers

  defp validate_actions_taken(changeset) do
    case get_field(changeset, :actions_taken) do
      nil ->
        changeset

      actions when is_list(actions) ->
        if Enum.all?(actions, &valid_action?/1) do
          changeset
        else
          add_error(
            changeset,
            :actions_taken,
            "must be a list of maps with :action and :result keys"
          )
        end

      _ ->
        add_error(changeset, :actions_taken, "must be a list of action maps")
    end
  end

  defp valid_action?(%{action: action, result: result})
       when is_binary(action) and is_binary(result),
       do: true

  defp valid_action?(%{"action" => action, "result" => result})
       when is_binary(action) and is_binary(result),
       do: true

  defp valid_action?(_), do: false

  defp maybe_calculate_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)
    current_duration = get_field(changeset, :duration_ms)

    case {started_at, completed_at, current_duration} do
      {%DateTime{} = start, %DateTime{} = finish, nil} ->
        duration = DateTime.diff(finish, start, :millisecond)
        put_change(changeset, :duration_ms, duration)

      _ ->
        changeset
    end
  end

  defp validate_completed_after_started(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    case {started_at, completed_at} do
      {%DateTime{} = start, %DateTime{} = finish} ->
        if DateTime.compare(finish, start) == :lt do
          add_error(changeset, :completed_at, "must be after started_at")
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp normalize_component(attrs) do
    case Map.get(attrs, :component) do
      atom when is_atom(atom) and not is_nil(atom) ->
        Map.put(attrs, :component, to_string(atom))

      _ ->
        attrs
    end
  end

  defp normalize_protocol(attrs) do
    case Map.get(attrs, :protocol) do
      atom when is_atom(atom) and not is_nil(atom) ->
        Map.put(attrs, :protocol, to_string(atom))

      _ ->
        attrs
    end
  end

  defp normalize_status(attrs) do
    case Map.get(attrs, :status) do
      atom when is_atom(atom) and not is_nil(atom) ->
        Map.put(attrs, :status, to_string(atom))

      _ ->
        attrs
    end
  end

  defp normalize_actions_taken(attrs) do
    case Map.get(attrs, :actions_taken) do
      actions when is_list(actions) ->
        normalized_actions =
          Enum.map(actions, fn
            action when is_binary(action) ->
              %{action: action, result: "completed", timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

            action when is_map(action) ->
              action

            _ ->
              nil
          end)
          |> Enum.reject(&is_nil/1)

        Map.put(attrs, :actions_taken, normalized_actions)

      _ ->
        attrs
    end
  end
end
