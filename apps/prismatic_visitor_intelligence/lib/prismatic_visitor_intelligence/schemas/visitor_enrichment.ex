defmodule PrismaticVisitorIntelligence.Schemas.VisitorEnrichment do
  @moduledoc """
  Ecto schema for visitor enrichment data.

  Stores the results of IP/domain/company enrichment for each session.
  This is the aggregated intelligence data from multiple sources.

  ## Fields

  - `session_id` - Reference to the visitor session
  - `ip_data` - IP geolocation and network data
  - `company_data` - Company identification data
  - `domain_data` - Domain intelligence data
  - `reverse_dns` - Reverse DNS lookup results
  - `enrichment_status` - Current enrichment status
  - `providers_used` - List of enrichment providers used
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_id: String.t(),
          ip_data: map(),
          company_data: map(),
          domain_data: map(),
          reverse_dns_data: map(),
          browser_data: map(),
          device_data: map(),
          enrichment_status: atom(),
          providers_used: [String.t()],
          confidence_score: float(),
          enrichment_errors: [map()],
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @enrichment_statuses [:pending, :in_progress, :completed, :partial, :failed]

  schema "visitor_enrichments" do
    field :session_id, :string
    field :ip_data, :map, default: %{}
    field :company_data, :map, default: %{}
    field :domain_data, :map, default: %{}
    field :reverse_dns_data, :map, default: %{}
    field :browser_data, :map, default: %{}
    field :device_data, :map, default: %{}
    field :enrichment_status, Ecto.Enum, values: @enrichment_statuses, default: :pending
    field :providers_used, {:array, :string}, default: []
    field :confidence_score, :float, default: 0.0
    field :enrichment_errors, {:array, :map}, default: []
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :duration_ms, :integer
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id]
  @optional_fields [
    :ip_data,
    :company_data,
    :domain_data,
    :reverse_dns_data,
    :browser_data,
    :device_data,
    :enrichment_status,
    :providers_used,
    :confidence_score,
    :enrichment_errors,
    :started_at,
    :completed_at,
    :duration_ms,
    :metadata
  ]

  @doc """
  Creates a changeset for a new enrichment record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(enrichment, attrs) do
    enrichment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:session_id, min: 10, max: 100)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> unique_constraint(:session_id, name: :visitor_enrichments_session_id_index)
  end

  @doc """
  Creates a changeset for starting enrichment.
  """
  @spec start_changeset(t()) :: Ecto.Changeset.t()
  def start_changeset(enrichment) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    enrichment
    |> change(%{
      enrichment_status: :in_progress,
      started_at: now
    })
  end

  @doc """
  Creates a changeset for completing enrichment with results.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(enrichment, results) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if enrichment.started_at do
        DateTime.diff(now, enrichment.started_at, :millisecond)
      else
        0
      end

    attrs = %{
      enrichment_status: :completed,
      completed_at: now,
      duration_ms: duration,
      confidence_score: calculate_confidence(results)
    }

    merged_attrs = Map.merge(attrs, results)

    enrichment
    |> cast(merged_attrs, @optional_fields)
  end

  @doc """
  Creates a changeset for partial enrichment (some providers failed).
  """
  @spec partial_changeset(t(), map(), [map()]) :: Ecto.Changeset.t()
  def partial_changeset(enrichment, results, errors) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    duration =
      if enrichment.started_at do
        DateTime.diff(now, enrichment.started_at, :millisecond)
      else
        0
      end

    attrs = %{
      enrichment_status: :partial,
      completed_at: now,
      duration_ms: duration,
      enrichment_errors: errors,
      confidence_score: calculate_confidence(results) * 0.8
    }

    merged_attrs = Map.merge(attrs, results)

    enrichment
    |> cast(merged_attrs, @optional_fields)
  end

  @doc """
  Creates a changeset for failed enrichment.
  """
  @spec fail_changeset(t(), [map()]) :: Ecto.Changeset.t()
  def fail_changeset(enrichment, errors) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    enrichment
    |> change(%{
      enrichment_status: :failed,
      completed_at: now,
      enrichment_errors: errors,
      confidence_score: 0.0
    })
  end

  @doc """
  Adds a provider to the list of used providers.
  """
  @spec add_provider_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def add_provider_changeset(enrichment, provider) do
    providers = Enum.uniq([provider | enrichment.providers_used || []])

    enrichment
    |> change(%{providers_used: providers})
  end

  @doc """
  Merges IP data into the enrichment.
  """
  @spec merge_ip_data(t(), map()) :: Ecto.Changeset.t()
  def merge_ip_data(enrichment, ip_data) do
    merged = Map.merge(enrichment.ip_data || %{}, ip_data)

    enrichment
    |> change(%{ip_data: merged})
  end

  @doc """
  Merges company data into the enrichment.
  """
  @spec merge_company_data(t(), map()) :: Ecto.Changeset.t()
  def merge_company_data(enrichment, company_data) do
    merged = Map.merge(enrichment.company_data || %{}, company_data)

    enrichment
    |> change(%{company_data: merged})
  end

  # Private functions

  defp calculate_confidence(results) do
    # Calculate confidence based on available data
    weights = %{
      ip_data: 0.15,
      company_data: 0.35,
      domain_data: 0.20,
      reverse_dns_data: 0.15,
      browser_data: 0.10,
      device_data: 0.05
    }

    total =
      Enum.reduce(weights, 0.0, fn {field, weight}, acc ->
        case Map.get(results, field) do
          nil -> acc
          data when map_size(data) == 0 -> acc
          _ -> acc + weight
        end
      end)

    Float.round(total, 2)
  end
end
