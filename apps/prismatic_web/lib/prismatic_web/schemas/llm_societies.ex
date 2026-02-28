defmodule PrismaticWeb.Schemas.LlmSocieties do
  @moduledoc """
  Schema for LLM Societies - groups of agents working together.

  A society represents a collection of agents that can collaborate
  on complex tasks, share knowledge, and coordinate responses.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.LlmAgents

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          tags: [String.t()],
          settings: map(),
          agents: [LlmAgents.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_societies" do
    field(:name, :string)
    field(:description, :string)
    field(:tags, {:array, :string}, default: [])
    field(:settings, :map, default: %{})
    field(:is_active, :boolean, default: true)

    has_many(:agents, LlmAgents, foreign_key: :society_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society, attrs) do
    society
    |> cast(attrs, [:name, :description, :tags, :settings])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_tags()
    |> validate_settings()
  end

  defp validate_tags(changeset) do
    validate_change(changeset, :tags, fn :tags, tags ->
      case tags do
        tags when is_list(tags) ->
          invalid_tags =
            Enum.reject(
              tags,
              &(is_binary(&1) and String.length(&1) > 0 and String.length(&1) <= 50)
            )

          if Enum.empty?(invalid_tags) do
            []
          else
            [tags: "contains invalid tags"]
          end

        _ ->
          [tags: "must be a list"]
      end
    end)
  end

  defp validate_settings(changeset) do
    validate_change(changeset, :settings, fn :settings, settings ->
      case settings do
        %{} = _map -> []
        _ -> [settings: "must be a map"]
      end
    end)
  end

  # Database functions
  @doc """
  Creates a new society.
  """
  @spec create_society(term()) :: {:ok, term()} | {:error, term()}
  def create_society(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society.
  """
  @spec update_society(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society(%__MODULE__{} = society, attrs) do
    society
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Soft deletes a society by marking it as inactive.
  """
  @spec delete_society(term()) :: :ok | {:error, term()}
  def delete_society(%__MODULE__{} = society) do
    society
    |> changeset(%{is_active: false})
    |> Repo.update()
  end

  @doc """
  Gets a society by ID.
  """
  def get_society!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Lists all active societies.
  """
  @spec list_active_societies() :: list()
  def list_active_societies do
    import Ecto.Query

    Repo.all(from(s in __MODULE__, where: s.is_active == true))
  end
end
