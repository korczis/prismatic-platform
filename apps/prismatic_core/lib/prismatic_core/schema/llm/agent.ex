defmodule PrismaticCore.Schema.LLM.Agent do
  @moduledoc """
  Core schema for LLM Agents shared across the Prismatic Platform.

  This schema defines the structure for LLM agents, which represent individual AI
  providers with specific configurations, personalities, and capabilities.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `name` - Human-readable agent name
  - `description` - Agent description and purpose
  - `provider` - LLM provider (openai, anthropic, ollama, lmstudio)
  - `model` - Specific model name
  - `system_prompt` - System prompt for the agent
  - `memory_policy` - Memory management configuration
  - `provider_config` - Provider-specific configuration
  - `is_active` - Whether the agent is active
  - `metadata` - Additional metadata

  ## Usage

      agent = %PrismaticCore.Schema.LLM.Agent{
        name: "Claude Coordinator",
        provider: :anthropic,
        model: "claude-3-5-sonnet-20241022",
        system_prompt: "You are a helpful coordinator...",
        memory_policy: %{
          type: :vector,
          max_memories: 1000,
          similarity_threshold: 0.8
        }
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type provider :: :openai | :anthropic | :ollama | :lmstudio
  @type memory_policy_type :: :none | :short | :long | :vector | :episodic

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          provider: provider(),
          model: String.t(),
          system_prompt: String.t() | nil,
          memory_policy: map(),
          provider_config: map(),
          is_active: boolean(),
          metadata: map(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "llm_agents" do
    field(:name, :string)
    field(:description, :string)
    field(:provider, Ecto.Enum, values: [:openai, :anthropic, :ollama, :lmstudio])
    field(:model, :string)
    field(:system_prompt, :string)
    field(:memory_policy, :map, default: %{})
    field(:provider_config, :map, default: %{})
    field(:is_active, :boolean, default: true)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an LLM agent.

  ## Parameters

    - `agent` - Agent struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.LLM.Agent.changeset(%PrismaticCore.Schema.LLM.Agent{}, %{
        name: "GPT-4 Assistant",
        provider: :openai,
        model: "gpt-4",
        system_prompt: "You are a helpful assistant."
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.LLM.Agent.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.LLM.Agent.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.LLM.Agent.changeset(arg_3, %{})
    result
  """
  def changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :name,
      :description,
      :provider,
      :model,
      :system_prompt,
      :memory_policy,
      :provider_config,
      :is_active,
      :metadata
    ])
    |> validate_required([:name, :provider, :model])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:model, max: 100)
    |> validate_length(:system_prompt, max: 10000)
    |> validate_memory_policy()
    |> validate_provider_config()
    |> trim_fields()
  end

  @doc """
  Creates a changeset for updating an active agent.

  This changeset excludes certain fields that shouldn't be changed
  during normal updates (like provider and model).

  ## Parameters

    - `agent` - Existing agent struct
    - `attrs` - Attributes to update

  ## Returns

    - Ecto changeset

  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Updates changeset given agent and given attrs.

    iex> PrismaticCore.Schema.LLM.Agent.update_changeset(arg_1, %{})
    {:ok, updated}

    iex> PrismaticCore.Schema.LLM.Agent.update_changeset(arg_2, %{})
    {:ok, updated}

    iex> PrismaticCore.Schema.LLM.Agent.update_changeset(arg_3, %{})
    {:ok, updated}
  """
  def update_changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :name,
      :description,
      :system_prompt,
      :memory_policy,
      :provider_config,
      :is_active,
      :metadata
    ])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:system_prompt, max: 10000)
    |> validate_memory_policy()
    |> validate_provider_config()
    |> trim_fields()
  end

  @doc """
  Validates and normalizes memory policy configuration.

  ## Parameters

    - `policy` - Memory policy map

  ## Returns

    - `{:ok, normalized_policy}` or `{:error, reason}`

  ## Examples

      {:ok, policy} = PrismaticCore.Schema.LLM.Agent.validate_memory_policy(%{
        type: :vector,
        max_memories: 1000,
        similarity_threshold: 0.8
      })

  """
  @spec validate_memory_policy_data(map()) :: {:ok, map()} | {:error, String.t()}
  @doc """
  Validates memory policy data given policy.

    iex> PrismaticCore.Schema.LLM.Agent.validate_memory_policy_data(arg_1)
    {:ok, validated}

    iex> PrismaticCore.Schema.LLM.Agent.validate_memory_policy_data(arg_2)
    {:ok, validated}

    iex> PrismaticCore.Schema.LLM.Agent.validate_memory_policy_data(arg_3)
    {:ok, validated}
  """
  def validate_memory_policy_data(policy) when is_map(policy) do
    with {:ok, type} <- validate_memory_type(policy),
         {:ok, normalized} <- normalize_memory_policy(type, policy) do
      {:ok, normalized}
    end
  end

  @doc """
  Gets the default memory policy for a provider.

  ## Parameters

    - `provider` - Provider atom

  ## Returns

    - Default memory policy map

  ## Examples

      policy = PrismaticCore.Schema.LLM.Agent.default_memory_policy(:anthropic)

  """
  @spec default_memory_policy(provider()) :: map()
  @doc """
  Executes default memory policy.

    iex> PrismaticCore.Schema.LLM.Agent.default_memory_policy(:value)
    result

    iex> PrismaticCore.Schema.LLM.Agent.default_memory_policy(:value)
    result

    iex> PrismaticCore.Schema.LLM.Agent.default_memory_policy(:value)
    result
  """
  def default_memory_policy(:openai) do
    %{
      type: :short,
      max_tokens: 4000,
      context_window: 8000
    }
  end

  @spec default_memory_policy(term()) :: term()
  def default_memory_policy(:anthropic) do
    %{
      type: :long,
      max_tokens: 8000,
      context_window: 200_000
    }
  end

  @spec default_memory_policy(term()) :: term()
  def default_memory_policy(:ollama) do
    %{
      type: :short,
      max_tokens: 2000,
      context_window: 4000
    }
  end

  @spec default_memory_policy(term()) :: term()
  def default_memory_policy(:lmstudio) do
    %{
      type: :short,
      max_tokens: 2000,
      context_window: 4000
    }
  end

  @doc """
  Gets the default provider configuration for a provider.

  ## Parameters

    - `provider` - Provider atom

  ## Returns

    - Default provider configuration map

  """
  @spec default_provider_config(provider()) :: map()
  @doc """
  Executes default provider config.

    iex> PrismaticCore.Schema.LLM.Agent.default_provider_config(:value)
    result

    iex> PrismaticCore.Schema.LLM.Agent.default_provider_config(:value)
    result

    iex> PrismaticCore.Schema.LLM.Agent.default_provider_config(:value)
    result
  """
  def default_provider_config(:openai) do
    %{
      temperature: 0.7,
      max_tokens: 1000,
      top_p: 1.0,
      frequency_penalty: 0.0,
      presence_penalty: 0.0
    }
  end

  @spec default_provider_config(term()) :: term()
  def default_provider_config(:anthropic) do
    %{
      temperature: 0.7,
      max_tokens: 1000,
      top_p: 1.0
    }
  end

  @spec default_provider_config(term()) :: term()
  def default_provider_config(:ollama) do
    %{
      temperature: 0.7,
      num_predict: 1000,
      top_p: 1.0,
      top_k: 40
    }
  end

  @spec default_provider_config(term()) :: term()
  def default_provider_config(:lmstudio) do
    %{
      temperature: 0.7,
      max_tokens: 1000,
      top_p: 1.0
    }
  end

  # Private helper functions

  defp trim_fields(changeset) do
    changeset
    |> trim_field(:name)
    |> trim_field(:description)
    |> trim_field(:model)
  end

  defp trim_field(changeset, field) do
    case get_change(changeset, field) do
      nil -> changeset
      value when is_binary(value) -> put_change(changeset, field, String.trim(value))
      _ -> changeset
    end
  end

  defp validate_memory_policy(changeset) do
    validate_change(changeset, :memory_policy, fn :memory_policy, policy ->
      case validate_memory_policy_data(policy) do
        {:ok, _} -> []
        {:error, reason} -> [memory_policy: reason]
      end
    end)
  end

  defp validate_provider_config(changeset) do
    validate_change(changeset, :provider_config, fn :provider_config, config ->
      case config do
        %{} = _map -> []
        _ -> [provider_config: "must be a map"]
      end
    end)
  end

  defp validate_memory_type(%{"type" => type}) when is_binary(type) do
    validate_memory_type(%{type: String.to_existing_atom(type)})
  rescue
    ArgumentError -> {:error, "invalid memory type: #{type}"}
  end

  defp validate_memory_type(%{type: type}) when type in [:none, :short, :long, :vector, :episodic] do
    {:ok, type}
  end

  defp validate_memory_type(%{type: type}) do
    {:error, "invalid memory type: #{inspect(type)}"}
  end

  defp validate_memory_type(%{}) do
    {:ok, :none}  # Default type
  end

  defp validate_memory_type(_) do
    {:error, "memory policy must contain a valid type"}
  end

  defp normalize_memory_policy(type, policy) do
    base_policy = %{type: type}

    normalized =
      case type do
        :none ->
          base_policy

        :short ->
          base_policy
          |> Map.put(:max_tokens, get_int_value(policy, :max_tokens, 2000))
          |> Map.put(:context_window, get_int_value(policy, :context_window, 4000))

        :long ->
          base_policy
          |> Map.put(:max_tokens, get_int_value(policy, :max_tokens, 8000))
          |> Map.put(:context_window, get_int_value(policy, :context_window, 16000))

        :vector ->
          base_policy
          |> Map.put(:max_memories, get_int_value(policy, :max_memories, 1000))
          |> Map.put(:similarity_threshold, get_float_value(policy, :similarity_threshold, 0.8))
          |> Map.put(:embedding_model, get_string_value(policy, :embedding_model, "text-embedding-ada-002"))

        :episodic ->
          base_policy
          |> Map.put(:max_episodes, get_int_value(policy, :max_episodes, 100))
          |> Map.put(:episode_ttl_hours, get_int_value(policy, :episode_ttl_hours, 24))
      end

    {:ok, normalized}
  end

  defp get_int_value(map, key, default) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> default
      value when is_integer(value) -> value
      value when is_binary(value) -> String.to_integer(value)
      _ -> default
    end
  rescue
    ArgumentError -> default
  end

  defp get_float_value(map, key, default) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> default
      value when is_float(value) -> value
      value when is_integer(value) -> value / 1.0
      value when is_binary(value) -> String.to_float(value)
      _ -> default
    end
  rescue
    ArgumentError -> default
  end

  defp get_string_value(map, key, default) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> default
      value when is_binary(value) -> value
      value -> to_string(value)
    end
  end
end
