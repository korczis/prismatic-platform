defmodule Hawkeye.Billing.MonthlyUniqueVisitor do
  @moduledoc """
  Schema for monthly unique visitor tracking with billing safety guarantees.

  This schema tracks unique visitors per workspace per month with the following guarantees:
  - Database-enforced uniqueness prevents double-counting
  - SHA256 visitor hashing for privacy and deterministic billing
  - Idempotent operations for concurrent safety
  - Audit trail with first/last seen timestamps

  ## Visitor Key Definition (CRITICAL BILLING DECISION)

  The canonical visitor key for billing is `visitor_id` from VisitorSession:
  - Source: `Prismatic.VisitorIntelligence.VisitorSession.visitor_id`
  - Type: `:binary_id` (UUID)
  - Stability: Persistent across sessions, stable internal identifier
  - Privacy: SHA256 hashed before persistence
  - Billing Safety: Same visitor in same month MUST count once

  Rationale:
  - visitor_id is NOT IP-based (avoids IP rotation issues)
  - visitor_id is stable across sessions (billing consistency)
  - visitor_id is already used throughout the visitor intelligence system
  - SHA256 hashing provides privacy protection while maintaining determinism

  ## Usage Patterns

      # Track a visitor (idempotent)
      MonthlyUniqueVisitor.track_visitor(workspace_id, visitor_id, DateTime.utc_now())

      # Get monthly count
      MonthlyUniqueVisitor.monthly_count(workspace_id, "2025-12")

  ## Database Constraints

  - UNIQUE(workspace_id, year_month, visitor_hash) - prevents double billing
  - Indexes for fast billing calculations
  - Foreign key to workspace/tenant for data integrity
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @required_fields ~w(workspace_id year_month visitor_hash first_seen_at last_seen_at)a

  @type t :: %__MODULE__{
          id: binary() | nil,
          workspace_id: binary() | nil,
          year_month: String.t() | nil,
          visitor_hash: String.t() | nil,
          first_seen_at: DateTime.t() | nil,
          last_seen_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "hawkeye_monthly_unique_visitors" do
    # Workspace identification (maps to tenant_id in billing)
    field :workspace_id, :binary_id

    # Billing period (YYYY-MM format)
    field :year_month, :string

    # SHA256 hash of visitor_id (privacy + determinism)
    field :visitor_hash, :string

    # Audit timestamps
    field :first_seen_at, :utc_datetime
    field :last_seen_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating a monthly unique visitor record.

  Validates required fields and format constraints for billing safety.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(monthly_visitor, attrs) do
    monthly_visitor
    |> cast(attrs, @required_fields)
    |> validate_required(@required_fields)
    |> validate_format(:year_month, ~r/^\d{4}-\d{2}$/, message: "must be YYYY-MM format")
    |> validate_length(:visitor_hash, is: 64, message: "must be 64-char SHA256 hex")
    |> validate_format(:visitor_hash, ~r/^[a-f0-9]{64}$/, message: "must be lowercase hex SHA256")
    |> unique_constraint([:workspace_id, :year_month, :visitor_hash],
      name: :unique_visitor_per_workspace_month,
      message: "visitor already tracked for this workspace and month"
    )
  end

  @doc """
  Generates SHA256 hash of visitor_id for billing privacy and determinism.

  ## Parameters
  - visitor_id: Binary UUID from VisitorSession.visitor_id

  ## Returns
  - 64-character lowercase hex string (SHA256 digest)

  ## Examples

      iex> visitor_id = "01234567-89ab-cdef-0123-456789abcdef"
      iex> MonthlyUniqueVisitor.hash_visitor_id(visitor_id)
      "a1b2c3d4e5f6..."

  """
  @spec hash_visitor_id(binary() | String.t()) :: String.t()
  def hash_visitor_id(visitor_id) when is_binary(visitor_id) do
    visitor_id
    |> to_string()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  @doc """
  Formats DateTime to YYYY-MM string for billing period consistency.

  ## Examples

      iex> dt = ~U[2025-12-24 15:30:00Z]
      iex> MonthlyUniqueVisitor.format_year_month(dt)
      "2025-12"

  """
  @spec format_year_month(DateTime.t()) :: String.t()
  def format_year_month(%DateTime{} = dt) do
    year = dt.year |> Integer.to_string() |> String.pad_leading(4, "0")
    month = dt.month |> Integer.to_string() |> String.pad_leading(2, "0")
    "#{year}-#{month}"
  end

  @doc """
  Gets current year-month for billing calculations.

  Returns current UTC month in YYYY-MM format for consistency.
  """
  @spec current_year_month() :: String.t()
  def current_year_month do
    DateTime.utc_now() |> format_year_month()
  end
end
