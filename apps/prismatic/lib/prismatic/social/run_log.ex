defmodule Prismatic.Social.RunLog do
  @moduledoc """
  Audit log for all persona actions and operations.

  Tracks every action performed by or on behalf of a persona, providing
  complete audit trail with inputs, outputs, timing, and error information.

  ## Fields

  - `id` - UUID primary key
  - `persona_id` - Reference to persona (optional for system-wide logs)
  - `action` - Action type identifier
  - `input` - Input parameters for the action
  - `output` - Result/output of the action
  - `duration_ms` - Execution duration in milliseconds
  - `status` - Execution status (:success, :error, :warning)
  - `error` - Error message if status is :error
  - `metadata` - Additional extensible metadata
  - `timestamp` - When the action occurred

  ## Action Types

  - `"post_created"` - New post drafted
  - `"post_scheduled"` - Post scheduled for publishing
  - `"post_published"` - Post successfully published
  - `"post_failed"` - Post publishing failed
  - `"trait_updated"` - Persona trait modified
  - `"modality_updated"` - Persona modality modified
  - `"channel_connected"` - Social media channel connected
  - `"channel_disconnected"` - Social media channel disconnected
  - `"metrics_updated"` - Post metrics refreshed

  ## Examples

      # Successful post publishing
      %RunLog{
        persona_id: persona_uuid,
        action: "post_published",
        input: %{"post_id" => post_uuid, "channel" => "twitter"},
        output: %{"platform_post_id" => "1234567890"},
        duration_ms: 543,
        status: :success,
        timestamp: ~U[2025-10-09 10:30:00Z]
      }

      # Failed operation
      %RunLog{
        persona_id: persona_uuid,
        action: "post_failed",
        input: %{"post_id" => post_uuid},
        output: %{},
        duration_ms: 1205,
        status: :error,
        error: "Rate limit exceeded",
        timestamp: ~U[2025-10-09 10:31:00Z]
      }

      # Trait modification
      %RunLog{
        persona_id: persona_uuid,
        action: "trait_updated",
        input: %{"trait" => "creativity", "old_value" => 0.7},
        output: %{"new_value" => 0.8},
        duration_ms: 12,
        status: :success,
        timestamp: ~U[2025-10-09 10:32:00Z]
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Social.Persona

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type status :: :success | :error | :warning

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          persona_id: Ecto.UUID.t() | nil,
          persona: Persona.t() | Ecto.Association.NotLoaded.t() | nil,
          action: String.t(),
          input: map(),
          output: map(),
          duration_ms: integer() | nil,
          status: status(),
          error: String.t() | nil,
          metadata: map(),
          timestamp: DateTime.t(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "run_logs" do
    belongs_to :persona, Persona

    field :action, :string
    field :input, :map, default: %{}
    field :output, :map, default: %{}
    field :duration_ms, :integer
    field :status, Ecto.Enum, values: [:success, :error, :warning], default: :success
    field :error, :string
    field :metadata, :map, default: %{}
    field :timestamp, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a new run log entry.

  ## Required fields

  - `action` - Must be non-empty string
  - `timestamp` - When the action occurred

  ## Optional fields

  - `persona_id` - Optional persona reference
  - `input` - Default: `%{}`
  - `output` - Default: `%{}`
  - `duration_ms` - Execution duration
  - `status` - Default: `:success`
  - `error` - Error message
  - `metadata` - Default: `%{}`

  ## Validations

  - `action` - Required, non-empty
  - `timestamp` - Required
  - `status` - Must be valid enum value
  - `duration_ms` - Must be non-negative if present

  ## Examples

      iex> changeset(%RunLog{}, %{action: "post_published", timestamp: DateTime.utc_now() |> DateTime.truncate(:second)})
      #Ecto.Changeset<valid>

      iex> changeset(%RunLog{}, %{action: ""})
      #Ecto.Changeset<errors: [action: {"can't be blank", ...}]>
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(log, attrs) do
    log
    |> cast(attrs, [
      :persona_id,
      :action,
      :input,
      :output,
      :duration_ms,
      :status,
      :error,
      :metadata,
      :timestamp
    ])
    |> validate_required([:action, :timestamp])
    |> validate_duration()
    |> foreign_key_constraint(:persona_id)
  end

  @doc """
  Creates a creation changeset for a new log entry.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    attrs_with_timestamp =
      Map.put_new(attrs, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    %__MODULE__{}
    |> changeset(attrs_with_timestamp)
  end

  @doc """
  Creates a success log entry.

  ## Examples

      iex> log_success("post_published", %{post_id: uuid}, %{platform_post_id: "123"})
      #Ecto.Changeset<valid>
  """
  @spec log_success(String.t(), map(), map(), keyword()) :: Ecto.Changeset.t()
  def log_success(action, input, output, opts \\ []) do
    attrs = %{
      action: action,
      input: input,
      output: output,
      status: :success,
      persona_id: Keyword.get(opts, :persona_id),
      duration_ms: Keyword.get(opts, :duration_ms),
      metadata: Keyword.get(opts, :metadata, %{}),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    }

    create_changeset(attrs)
  end

  @doc """
  Creates an error log entry.

  ## Examples

      iex> log_error("post_failed", %{post_id: uuid}, "Rate limit exceeded")
      #Ecto.Changeset<valid>
  """
  @spec log_error(String.t(), map(), String.t(), keyword()) :: Ecto.Changeset.t()
  def log_error(action, input, error_message, opts \\ []) do
    attrs = %{
      action: action,
      input: input,
      output: %{},
      status: :error,
      error: error_message,
      persona_id: Keyword.get(opts, :persona_id),
      duration_ms: Keyword.get(opts, :duration_ms),
      metadata: Keyword.get(opts, :metadata, %{}),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    }

    create_changeset(attrs)
  end

  @doc """
  Creates a warning log entry.

  ## Examples

      iex> log_warning("post_published", %{post_id: uuid}, "Slow response time")
      #Ecto.Changeset<valid>
  """
  @spec log_warning(String.t(), map(), String.t(), keyword()) :: Ecto.Changeset.t()
  def log_warning(action, input, warning_message, opts \\ []) do
    attrs = %{
      action: action,
      input: input,
      output: Keyword.get(opts, :output, %{}),
      status: :warning,
      error: warning_message,
      persona_id: Keyword.get(opts, :persona_id),
      duration_ms: Keyword.get(opts, :duration_ms),
      metadata: Keyword.get(opts, :metadata, %{}),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    }

    create_changeset(attrs)
  end

  defp validate_duration(changeset) do
    case get_change(changeset, :duration_ms) do
      nil ->
        changeset

      duration when is_integer(duration) and duration >= 0 ->
        changeset

      _ ->
        add_error(changeset, :duration_ms, "must be a non-negative integer")
    end
  end

  @doc """
  Returns list of common action types.

  ## Examples

      iex> Prismatic.Social.RunLog.action_types()
      ["post_created", "post_scheduled", "post_published", ...]
  """
  @spec action_types() :: [String.t()]
  def action_types do
    [
      "post_created",
      "post_scheduled",
      "post_published",
      "post_failed",
      "post_deleted",
      "trait_updated",
      "modality_updated",
      "channel_connected",
      "channel_disconnected",
      "channel_rate_limited",
      "metrics_updated",
      "persona_created",
      "persona_updated",
      "persona_deleted"
    ]
  end
end
