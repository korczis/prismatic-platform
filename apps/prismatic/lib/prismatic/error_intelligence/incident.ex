# KNOW:INTERNAL - Internal infrastructure schema
defmodule Prismatic.ErrorIntelligence.Incident do
  @moduledoc """
  Ecto schema for grouped error incidents.

  An incident aggregates multiple error events sharing the same fingerprint.
  It tracks occurrence counts, severity, status, and suggested remediation.

  ## Lifecycle

  Incidents transition through these statuses:
  - `:open` - Active, new errors still arriving
  - `:acknowledged` - Operator has seen it
  - `:resolved` - Root cause fixed
  - `:ignored` - Known noise, suppressed from dashboards

  ## Fields

  - `finding_kind` - Canonical Finding discriminator (ADR-025 D4a); defaults to
    `:runtime_error`. Lets one schema represent runtime errors and non-runtime
    findings (test/compile failures, doctrine violations, docs drift, etc.)
  - `fingerprint` - Unique grouping key (SHA-256)
  - `first_seen_at` / `last_seen_at` - Time range of occurrences
  - `count` - Total error event count
  - `severity` - Highest classified severity
  - `source` - Error source classification
  - `route` - Most common route
  - `status` - Incident lifecycle status
  - `probable_cause` - Classified root cause
  - `suggested_fix` - Human-readable fix suggestion
  - `auto_fix_available` - Whether safe auto-remediation exists
  - `sample_message` - Representative error message
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  # Canonical Finding source classifications (ADR-025 D4a).
  # Original runtime/observability sources + domain-adapter sources. Stored as
  # plain strings (no DB CHECK constraint), so broadening this list is code-only.
  @source_values [
    # runtime / observability (original)
    :frontend_js,
    :liveview,
    :service_worker,
    :network,
    :ui_wiring,
    :backend_surface,
    :security,
    :unknown,
    # domain adapters (epistemic-maintenance control plane)
    :test_suite,
    :compiler,
    :credo,
    :dialyzer,
    :doctrine,
    :documentation,
    :dependency_audit,
    :repository
  ]

  # Canonical Finding kind discriminator (ADR-025 D4a). `:runtime_error` is the
  # default so existing rows retain their original semantics.
  @finding_kinds [
    :runtime_error,
    :test_failure,
    :compile_failure,
    :static_analysis,
    :doctrine_violation,
    :docs_drift,
    :duplication,
    :dependency_drift,
    :dead_code,
    :broken_link
  ]

  @doc "Valid canonical Finding source classifications."
  @spec source_values() :: [atom()]
  def source_values, do: @source_values

  @doc "Valid canonical Finding kinds."
  @spec finding_kinds() :: [atom()]
  def finding_kinds, do: @finding_kinds

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  schema "error_intelligence_incidents" do
    field :fingerprint, :string
    field :first_seen_at, :utc_datetime
    field :last_seen_at, :utc_datetime
    field :count, :integer, default: 1
    field :severity, Ecto.Enum, values: [:critical, :high, :medium, :low, :noisy]
    field :source, Ecto.Enum, values: @source_values
    field :finding_kind, Ecto.Enum, values: @finding_kinds, default: :runtime_error

    field :route, :string
    field :status, Ecto.Enum, values: [:open, :acknowledged, :resolved, :ignored], default: :open
    field :probable_cause, :string
    field :suggested_fix, :string
    field :auto_fix_available, :boolean, default: false
    field :seo_impact, :boolean, default: false
    field :ux_impact, :boolean, default: false
    field :sample_message, :string
    field :sample_stack, :string
    field :evidence, :map, default: %{}

    has_many :events, Prismatic.ErrorIntelligence.Event
    has_many :remediations, Prismatic.ErrorIntelligence.Remediation

    timestamps()
  end

  @required_fields ~w(fingerprint first_seen_at last_seen_at count severity source probable_cause)a
  @optional_fields ~w(finding_kind route status suggested_fix auto_fix_available seo_impact ux_impact sample_message sample_stack evidence)a

  @doc false
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(incident, attrs) do
    incident
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:fingerprint, is: 64)
    |> validate_number(:count, greater_than: 0)
    |> unique_constraint(:fingerprint)
  end

  @doc false
  @spec status_changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def status_changeset(incident, attrs) do
    incident
    |> cast(attrs, [:status])
    |> validate_required([:status])
  end
end
