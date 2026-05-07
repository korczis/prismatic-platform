defmodule Prismatic.OSINT.DDInvestigation do
  @moduledoc """
  Ecto schema for Due Diligence investigations with database persistence.

  This schema stores completed and in-progress investigations, allowing:
  - Investigation history and audit trail
  - Recovery after server restart
  - Analytics on investigation performance
  - Search and filtering capabilities
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.OSINT.{DDFinding, DDInvestigation}
  alias Prismatic.Repo

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "dd_investigations" do
    field :investigation_id, :string
    field :subject, :map
    field :status, :string, default: "running"
    field :summary, :map
    field :providers_used, {:array, :string}, default: []
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :duration_seconds, :integer

    has_many :findings, DDFinding, foreign_key: :investigation_id, references: :investigation_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a new investigation in the database.

  ## Examples

      iex> create_investigation("abc123", "Company Name")
      {:ok, %DDInvestigation{}}
  """
  @spec create_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_investigation(investigation_id, subject) when is_binary(subject) do
    create_investigation(investigation_id, %{name: subject})
  end

  @spec create_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_investigation(investigation_id, subject) when is_map(subject) do
    %DDInvestigation{}
    |> changeset(%{
      investigation_id: investigation_id,
      subject: subject,
      status: "running",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  @doc """
  Completes an investigation with summary results.
  """
  @spec complete_investigation(term(), term()) :: term()
  def complete_investigation(investigation_id, summary) do
    started_at = summary.started_at
    completed_at = summary.completed_at

    duration_seconds =
      if started_at && completed_at do
        DateTime.diff(completed_at, started_at)
      else
        nil
      end

    investigation = Repo.get_by!(DDInvestigation, investigation_id: investigation_id)

    investigation
    |> changeset(%{
      status: "completed",
      summary: %{
        recommendation: summary.recommendation,
        overall_risk: summary.overall_risk,
        confidence: summary.confidence,
        findings_count: summary.findings_count,
        critical_flags_count: length(summary.critical_flags)
      },
      providers_used: summary.providers_used,
      completed_at: completed_at,
      duration_seconds: duration_seconds
    })
    |> Repo.update()
  end

  @doc """
  Gets an investigation by investigation_id.
  """
  @spec get_investigation(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation(investigation_id) do
    Repo.get_by(DDInvestigation, investigation_id: investigation_id)
    |> Repo.preload(:findings)
  end

  @doc """
  Lists recent investigations with optional filtering.

  ## Examples

      iex> list_investigations(limit: 10, status: "completed")
      [%DDInvestigation{}, ...]
  """
  @spec list_investigations(term()) :: list()
  def list_investigations(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    status = Keyword.get(opts, :status)

    query =
      from i in DDInvestigation,
        order_by: [desc: i.started_at],
        limit: ^limit

    query =
      if status do
        from i in query, where: i.status == ^status
      else
        query
      end

    Repo.all(query)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :investigation_id,
      :subject,
      :status,
      :summary,
      :providers_used,
      :started_at,
      :completed_at,
      :duration_seconds
    ])
    |> validate_required([:investigation_id, :subject, :status, :started_at])
    |> validate_inclusion(:status, ["running", "completed", "failed"])
    |> unique_constraint(:investigation_id)
  end
end
