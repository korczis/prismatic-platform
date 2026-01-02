defmodule PrismaticCore.Schema.LLM.Memory do
  @moduledoc """
  Core schema for LLM Memory shared across the Prismatic Platform.

  This schema defines the structure for LLM memories, which store
  conversation context, learned information, and episodic memories
  for AI agents.

  ## Memory Types

  - `:short` - Short-term memory for current conversation
  - `:long` - Long-term memory for persistent information
  - `:vector` - Vector embeddings for semantic search
  - `:episodic` - Episodic memories of specific events

  ## Fields

  - `id` - Unique identifier (UUID)
  - `agent_id` - Associated agent ID
  - `session_id` - Session or conversation ID
  - `memory_type` - Type of memory
  - `content` - Memory content
  - `embedding` - Vector embedding (for vector memories)
  - `metadata` - Additional memory metadata
  - `score` - Relevance or importance score
  - `expires_at` - Optional expiration timestamp

  ## Usage

      memory = %PrismaticCore.Schema.LLM.Memory{
        agent_id: agent_id,
        session_id: session_id,
        memory_type: :vector,
        content: "User prefers technical explanations",
        score: 0.95,
        metadata: %{
          source: "conversation",
          tags: ["preference", "communication_style"]
        }
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type memory_type :: :short | :long | :vector | :episodic
  @type embedding :: [float()] | nil

  @type t :: %__MODULE__{
          id: String.t(),
          agent_id: String.t(),
          session_id: String.t() | nil,
          memory_type: memory_type(),
          content: String.t(),
          embedding: embedding(),
          metadata: map(),
          score: float(),
          expires_at: NaiveDateTime.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :embedding]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "llm_memories" do
    field(:agent_id, :binary_id)
    field(:session_id, :string)
    field(:memory_type, Ecto.Enum, values: [:short, :long, :vector, :episodic])
    field(:content, :string)
    field(:embedding, {:array, :float})
    field(:metadata, :map, default: %{})
    field(:score, :float, default: 0.0)
    field(:expires_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an LLM memory.

  ## Parameters

    - `memory` - Memory struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.LLM.Memory.changeset(%PrismaticCore.Schema.LLM.Memory{}, %{
        agent_id: agent_id,
        memory_type: :vector,
        content: "Important information to remember",
        score: 0.9
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.LLM.Memory.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.LLM.Memory.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.LLM.Memory.changeset(arg_3, %{})
    result
  """
  def changeset(memory, attrs) do
    memory
    |> cast(attrs, [
      :agent_id,
      :session_id,
      :memory_type,
      :content,
      :embedding,
      :metadata,
      :score,
      :expires_at
    ])
    |> validate_required([:agent_id, :memory_type, :content])
    |> validate_length(:content, min: 1, max: 10000)
    |> validate_length(:session_id, max: 255)
    |> validate_number(:score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_embedding()
    |> validate_metadata()
    |> maybe_set_expiration()
  end

  @doc """
  Creates a changeset for updating memory score.

  ## Parameters

    - `memory` - Existing memory struct
    - `new_score` - New score value

  ## Returns

    - Ecto changeset

  """
  @spec score_changeset(t(), float()) :: Ecto.Changeset.t()
  @doc """
  Executes score changeset.

    iex> PrismaticCore.Schema.LLM.Memory.score_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.LLM.Memory.score_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.LLM.Memory.score_changeset(arg_3, arg_3)
    result
  """
  def score_changeset(memory, new_score) do
    memory
    |> cast(%{score: new_score}, [:score])
    |> validate_required([:score])
    |> validate_number(:score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Creates a short-term memory.

  ## Parameters

    - `agent_id` - Agent identifier
    - `session_id` - Session identifier
    - `content` - Memory content
    - `opts` - Options (metadata, score, etc.)

  ## Returns

    - Memory changeset

  """
  @spec create_short_term(String.t(), String.t(), String.t(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Creates short term given agent id and given session id and given content.

    iex> PrismaticCore.Schema.LLM.Memory.create_short_term("id_1", "id_1", arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_short_term("id_2", "id_2", arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_short_term("id_3", "id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_short_term(agent_id, session_id, content, opts \\ []) do
    attrs = %{
      agent_id: agent_id,
      session_id: session_id,
      memory_type: :short,
      content: content,
      metadata: Keyword.get(opts, :metadata, %{}),
      score: Keyword.get(opts, :score, 0.5)
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Creates a long-term memory.

  ## Parameters

    - `agent_id` - Agent identifier
    - `content` - Memory content
    - `opts` - Options (metadata, score, etc.)

  ## Returns

    - Memory changeset

  """
  @spec create_long_term(String.t(), String.t(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Creates long term given agent id and given content.

    iex> PrismaticCore.Schema.LLM.Memory.create_long_term("id_1", arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_long_term("id_2", arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_long_term("id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_long_term(agent_id, content, opts \\ []) do
    attrs = %{
      agent_id: agent_id,
      memory_type: :long,
      content: content,
      metadata: Keyword.get(opts, :metadata, %{}),
      score: Keyword.get(opts, :score, 0.7)
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Creates a vector memory with embedding.

  ## Parameters

    - `agent_id` - Agent identifier
    - `content` - Memory content
    - `embedding` - Vector embedding
    - `opts` - Options (metadata, score, etc.)

  ## Returns

    - Memory changeset

  """
  @spec create_vector(String.t(), String.t(), [float()], keyword()) :: Ecto.Changeset.t()
  @doc """
  Creates vector given agent id and given content and given embedding.

    iex> PrismaticCore.Schema.LLM.Memory.create_vector("id_1", arg_1, arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_vector("id_2", arg_2, arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_vector("id_3", arg_3, arg_3, arg_3)
    {:ok, struct}
  """
  def create_vector(agent_id, content, embedding, opts \\ []) do
    attrs = %{
      agent_id: agent_id,
      memory_type: :vector,
      content: content,
      embedding: embedding,
      metadata: Keyword.get(opts, :metadata, %{}),
      score: Keyword.get(opts, :score, 0.8)
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Creates an episodic memory.

  ## Parameters

    - `agent_id` - Agent identifier
    - `session_id` - Session identifier
    - `content` - Memory content
    - `opts` - Options (metadata, score, ttl_hours, etc.)

  ## Returns

    - Memory changeset

  """
  @spec create_episodic(String.t(), String.t(), String.t(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Creates episodic given agent id and given session id and given content.

    iex> PrismaticCore.Schema.LLM.Memory.create_episodic("id_1", "id_1", arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_episodic("id_2", "id_2", arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticCore.Schema.LLM.Memory.create_episodic("id_3", "id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_episodic(agent_id, session_id, content, opts \\ []) do
    ttl_hours = Keyword.get(opts, :ttl_hours, 24)
    expires_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(ttl_hours, :hour)

    attrs = %{
      agent_id: agent_id,
      session_id: session_id,
      memory_type: :episodic,
      content: content,
      metadata: Keyword.get(opts, :metadata, %{}),
      score: Keyword.get(opts, :score, 0.6),
      expires_at: expires_at
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Calculates similarity score between two vector embeddings.

  ## Parameters

    - `embedding1` - First embedding vector
    - `embedding2` - Second embedding vector

  ## Returns

    - Cosine similarity score between 0.0 and 1.0

  ## Examples

      similarity = PrismaticCore.Schema.LLM.Memory.calculate_similarity(
        [0.1, 0.2, 0.3],
        [0.2, 0.3, 0.4]
      )

  """
  @spec calculate_similarity([float()], [float()]) :: float()
  @doc """
  Calculates similarity given embedding1 and given embedding2.

    iex> PrismaticCore.Schema.LLM.Memory.calculate_similarity(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.LLM.Memory.calculate_similarity(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.LLM.Memory.calculate_similarity(arg_3, arg_3)
    result
  """
  def calculate_similarity(embedding1, embedding2) when is_list(embedding1) and is_list(embedding2) do
    if length(embedding1) != length(embedding2) do
      0.0
    else
      dot_product = Enum.zip(embedding1, embedding2)
                   |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)

      magnitude1 = :math.sqrt(Enum.reduce(embedding1, 0.0, fn x, acc -> acc + x * x end))
      magnitude2 = :math.sqrt(Enum.reduce(embedding2, 0.0, fn x, acc -> acc + x * x end))

      if magnitude1 == 0.0 or magnitude2 == 0.0 do
        0.0
      else
        dot_product / (magnitude1 * magnitude2)
      end
    end
  end

  @doc """
  Checks if a memory has expired.

  ## Parameters

    - `memory` - Memory struct

  ## Returns

    - Boolean indicating if memory has expired

  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{expires_at: nil}), do: false

  def expired?(%__MODULE__{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expires_at) == :gt
  end

  @doc """
  Gets the default TTL for a memory type in hours.

  ## Parameters

    - `memory_type` - Type of memory

  ## Returns

    - TTL in hours

  """
  @spec default_ttl(memory_type()) :: integer() | nil
  @doc """
  Executes default ttl.

    iex> PrismaticCore.Schema.LLM.Memory.default_ttl(:value)
    result

    iex> PrismaticCore.Schema.LLM.Memory.default_ttl(:value)
    result

    iex> PrismaticCore.Schema.LLM.Memory.default_ttl(:value)
    result
  """
  def default_ttl(:short), do: 1       # 1 hour
  def default_ttl(:long), do: nil      # No expiration
  def default_ttl(:vector), do: nil    # No expiration
  def default_ttl(:episodic), do: 24   # 24 hours

  # Private helper functions

  defp validate_embedding(changeset) do
    validate_change(changeset, :embedding, fn :embedding, embedding ->
      case embedding do
        nil -> []
        list when is_list(list) ->
          if Enum.all?(list, &is_float/1) and list != [] do
            []
          else
            [embedding: "must be a non-empty list of floats"]
          end
        _ -> [embedding: "must be a list of floats or nil"]
      end
    end)
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  defp maybe_set_expiration(changeset) do
    memory_type = get_field(changeset, :memory_type)
    expires_at = get_field(changeset, :expires_at)

    if is_nil(expires_at) and memory_type in [:short, :episodic] do
      ttl_hours = default_ttl(memory_type)
      if ttl_hours do
        expiration = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(ttl_hours, :hour)
        put_change(changeset, :expires_at, expiration)
      else
        changeset
      end
    else
      changeset
    end
  end
end
