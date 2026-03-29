defmodule PrismaticWeb.Schemas.LlmAgents do
  @moduledoc """
  Schema for LLM Agents - individual AI providers with specific configurations.

  An agent represents a configured LLM provider (OpenAI, Anthropic, Ollama, LM Studio)
  with its own personality, capabilities, and memory policy.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmSocieties

  @type provider :: :openai | :anthropic | :ollama | :lmstudio
  @type memory_policy :: :none | :short | :long | :vector | :episodic

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          name: String.t(),
          description: String.t(),
          provider: String.t(),
          model: String.t(),
          system_prompt: String.t(),
          memory_policy: map(),
          provider_config: map(),
          is_active: boolean(),
          society: LlmSocieties.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :society]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_agents" do
    field(:name, :string)
    field(:description, :string)
    field(:provider, :string)
    field(:model, :string)
    field(:system_prompt, :string)
    field(:memory_policy, :map, default: %{})
    field(:provider_config, :map, default: %{})
    field(:is_active, :boolean, default: true)

    belongs_to(:society, LlmSocieties)
    belongs_to(:system_prompt_template, LlmPrompts, foreign_key: :system_prompt_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an agent.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :society_id,
      :name,
      :description,
      :provider,
      :model,
      :system_prompt,
      :system_prompt_id,
      :memory_policy,
      :provider_config
    ])
    |> validate_required([:society_id, :name, :provider, :model])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:model, max: 100)
    |> validate_length(:system_prompt, max: 5000)
    |> validate_provider()
    |> validate_memory_policy()
    |> validate_provider_config()
    |> foreign_key_constraint(:society_id)
    |> trim_fields()
  end

  defp trim_fields(changeset) do
    case get_change(changeset, :name) do
      nil -> changeset
      name -> put_change(changeset, :name, String.trim(name))
    end
  end

  defp validate_provider(changeset) do
    validate_inclusion(changeset, :provider, ["openai", "anthropic", "ollama", "lm_studio"])
  end

  defp validate_memory_policy(changeset) do
    validate_change(changeset, :memory_policy, fn :memory_policy, policy ->
      case policy do
        %{} = _map -> []
        _ -> [memory_policy: "must be a map"]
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

  # Database functions
  @doc """
  Creates a new agent.
  """
  @spec create_agent(term()) :: {:ok, term()} | {:error, term()}
  def create_agent(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing agent.
  """
  @spec update_agent(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_agent(%__MODULE__{} = agent, attrs) do
    agent
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Soft deletes an agent by marking it as inactive.
  """
  @spec delete_agent(term()) :: :ok | {:error, term()}
  def delete_agent(%__MODULE__{} = agent) do
    agent
    |> changeset(%{is_active: false})
    |> Repo.update()
  end

  @doc """
  Gets an agent by ID.
  """
  def get_agent!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Lists all active agents.
  """
  @spec list_active_agents() :: list()
  def list_active_agents do
    Repo.all(from(a in __MODULE__, where: a.is_active == true, limit: 1_000))
  end

  @doc """
  Lists agents for a specific society.
  """
  @spec list_agents_by_society(term()) :: list()
  def list_agents_by_society(society_id) do
    Repo.all(from(a in __MODULE__, where: a.society_id == ^society_id and a.is_active == true, limit: 1_000))
  end
end
