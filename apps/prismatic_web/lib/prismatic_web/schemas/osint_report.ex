defmodule PrismaticWeb.Schemas.OsintReport do
  @moduledoc """
  Ecto schema for OSINT investigation reports.
  Stores comprehensive email investigation results with full data persistence.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "osint_reports" do
    field(:target, :string)
    field(:report_type, :string)
    field(:status, :string, default: "queued")
    field(:progress, :integer, default: 0)
    field(:operation_profile, :string)
    field(:selected_modules, {:array, :string})

    # Investigation results
    field(:social_profiles, :map)
    field(:breach_records, :map)
    field(:domain_info, :map)
    field(:corporate_links, :map)
    field(:geolocation, :map)
    field(:reputation_score, :map)

    # Metadata
    field(:description, :string)
    field(:summary, :string)
    field(:findings, :map)
    field(:sources, :map)
    field(:raw_data, :map)
    field(:notes, :string)

    # Timing and execution
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)
    field(:duration_seconds, :integer)
    field(:confidence_score, :float)

    # Investigation session tracking
    field(:analysis_id, :string)
    field(:investigation_metadata, :map)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(report, attrs) do
    report
    |> cast(attrs, [
      :target,
      :report_type,
      :status,
      :progress,
      :operation_profile,
      :selected_modules,
      :social_profiles,
      :breach_records,
      :domain_info,
      :corporate_links,
      :geolocation,
      :reputation_score,
      :description,
      :summary,
      :findings,
      :sources,
      :raw_data,
      :notes,
      :started_at,
      :completed_at,
      :duration_seconds,
      :confidence_score,
      :analysis_id,
      :investigation_metadata
    ])
    |> validate_required([:target, :report_type, :status, :analysis_id])
    |> validate_inclusion(:status, ["queued", "running", "completed", "failed", "stopped"])
    |> validate_inclusion(:report_type, ["email", "domain", "ip", "text", "phone", "social"])
    |> validate_format(:target, ~r/.+@.+\..+/, message: "must be a valid email address")
    |> validate_number(:progress, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> unique_constraint(:analysis_id)
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  @spec update_progress_changeset(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress_changeset(report, progress, data \\ %{}) do
    attrs = %{
      progress: progress,
      status: if(progress >= 100, do: "completed", else: "running")
    }

    # Merge investigation data
    attrs =
      attrs
      |> Map.merge(data)
      |> maybe_set_completion_time(progress)

    changeset(report, attrs)
  end

  defp maybe_set_completion_time(attrs, progress) when progress >= 100 do
    Map.put(attrs, :completed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp maybe_set_completion_time(attrs, _progress), do: attrs

  @spec start_investigation_changeset(term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation_changeset(report) do
    changeset(report, %{
      status: "running",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  @spec complete_investigation_changeset(term(), term()) :: term()
  def complete_investigation_changeset(report, final_data) do
    duration =
      if report.started_at do
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(report.started_at)
      else
        0
      end

    attrs =
      Map.merge(final_data, %{
        status: "completed",
        progress: 100,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        duration_seconds: duration
      })

    changeset(report, attrs)
  end

  @spec fail_investigation_changeset(term(), term()) :: term()
  def fail_investigation_changeset(report, error_reason) do
    changeset(report, %{
      status: "failed",
      investigation_metadata: Map.put(report.investigation_metadata || %{}, :error, error_reason)
    })
  end
end
