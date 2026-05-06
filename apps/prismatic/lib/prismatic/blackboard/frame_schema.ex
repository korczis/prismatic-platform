defmodule Prismatic.Blackboard.FrameSchema do
  @moduledoc """
  Ecto schema for blackboard frames persisted to PostgreSQL.

  Frames are the core data structures of the blackboard multi-agent coordination
  system. Each frame represents a discrete piece of knowledge, hypothesis, goal,
  plan, or result that agents can read, write, and react to.

  ## Frame Types

  - `:hypothesis` - A proposed explanation or prediction (confidence-scored)
  - `:data` - Raw data or observations
  - `:goal` - A target state or objective
  - `:plan` - A sequence of actions to achieve a goal
  - `:result` - The outcome of executing a plan
  - `:event` - A notification of something that occurred
  - `:task` - A unit of work to be performed
  - `:trigger_event` - An event that triggers agent reactions

  ## Usage

      # Create a new frame
      changeset = FrameSchema.changeset(%FrameSchema{}, %{
        id: "hyp-001",
        frame_type: "hypothesis",
        content: %{description: "User is interested in X", confidence: 0.85},
        metadata: %{created_by: "agent-alpha"},
        source: "inference_engine"
      })

      # Insert into database
      Prismatic.Repo.insert(changeset, on_conflict: :replace_all, conflict_target: :id)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  @timestamps_opts [type: :utc_datetime_usec]

  @valid_frame_types [
    "hypothesis",
    "data",
    "goal",
    "plan",
    "result",
    "event",
    "task",
    "trigger_event"
  ]

  schema "blackboard_frames" do
    field :frame_type, :string
    field :content, :map
    field :metadata, :map, default: %{}
    field :annotations, {:array, :map}, default: []
    field :source, :string

    timestamps()
  end

  @type t :: %__MODULE__{
          id: String.t(),
          frame_type: String.t(),
          content: map(),
          metadata: map(),
          annotations: [map()],
          source: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Creates a changeset for a blackboard frame.

  ## Parameters

  - `frame` - Existing frame struct or new empty struct
  - `attrs` - Map of attributes to set

  ## Required Fields

  - `:id` - Unique identifier for the frame
  - `:frame_type` - Type of frame (see module docs for valid types)
  - `:content` - Map containing the frame's data

  ## Optional Fields

  - `:metadata` - Additional metadata (default: empty map)
  - `:annotations` - List of annotation maps (default: empty list)
  - `:source` - Source system or agent that created the frame
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(frame, attrs) do
    frame
    |> cast(attrs, [:id, :frame_type, :content, :metadata, :annotations, :source])
    |> validate_required([:id, :frame_type, :content])
    |> validate_inclusion(:frame_type, @valid_frame_types,
      message: "must be one of: #{Enum.join(@valid_frame_types, ", ")}"
    )
    |> validate_length(:id, max: 255)
    |> validate_length(:source, max: 255)
  end

  @doc """
  Returns the list of valid frame types.
  """
  @spec valid_frame_types() :: [String.t()]
  def valid_frame_types, do: @valid_frame_types

  @doc """
  Converts a frame schema to a map format expected by the blackboard system.
  """
  @spec to_frame_map(t()) :: map()
  def to_frame_map(%__MODULE__{} = frame) do
    %{
      id: frame.id,
      type: String.to_existing_atom(frame.frame_type),
      content: frame.content,
      metadata: frame.metadata || %{},
      annotations: frame.annotations || [],
      source: frame.source,
      created_at: frame.inserted_at,
      updated_at: frame.updated_at
    }
  end

  @doc """
  Converts a blackboard frame map to schema attributes.
  """
  @spec from_frame_map(map()) :: map()
  def from_frame_map(frame_map) when is_map(frame_map) do
    %{
      id: fetch_attr(frame_map, :id, nil),
      frame_type: frame_type_to_string(fetch_attr(frame_map, :type, nil)),
      content: fetch_attr(frame_map, :content, %{}),
      metadata: fetch_attr(frame_map, :metadata, %{}),
      annotations: fetch_attr(frame_map, :annotations, []),
      source: fetch_attr(frame_map, :source, nil)
    }
  end

  defp fetch_attr(map, key, default) when is_atom(key) do
    case Map.get(map, key) do
      nil -> Map.get(map, Atom.to_string(key), default)
      value -> value
    end
  end

  defp frame_type_to_string(type) when is_atom(type), do: Atom.to_string(type)
  defp frame_type_to_string(type) when is_binary(type), do: type
  defp frame_type_to_string(_), do: nil
end
