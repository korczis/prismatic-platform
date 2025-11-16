defmodule PrismaticOsintCore.Schemas.Finding do
  @moduledoc """
  Represents a single OSINT finding from a due diligence investigation.

  A Finding is a discrete piece of intelligence discovered during an investigation,
  with metadata about its source, confidence level, and risk assessment.

  ## Fields

  - `:id` - Unique identifier (UUID)
  - `:title` - Brief descriptive title (e.g., "Ownership Complexity")
  - `:snippet` - Detailed description or evidence excerpt
  - `:category` - Classification of the finding type
  - `:source_type` - Origin of the information
  - `:source_ref` - URL or reference to original source
  - `:risk_level` - Assessed risk severity
  - `:confidence` - Confidence in the finding accuracy (0.0 - 1.0)
  - `:metadata` - Provider-specific additional data
  - `:inserted_at` - Timestamp when finding was created

  ## Categories

  - `:identity` - Basic identity verification data
  - `:legal` - Legal status, registrations, compliance
  - `:financial` - Financial health, transactions, records
  - `:reputation` - Public perception, media coverage
  - `:technical` - Technical infrastructure analysis
  - `:relationships` - Connections, networks, affiliations
  - `:activity` - Business activities, operations

  ## Source Types

  - `:registry` - Official government or business registry
  - `:news` - News media coverage
  - `:social` - Social media platforms
  - `:tech_analysis` - Technical infrastructure analysis
  - `:court` - Court records and legal documents
  - `:financial_records` - Financial regulatory filings

  ## Risk Levels

  - `:low` - Informational, no significant concern
  - `:medium` - Notable issue requiring attention
  - `:high` - Serious issue requiring investigation
  - `:critical` - Deal-breaking issue requiring immediate action

  ## Examples

      iex> %PrismaticOsintCore.Schemas.Finding{
      ...>   id: "550e8400-e29b-41d4-a716-446655440000",
      ...>   title: "Post-Acquisition Ownership Complexity",
      ...>   snippet: "KB.cz acquired 100% ownership in October 2024...",
      ...>   category: :legal,
      ...>   source_type: :registry,
      ...>   source_ref: "https://ares.gov.cz/...",
      ...>   risk_level: :high,
      ...>   confidence: 0.95,
      ...>   metadata: %{ico: "24138819", acquisition_date: "2024-10-15"},
      ...>   inserted_at: ~U[2025-10-04 12:00:00Z]
      ...> }
  """

  @enforce_keys [:id, :title, :category, :risk_level, :confidence]

  @type category ::
          :identity
          | :legal
          | :financial
          | :reputation
          | :technical
          | :relationships
          | :activity

  @type source_type ::
          :registry
          | :news
          | :social
          | :tech_analysis
          | :court
          | :financial_records
          | :unknown

  @type risk_level :: :low | :medium | :high | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          title: String.t(),
          snippet: String.t() | nil,
          category: category(),
          source_type: source_type() | nil,
          source_ref: String.t() | nil,
          risk_level: risk_level(),
          confidence: float(),
          metadata: map(),
          inserted_at: DateTime.t()
        }

  defstruct [
    :id,
    :title,
    :snippet,
    :category,
    :source_type,
    :source_ref,
    :risk_level,
    :confidence,
    metadata: %{},
    inserted_at: nil
  ]

  @doc """
  Creates a new Finding with auto-generated ID and timestamp.

  ## Examples

      iex> PrismaticOsintCore.Schemas.Finding.new(
      ...>   title: "Company Active",
      ...>   category: :legal,
      ...>   risk_level: :low,
      ...>   confidence: 1.0
      ...> )
      %Prismatic.OSINT.Finding{id: "...", title: "Company Active", ...}
  """
  @spec new(keyword()) :: t()
  def new(attrs) do
    attrs
    |> Enum.into(%{})
    |> Map.put_new(:id, Ecto.UUID.generate())
    |> Map.put_new(:inserted_at, DateTime.utc_now())
    |> then(&struct!(__MODULE__, &1))
  end

  @doc """
  Validates that a Finding struct has all required fields and valid values.

  ## Examples

      iex> finding = %Prismatic.OSINT.Finding{
      ...>   id: "123",
      ...>   title: "Test",
      ...>   category: :legal,
      ...>   risk_level: :low,
      ...>   confidence: 0.8
      ...> }
      iex> PrismaticOsintCore.Schemas.Finding.valid?(finding)
      true

      iex> PrismaticOsintCore.Schemas.Finding.valid?(%Prismatic.OSINT.Finding{
      ...>   id: "123",
      ...>   title: "Test",
      ...>   category: :legal,
      ...>   risk_level: :low,
      ...>   confidence: 1.5
      ...> })
      false
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = finding) do
    finding.id != nil and
      finding.title != nil and
      finding.category in [
        :identity,
        :legal,
        :financial,
        :reputation,
        :technical,
        :relationships,
        :activity
      ] and
      finding.risk_level in [:low, :medium, :high, :critical] and
      is_float(finding.confidence) and
      finding.confidence >= 0.0 and
      finding.confidence <= 1.0
  end

  def valid?(_), do: false

  @doc """
  Converts finding to a map suitable for JSON serialization.

  ## Examples

      iex> finding = Prismatic.OSINT.Finding.new(
      ...>   title: "Test",
      ...>   category: :legal,
      ...>   risk_level: :low,
      ...>   confidence: 0.9
      ...> )
      iex> PrismaticOsintCore.Schemas.Finding.to_map(finding)
      %{
        id: "...",
        title: "Test",
        category: "legal",
        risk_level: "low",
        confidence: 0.9,
        ...
      }
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = finding) do
    %{
      id: finding.id,
      title: finding.title,
      snippet: finding.snippet,
      category: to_string(finding.category),
      source_type: finding.source_type && to_string(finding.source_type),
      source_ref: finding.source_ref,
      risk_level: to_string(finding.risk_level),
      confidence: finding.confidence,
      metadata: finding.metadata,
      inserted_at: finding.inserted_at
    }
  end

  @doc """
  Returns a human-readable risk badge color for UI display.

  ## Examples

      iex> PrismaticOsintCore.Schemas.Finding.risk_badge_color(:critical)
      "red"

      iex> PrismaticOsintCore.Schemas.Finding.risk_badge_color(:low)
      "green"
  """
  @spec risk_badge_color(risk_level()) :: String.t()
  def risk_badge_color(:critical), do: "red"
  def risk_badge_color(:high), do: "orange"
  def risk_badge_color(:medium), do: "yellow"
  def risk_badge_color(:low), do: "green"

  @doc """
  Returns a human-readable category label for UI display.

  ## Examples

      iex> PrismaticOsintCore.Schemas.Finding.category_label(:legal)
      "Legal & Compliance"

      iex> PrismaticOsintCore.Schemas.Finding.category_label(:reputation)
      "Reputation & Media"
  """
  @spec category_label(category()) :: String.t()
  def category_label(:identity), do: "Identity & Registration"
  def category_label(:legal), do: "Legal & Compliance"
  def category_label(:financial), do: "Financial Health"
  def category_label(:reputation), do: "Reputation & Media"
  def category_label(:technical), do: "Technical Infrastructure"
  def category_label(:relationships), do: "Relationships & Networks"
  def category_label(:activity), do: "Business Activities"
end
