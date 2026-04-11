defmodule Prismatic.Investigations.DataSourceResult do
  @moduledoc """
  Stores raw and processed data from data source connectors.

  Each investigation fetches data from multiple connectors (justice.cz, media, LinkedIn, etc.).
  Results are stored here for auditing, caching, and report generation.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Investigations.Investigation
  alias Prismatic.Repo

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(pending fetching completed failed)

  schema "data_source_results" do
    belongs_to :investigation, Investigation, type: :binary_id

    # Connector information
    field :connector_name, :string
    field :connector_version, :string

    # Data storage
    field :raw_data, :map
    field :processed_data, :map
    field :metadata, :map, default: %{}

    # Status and timing
    field :status, :string, default: "pending"
    field :fetched_at, :utc_datetime
    field :processing_completed_at, :utc_datetime
    field :error_message, :string

    timestamps()
  end

  @doc """
  Changeset for creating/updating data source results.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(result, attrs) do
    result
    |> cast(attrs, [
      :investigation_id,
      :connector_name,
      :connector_version,
      :raw_data,
      :processed_data,
      :metadata,
      :status,
      :fetched_at,
      :processing_completed_at,
      :error_message
    ])
    |> validate_required([:investigation_id, :connector_name])
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:investigation_id)
  end

  @doc """
  Create a new data source result.
  """
  @spec create(term()) :: term()
  def create(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Update data source result status and data.
  """
  @spec update_result(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_result(%__MODULE__{} = result, attrs) do
    result
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Mark result as completed with processed data.
  """
  @spec mark_completed(term(), term()) :: term()
  def mark_completed(%__MODULE__{} = result, processed_data) do
    result
    |> changeset(%{
      status: "completed",
      processed_data: processed_data,
      processing_completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Mark result as failed with error message.
  """
  @spec mark_failed(term(), term()) :: term()
  def mark_failed(%__MODULE__{} = result, error_message) do
    result
    |> changeset(%{
      status: "failed",
      error_message: error_message
    })
    |> Repo.update()
  end

  @doc """
  Get all results for an investigation.
  """
  @spec for_investigation(term()) :: term()
  def for_investigation(investigation_id) do
    from(r in __MODULE__, where: r.investigation_id == ^investigation_id, limit: 1000)
    |> Repo.all()
  end

  @doc """
  Get results by connector name.
  """
  @spec by_connector(term(), term()) :: term()
  def by_connector(investigation_id, connector_name) do
    from(r in __MODULE__,
      where: r.investigation_id == ^investigation_id and r.connector_name == ^connector_name,
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Get completed results for investigation.
  """
  @spec completed_results(term()) :: term()
  def completed_results(investigation_id) do
    from(r in __MODULE__,
      where: r.investigation_id == ^investigation_id and r.status == "completed",
      limit: 1000
    )
    |> Repo.all()
  end
end
