defmodule Prismatic.Blackboard.Frame do
  @moduledoc """
  BlackboardFrame v1 contract.

  Provides standardized frame structure for the blackboard pattern,
  enabling knowledge representation and collaborative problem-solving
  across multiple agents and subsystems.

  ## Blackboard Pattern

  The blackboard pattern is a knowledge-based AI technique where:
  - Multiple independent agents contribute partial solutions
  - A shared "blackboard" stores intermediate results (frames)
  - Each frame represents a hypothesis, analysis, or decision
  - Agents read from and write to the blackboard asynchronously

  ## Frame Structure

  - `id` - Unique frame identifier (UUID)
  - `type` - Frame type from whitelisted set (e.g., :user_input, :analysis)
  - `level` - Processing level (:raw, :features, :analysis, :decisions)
  - `slots` - Map containing frame-specific data (flexible schema)
  - `tags` - List of atom tags for categorization and filtering
  - `meta` - Metadata (created_at, version, source, provenance)

  ## Frame Types (Whitelisted)

  - `:user_input` - Raw user input or query
  - `:text_analysis` - Text processing results
  - `:weather_response` - Weather data
  - `:sensor_data` - Sensor readings
  - `:nlp_analysis` - Natural language processing results
  - `:entity_extraction` - Extracted entities
  - `:intent_classification` - Classified user intent
  - `:api_response` - External API responses
  - `:database_query` - Database query results
  - `:system_event` - System-level events
  - `:error_frame` - Error information

  ## Frame Levels

  - `:raw` - Raw, unprocessed data
  - `:features` - Extracted features or attributes
  - `:analysis` - Analysis and interpretation
  - `:decisions` - Final decisions or conclusions

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:user_input, :raw, %{text: "What's the weather?"})
      iex> frame.type
      :user_input
      iex> frame.level
      :raw
      iex> frame.slots.text
      "What's the weather?"

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:nlp_analysis, :analysis, %{intent: "weather_query", confidence: 0.95}, [:weather, :query])
      iex> frame.tags
      [:weather, :query]
      iex> frame.slots.confidence
      0.95

  ## Provenance Tracking

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:analysis, :features, %{}, [], %{
      ...>   session_id: "sess-123",
      ...>   user_agent: "Mozilla/5.0",
      ...>   ip_address: "192.168.1.1"
      ...> })
      iex> frame.meta.provenance.session_id
      "sess-123"

  """

  @type frame_id :: String.t()
  @type frame_type ::
          :user_input
          | :text_analysis
          | :weather_response
          | :sensor_data
          | :nlp_analysis
          | :entity_extraction
          | :intent_classification
          | :api_response
          | :database_query
          | :system_event
          | :error_frame

  @type frame_level :: :raw | :features | :analysis | :decisions
  @type slots :: map()
  @type tags :: [atom()]
  @type provenance :: %{
          optional(:session_id) => String.t(),
          optional(:user_agent) => String.t(),
          optional(:ip_address) => String.t(),
          optional(:agent_id) => String.t(),
          optional(:parent_frame_id) => String.t()
        }

  @type frame_meta :: %{
          created_at: DateTime.t(),
          version: pos_integer(),
          source: String.t(),
          provenance: provenance()
        }

  @type t :: %__MODULE__{
          id: frame_id(),
          type: frame_type(),
          level: frame_level(),
          slots: slots(),
          tags: tags(),
          meta: frame_meta()
        }

  @enforce_keys [:id, :type, :level, :slots, :tags, :meta]
  defstruct [:id, :type, :level, :slots, :tags, :meta]

  # Whitelisted frame types
  @valid_frame_types [
    :user_input,
    :text_analysis,
    :weather_response,
    :sensor_data,
    :nlp_analysis,
    :entity_extraction,
    :intent_classification,
    :api_response,
    :database_query,
    :system_event,
    :error_frame
  ]

  # Whitelisted frame levels
  @valid_frame_levels [:raw, :features, :analysis, :decisions]

  @doc """
  Returns list of valid frame types.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> :user_input in Frame.valid_frame_types()
      true

  """
  @spec valid_frame_types() :: [frame_type()]
  def valid_frame_types, do: @valid_frame_types

  @doc """
  Returns list of valid frame levels.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> :raw in Frame.valid_frame_levels()
      true

  """
  @spec valid_frame_levels() :: [frame_level()]
  def valid_frame_levels, do: @valid_frame_levels

  @doc """
  Creates a new BlackboardFrame.

  ## Parameters

  - `type` - Frame type (must be in whitelisted types)
  - `level` - Processing level
  - `slots` - Frame-specific data map
  - `tags` - Optional list of atom tags (default: [])
  - `provenance` - Optional provenance tracking map (default: %{})

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:user_input, :raw, %{text: "Hello"})
      iex> frame.type
      :user_input
      iex> is_binary(frame.id)
      true

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:nlp_analysis, :analysis, %{intent: "greeting"}, [:greeting, :user])
      iex> frame.tags
      [:greeting, :user]

  """
  @spec new(frame_type(), frame_level(), slots(), tags(), provenance()) :: t()
  def new(type, level, slots, tags \\ [], provenance \\ %{})
      when type in @valid_frame_types and level in @valid_frame_levels and
             is_map(slots) and is_list(tags) and is_map(provenance) do
    frame = %__MODULE__{
      id: Ecto.UUID.generate(),
      type: type,
      level: level,
      slots: slots,
      tags: tags,
      meta: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        version: 1,
        source: "api",
        provenance: provenance
      }
    }

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :blackboard, :frame, :created],
      %{count: 1},
      %{
        type: type,
        level: level,
        tags_count: length(tags),
        slots_count: map_size(slots)
      }
    )

    frame
  end

  @doc """
  Creates a new frame from CLI source.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.from_cli(:system_event, :raw, %{event: "startup"})
      iex> frame.meta.source
      "cli"

  """
  @spec from_cli(frame_type(), frame_level(), slots(), tags(), provenance()) :: t()
  def from_cli(type, level, slots, tags \\ [], provenance \\ %{}) do
    frame = new(type, level, slots, tags, provenance)
    %{frame | meta: Map.put(frame.meta, :source, "cli")}
  end

  @doc """
  Creates a new frame with specific source attribution.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.with_source(:analysis, :features, %{}, [], "llm_agent", %{})
      iex> frame.meta.source
      "llm_agent"

  """
  @spec with_source(
          frame_type(),
          frame_level(),
          slots(),
          tags(),
          String.t(),
          provenance()
        ) :: t()
  def with_source(type, level, slots, tags, source, provenance)
      when is_binary(source) do
    frame = new(type, level, slots, tags, provenance)
    %{frame | meta: Map.put(frame.meta, :source, source)}
  end

  @doc """
  Validates a BlackboardFrame struct.

  Returns `true` if valid, `false` otherwise.

  ## Validation Rules

  - `id` must be a non-empty string
  - `type` must be in whitelisted types
  - `level` must be in whitelisted levels
  - `slots` must be a map
  - `tags` must be a list of atoms
  - `meta` must contain required fields

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:user_input, :raw, %{text: "test"})
      iex> Frame.valid?(frame)
      true

      iex> alias Prismatic.Blackboard.Frame
      iex> invalid = %Frame{
      ...>   id: "",
      ...>   type: :invalid_type,
      ...>   level: :raw,
      ...>   slots: %{},
      ...>   tags: [],
      ...>   meta: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second), version: 1, source: "test", provenance: %{}}
      ...> }
      iex> Frame.valid?(invalid)
      false

  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = frame) do
    valid_id?(frame) and valid_type_and_level?(frame) and
      valid_slots_and_tags?(frame) and valid_meta?(frame)
  end

  def valid?(_), do: false

  defp valid_id?(frame), do: is_binary(frame.id) and frame.id != ""

  defp valid_type_and_level?(frame),
    do: frame.type in @valid_frame_types and frame.level in @valid_frame_levels

  defp valid_slots_and_tags?(frame) do
    is_map(frame.slots) and is_list(frame.tags) and Enum.all?(frame.tags, &is_atom/1)
  end

  defp valid_meta?(frame) do
    is_map(frame.meta) and
      Map.has_key?(frame.meta, :created_at) and
      Map.has_key?(frame.meta, :version) and
      Map.has_key?(frame.meta, :source)
  end

  @doc """
  Adds tags to an existing frame.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:analysis, :features, %{})
      iex> frame = Frame.add_tags(frame, [:important, :urgent])
      iex> :important in frame.tags
      true

  """
  @spec add_tags(t(), tags()) :: t()
  def add_tags(%__MODULE__{} = frame, new_tags) when is_list(new_tags) do
    updated_tags = Enum.uniq(frame.tags ++ new_tags)
    %{frame | tags: updated_tags}
  end

  @doc """
  Updates slots in a frame (merges with existing slots).

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:analysis, :features, %{score: 0.8})
      iex> frame = Frame.update_slots(frame, %{confidence: 0.95})
      iex> frame.slots.score
      0.8
      iex> frame.slots.confidence
      0.95

  """
  @spec update_slots(t(), slots()) :: t()
  def update_slots(%__MODULE__{} = frame, new_slots) when is_map(new_slots) do
    updated_slots = Map.merge(frame.slots, new_slots)
    %{frame | slots: updated_slots}
  end

  @doc """
  Gets slot value by key.

  Returns `{:ok, value}` if key exists, `{:error, :not_found}` otherwise.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:analysis, :features, %{score: 0.8})
      iex> Frame.get_slot(frame, :score)
      {:ok, 0.8}

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:analysis, :features, %{})
      iex> Frame.get_slot(frame, :missing)
      {:error, :not_found}

  """
  @spec get_slot(t(), atom()) :: {:ok, term()} | {:error, :not_found}
  def get_slot(%__MODULE__{} = frame, key) when is_atom(key) do
    case Map.fetch(frame.slots, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Filters frames by tags.

  Returns frames that contain ALL specified tags.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame1 = Frame.new(:analysis, :features, %{}, [:weather, :urgent])
      iex> frame2 = Frame.new(:analysis, :features, %{}, [:weather])
      iex> frame3 = Frame.new(:analysis, :features, %{}, [:urgent])
      iex> frames = [frame1, frame2, frame3]
      iex> filtered = Frame.filter_by_tags(frames, [:weather])
      iex> length(filtered)
      2

  """
  @spec filter_by_tags([t()], tags()) :: [t()]
  def filter_by_tags(frames, required_tags) when is_list(frames) and is_list(required_tags) do
    Enum.filter(frames, fn frame ->
      Enum.all?(required_tags, fn tag -> tag in frame.tags end)
    end)
  end

  @doc """
  Filters frames by type.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame1 = Frame.new(:user_input, :raw, %{})
      iex> frame2 = Frame.new(:analysis, :features, %{})
      iex> frames = [frame1, frame2]
      iex> filtered = Frame.filter_by_type(frames, :user_input)
      iex> length(filtered)
      1

  """
  @spec filter_by_type([t()], frame_type()) :: [t()]
  def filter_by_type(frames, type) when is_list(frames) and type in @valid_frame_types do
    Enum.filter(frames, fn frame -> frame.type == type end)
  end

  @doc """
  Filters frames by level.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame1 = Frame.new(:analysis, :raw, %{})
      iex> frame2 = Frame.new(:analysis, :features, %{})
      iex> frames = [frame1, frame2]
      iex> filtered = Frame.filter_by_level(frames, :features)
      iex> length(filtered)
      1

  """
  @spec filter_by_level([t()], frame_level()) :: [t()]
  def filter_by_level(frames, level) when is_list(frames) and level in @valid_frame_levels do
    Enum.filter(frames, fn frame -> frame.level == level end)
  end

  @doc """
  Converts a BlackboardFrame to a map suitable for JSON encoding.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> frame = Frame.new(:user_input, :raw, %{text: "hello"})
      iex> map = Frame.to_map(frame)
      iex> is_map(map)
      true
      iex> map.type
      :user_input
      iex> is_binary(map.meta.created_at)
      true

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = frame) do
    %{
      id: frame.id,
      type: frame.type,
      level: frame.level,
      slots: frame.slots,
      tags: frame.tags,
      meta: %{
        created_at: DateTime.to_iso8601(frame.meta.created_at),
        version: frame.meta.version,
        source: frame.meta.source,
        provenance: frame.meta.provenance
      }
    }
  end

  @doc """
  Creates a BlackboardFrame from a map.

  Returns `{:ok, frame}` if successful, `{:error, reason}` otherwise.

  ## Examples

      iex> alias Prismatic.Blackboard.Frame
      iex> map = %{
      ...>   id: Ecto.UUID.generate(),
      ...>   type: :user_input,
      ...>   level: :raw,
      ...>   slots: %{text: "test"},
      ...>   tags: [:test],
      ...>   meta: %{
      ...>     created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      ...>     version: 1,
      ...>     source: "api",
      ...>     provenance: %{}
      ...>   }
      ...> }
      iex> {:ok, frame} = Frame.from_map(map)
      iex> frame.type
      :user_input

      iex> alias Prismatic.Blackboard.Frame
      iex> invalid_map = %{type: :invalid}
      iex> Frame.from_map(invalid_map)
      {:error, :invalid_id}

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, atom()}
  def from_map(map) when is_map(map) do
    with {:ok, id} <- parse_id(map),
         {:ok, type} <- parse_type(map),
         {:ok, level} <- parse_level(map),
         {:ok, slots} <- parse_slots(map),
         {:ok, tags} <- parse_tags(map),
         {:ok, meta} <- parse_meta(map) do
      frame = %__MODULE__{
        id: id,
        type: type,
        level: level,
        slots: slots,
        tags: tags,
        meta: meta
      }

      {:ok, frame}
    end
  end

  def from_map(_), do: {:error, :invalid_input}

  # Private Functions

  defp parse_id(%{id: id}) when is_binary(id) and byte_size(id) > 0, do: {:ok, id}
  defp parse_id(%{"id" => id}) when is_binary(id) and byte_size(id) > 0, do: {:ok, id}
  defp parse_id(_), do: {:error, :invalid_id}

  defp parse_type(%{type: type}) when type in @valid_frame_types, do: {:ok, type}

  defp parse_type(%{"type" => type_str}) when is_binary(type_str) do
    type = String.to_existing_atom(type_str)

    if type in @valid_frame_types do
      {:ok, type}
    else
      {:error, :invalid_frame_type}
    end
  rescue
    ArgumentError -> {:error, :invalid_frame_type}
  end

  defp parse_type(_), do: {:error, :invalid_frame_type}

  defp parse_level(%{level: level}) when level in @valid_frame_levels, do: {:ok, level}

  defp parse_level(%{"level" => level_str}) when is_binary(level_str) do
    level = String.to_existing_atom(level_str)

    if level in @valid_frame_levels do
      {:ok, level}
    else
      {:error, :invalid_frame_level}
    end
  rescue
    ArgumentError -> {:error, :invalid_frame_level}
  end

  defp parse_level(_), do: {:error, :invalid_frame_level}

  defp parse_slots(%{slots: slots}) when is_map(slots), do: {:ok, slots}
  defp parse_slots(%{"slots" => slots}) when is_map(slots), do: {:ok, slots}
  defp parse_slots(_), do: {:error, :invalid_slots}

  defp parse_tags(%{tags: tags}) when is_list(tags) do
    if Enum.all?(tags, &is_atom/1) do
      {:ok, tags}
    else
      {:error, :invalid_tags}
    end
  end

  defp parse_tags(%{"tags" => tags}) when is_list(tags) do
    atom_tags = Enum.map(tags, &String.to_existing_atom/1)
    {:ok, atom_tags}
  rescue
    ArgumentError -> {:error, :invalid_tags}
  end

  defp parse_tags(_), do: {:ok, []}

  defp parse_meta(%{meta: meta}) when is_map(meta) do
    with {:ok, created_at} <- parse_created_at(meta),
         {:ok, version} <- parse_version(meta),
         {:ok, source} <- parse_source(meta) do
      provenance = Map.get(meta, :provenance, %{})

      {:ok,
       %{
         created_at: created_at,
         version: version,
         source: source,
         provenance: provenance
       }}
    end
  end

  defp parse_meta(%{"meta" => meta}) when is_map(meta) do
    with {:ok, created_at} <- parse_created_at(meta),
         {:ok, version} <- parse_version(meta),
         {:ok, source} <- parse_source(meta) do
      provenance = Map.get(meta, "provenance", %{})

      {:ok,
       %{
         created_at: created_at,
         version: version,
         source: source,
         provenance: provenance
       }}
    end
  end

  defp parse_meta(_), do: {:error, :invalid_meta}

  defp parse_created_at(%{created_at: %DateTime{} = dt}), do: {:ok, dt}

  defp parse_created_at(%{created_at: timestamp}) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, _} -> {:error, :invalid_created_at}
    end
  end

  defp parse_created_at(%{"created_at" => timestamp}) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, _} -> {:error, :invalid_created_at}
    end
  end

  defp parse_created_at(_), do: {:error, :invalid_created_at}

  defp parse_version(%{version: v}) when is_integer(v) and v > 0, do: {:ok, v}
  defp parse_version(%{"version" => v}) when is_integer(v) and v > 0, do: {:ok, v}
  defp parse_version(_), do: {:error, :invalid_version}

  defp parse_source(%{source: s}) when is_binary(s), do: {:ok, s}
  defp parse_source(%{"source" => s}) when is_binary(s), do: {:ok, s}
  defp parse_source(_), do: {:error, :invalid_source}
end
