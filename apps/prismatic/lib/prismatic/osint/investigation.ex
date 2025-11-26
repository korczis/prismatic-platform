defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  Legacy Investigation schema for OSINT investigations database table.

  This module provides an Ecto schema for managing investigation records in the
  Prismatic OSINT platform, supporting various investigation types with
  metadata tracking, status management, and temporal tracking.

  ## Investigation Lifecycle

  Investigations follow a standard lifecycle with status transitions:
  - `pending` → `active` → `completed`
  - Error states: `failed`, `cancelled`

  ## Investigation Types

  Supports multiple investigation types:
  - `person` - Person-based investigations (PII, social media, etc.)
  - `business` - Business entity investigations (registrations, financial)
  - `email` - Email address investigations (breaches, reputation)
  - `domain` - Domain-based investigations (WHOIS, DNS, hosting)
  - `ip` - IP address investigations (geolocation, hosting, reputation)
  - `phone` - Phone number investigations (carrier, location, reputation)

  ## Schema Fields

  - `investigation_id` - Unique investigation identifier (required)
  - `target_name` - Human-readable target name (required)
  - `target_location` - Geographic location of target (optional)
  - `investigation_type` - Type of investigation (required)
  - `status` - Current investigation status (default: "pending")
  - `started_at` - Investigation start timestamp (optional)
  - `completed_at` - Investigation completion timestamp (optional)
  - `error_message` - Error details for failed investigations (optional)
  - `metadata` - Flexible JSON metadata storage (default: {})

  ## Examples

      iex> # Investigation lifecycle examples
      iex> investigation_statuses = %{
      iex>   pending: "Investigation created, awaiting start",
      iex>   active: "Investigation in progress",
      iex>   completed: "Investigation successfully completed",
      iex>   failed: "Investigation failed with errors",
      iex>   cancelled: "Investigation cancelled by user"
      iex> }
      iex> investigation_statuses.pending
      "Investigation created, awaiting start"

      iex> # Investigation types with use cases
      iex> investigation_types = %{
      iex>   person: %{
      iex>     description: "Individual person investigations",
      iex>     data_sources: ["social_media", "public_records", "breaches"],
      iex>     typical_duration: "2-4 hours"
      iex>   },
      iex>   business: %{
      iex>     description: "Business entity investigations",
      iex>     data_sources: ["registrations", "financial_records", "court_cases"],
      iex>     typical_duration: "4-8 hours"
      iex>   },
      iex>   email: %{
      iex>     description: "Email address investigations",
      iex>     data_sources: ["breach_databases", "reputation_services", "whois"],
      iex>     typical_duration: "1-2 hours"
      iex>   },
      iex>   domain: %{
      iex>     description: "Domain-based investigations",
      iex>     data_sources: ["whois", "dns_records", "hosting_history"],
      iex>     typical_duration: "1-3 hours"
      iex>   }
      iex> }
      iex> investigation_types.email.data_sources
      ["breach_databases", "reputation_services", "whois"]

      iex> # Duration tracking examples
      iex> investigation_duration = %{
      iex>   short: %{range_hours: "0-2", complexity: "low", automation: "high"},
      iex>   medium: %{range_hours: "2-6", complexity: "medium", automation: "medium"},
      iex>   long: %{range_hours: "6-24", complexity: "high", automation: "low"},
      iex>   extended: %{range_hours: "24+", complexity: "very_high", automation: "minimal"}
      iex> }
      iex> investigation_duration.short.automation
      "high"

      iex> # Metadata structure examples
      iex> investigation_metadata = %{
      iex>   requester: %{
      iex>     user_id: "user_123",
      iex>     department: "compliance",
      iex>     priority: "high"
      iex>   },
      iex>   configuration: %{
      iex>     data_sources: ["osint", "dark_web", "social_media"],
      iex>     depth_level: "comprehensive",
      iex>     include_pii: false
      iex>   },
      iex>   progress: %{
      iex>     completed_steps: 5,
      iex>     total_steps: 12,
      iex>     current_phase: "data_collection"
      iex>   }
      iex> }
      iex> investigation_metadata.requester.priority
      "high"

      iex> # Target location examples (geographic)
      iex> target_locations = %{
      iex>   city: "Prague, Czech Republic",
      iex>   region: "Central Europe",
      iex>   country: "Czech Republic",
      iex>   coordinates: "50.0755° N, 14.4378° E",
      iex>   timezone: "Europe/Prague"
      iex> }
      iex> target_locations.country
      "Czech Republic"

      iex> # Error message patterns
      iex> error_patterns = %{
      iex>   data_source_unavailable: "Primary OSINT source temporarily unavailable",
      iex>   rate_limit_exceeded: "API rate limit exceeded, investigation paused",
      iex>   invalid_target: "Target identifier format invalid or malformed",
      iex>   timeout_exceeded: "Investigation timeout exceeded maximum duration",
      iex>   authorization_failed: "Access denied to required data sources"
      iex> }
      iex> error_patterns.rate_limit_exceeded
      "API rate limit exceeded, investigation paused"

      iex> # Status transition validation
      iex> valid_transitions = %{
      iex>   pending: ["active", "cancelled"],
      iex>   active: ["completed", "failed", "cancelled"],
      iex>   completed: [],
      iex>   failed: [],
      iex>   cancelled: []
      iex> }
      iex> valid_transitions.pending
      ["active", "cancelled"]

      iex> # Investigation priority levels
      iex> priority_levels = %{
      iex>   low: %{sla_hours: 72, escalation: false, automation: "high"},
      iex>   normal: %{sla_hours: 24, escalation: false, automation: "medium"},
      iex>   high: %{sla_hours: 8, escalation: true, automation: "low"},
      iex>   urgent: %{sla_hours: 2, escalation: true, automation: "minimal"},
      iex>   critical: %{sla_hours: 1, escalation: true, automation: "none"}
      iex> }
      iex> priority_levels.urgent.sla_hours
      2

      iex> # Data collection phases
      iex> collection_phases = %{
      iex>   initialization: %{
      iex>     description: "Setup investigation parameters",
      iex>     typical_duration_minutes: 5,
      iex>     automation_level: "high"
      iex>   },
      iex>   reconnaissance: %{
      iex>     description: "Passive information gathering",
      iex>     typical_duration_minutes: 30,
      iex>     automation_level: "high"
      iex>   },
      iex>   active_collection: %{
      iex>     description: "Active data source queries",
      iex>     typical_duration_minutes: 90,
      iex>     automation_level: "medium"
      iex>   },
      iex>   analysis: %{
      iex>     description: "Data correlation and analysis",
      iex>     typical_duration_minutes: 45,
      iex>     automation_level: "low"
      iex>   },
      iex>   reporting: %{
      iex>     description: "Report generation and finalization",
      iex>     typical_duration_minutes: 20,
      iex>     automation_level: "medium"
      iex>   }
      iex> }
      iex> collection_phases.active_collection.typical_duration_minutes
      90

      iex> # Quality assurance metrics
      iex> quality_metrics = %{
      iex>   data_completeness: %{
      iex>     excellent: %{percentage: 95, description: "All primary sources accessed"},
      iex>     good: %{percentage: 85, description: "Most sources accessed successfully"},
      iex>     adequate: %{percentage: 70, description: "Core sources accessed"},
      iex>     poor: %{percentage: 50, description: "Limited sources available"}
      iex>   },
      iex>   data_freshness: %{
      iex>     fresh: %{age_hours: 24, confidence: "high"},
      iex>     recent: %{age_hours: 168, confidence: "medium"},  # 1 week
      iex>     stale: %{age_hours: 720, confidence: "low"},     # 1 month
      iex>     outdated: %{age_hours: 8760, confidence: "very_low"}  # 1 year
      iex>   }
      iex> }
      iex> quality_metrics.data_completeness.excellent.percentage
      95

      iex> # OSINT source categories
      iex> osint_categories = %{
      iex>   open_sources: %{
      iex>     examples: ["search_engines", "social_media", "public_records"],
      iex>     accessibility: "public",
      iex>     cost: "free",
      iex>     reliability: "varies"
      iex>   },
      iex>   commercial_sources: %{
      iex>     examples: ["threat_intelligence", "data_brokers", "premium_apis"],
      iex>     accessibility: "subscription",
      iex>     cost: "paid",
      iex>     reliability: "high"
      iex>   },
      iex>   government_sources: %{
      iex>     examples: ["court_records", "business_registries", "property_records"],
      iex>     accessibility: "restricted",
      iex>     cost: "varies",
      iex>     reliability: "very_high"
      iex>   }
      iex> }
      iex> osint_categories.commercial_sources.reliability
      "high"
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigations" do
    field :investigation_id, :string
    field :target_name, :string
    field :target_location, :string
    field :investigation_type, :string
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :error_message, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :investigation_id,
      :target_name,
      :target_location,
      :investigation_type,
      :status,
      :started_at,
      :completed_at,
      :error_message,
      :metadata
    ])
    |> validate_required([:investigation_id, :target_name, :investigation_type])
    |> unique_constraint(:investigation_id)
  end

  @doc """
  Creates an investigation record.

  ## Parameters

  - `attrs` - Map of investigation attributes

  ## Returns

  - `{:ok, investigation}` - Successfully created investigation
  - `{:error, changeset}` - Validation errors
  """
  @spec create_investigation(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create_investigation(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Prismatic.Repo.insert()
  end

  @type t :: %__MODULE__{
          id: binary(),
          investigation_id: String.t(),
          target_name: String.t(),
          target_location: String.t() | nil,
          investigation_type: String.t(),
          status: String.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          error_message: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }
end
