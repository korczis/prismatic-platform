defmodule Prismatic.Investigations.DataSourceResult do
  @moduledoc """
  Stores raw and processed data from data source connectors.

  Each investigation fetches data from multiple connectors (justice.cz, media, LinkedIn, etc.).
  Results are stored here for auditing, caching, and report generation.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Investigations.Investigation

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
  def create(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Update data source result status and data.
  """
  def update_result(%__MODULE__{} = result, attrs) do
    result
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Mark result as completed with processed data.
  """
  def mark_completed(%__MODULE__{} = result, processed_data) do
    result
    |> changeset(%{
      status: "completed",
      processed_data: processed_data,
      processing_completed_at: DateTime.utc_now()
    })
    |> Repo.update()
  end

  @doc """
  Mark result as failed with error message.
  """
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
  def for_investigation(investigation_id) do
    from(r in __MODULE__, where: r.investigation_id == ^investigation_id)
    |> Repo.all()
  end

  @doc """
  Get results by connector name.
  """
  def by_connector(investigation_id, connector_name) do
    from(r in __MODULE__,
      where: r.investigation_id == ^investigation_id and r.connector_name == ^connector_name
    )
    |> Repo.all()
  end

  @doc """
  Get completed results for investigation.
  """
  def completed_results(investigation_id) do
    from(r in __MODULE__,
      where: r.investigation_id == ^investigation_id and r.status == "completed"
    )
    |> Repo.all()
  end
end
