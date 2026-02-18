defmodule PrismaticNexus.Entity.Evidence do
  @moduledoc """
  Evidence chain for entity provenance tracking.

  Every piece of data in a Canonical entity is backed by one or more Evidence
  records that trace the data back to its original source. This provides
  complete auditability and supports confidence computation.

  ## Evidence Properties

  - `id` - Unique evidence identifier (UUID v4)
  - `source_adapter` - Name of the OSINT adapter that produced this evidence
  - `source_category` - Category of the source (czech, global, sanctions, etc.)
  - `source_url` - Original URL or API endpoint
  - `retrieved_at` - When the data was retrieved
  - `confidence` - Source-specific confidence (0.0-1.0)
  - `raw_data` - Original unprocessed data from the source
  - `extracted_fields` - Fields extracted from raw data
  - `transformation_log` - Record of transformations applied
  - `ttl_seconds` - Time-to-live before evidence is considered stale
  - `metadata` - Additional metadata

  ## Confidence Levels

  - `0.95-1.0` - Official government registries (ARES, Justice, etc.)
  - `0.80-0.94` - Established commercial databases (Shodan, VirusTotal, etc.)
  - `0.60-0.79` - Social media and web scraping
  - `0.40-0.59` - Inferred or derived data
  - `0.00-0.39` - Unverified or low-quality sources

  ## Examples

      evidence = Evidence.new(
        source_adapter: "czech_ares",
        source_category: :czech,
        source_url: "https://ares.gov.cz/...",
        retrieved_at: DateTime.utc_now(),
        confidence: 0.98,
        raw_data: %{nazev: "Navigara AI s.r.o.", ico: "21893641"}
      )

      Evidence.valid?(evidence)
      # => true

      Evidence.stale?(evidence, 86_400)
      # => false (if less than 24h old)
  """

  @type source_category ::
          :czech | :global | :sanctions | :eu | :uk | :us | :universal | :derived

  @type t :: %__MODULE__{
          id: String.t(),
          source_adapter: String.t(),
          source_category: source_category(),
          source_url: String.t() | nil,
          retrieved_at: DateTime.t(),
          confidence: float(),
          raw_data: map(),
          extracted_fields: map(),
          transformation_log: [String.t()],
          ttl_seconds: non_neg_integer(),
          metadata: map()
        }

  @enforce_keys [:id, :source_adapter, :source_category, :retrieved_at, :confidence]
  defstruct [
    :id,
    :source_adapter,
    :source_category,
    :source_url,
    :retrieved_at,
    confidence: 0.0,
    raw_data: %{},
    extracted_fields: %{},
    transformation_log: [],
    ttl_seconds: 86_400,
    metadata: %{}
  ]

  @supported_categories [:czech, :global, :sanctions, :eu, :uk, :us, :universal, :derived]

  @default_ttl 86_400

  @doc """
  Creates a new Evidence record with auto-generated UUID.

  ## Parameters (keyword list)

  - `:source_adapter` - (required) Name of the OSINT adapter
  - `:source_category` - (required) Category atom
  - `:retrieved_at` - (optional) Defaults to `DateTime.utc_now()`
  - `:confidence` - (required) Confidence score 0.0-1.0
  - `:source_url` - (optional) Source URL
  - `:raw_data` - (optional) Raw source data map
  - `:extracted_fields` - (optional) Extracted field map
  - `:ttl_seconds` - (optional) TTL in seconds (default: 86400)
  - `:metadata` - (optional) Additional metadata

  ## Returns

  `%Evidence{}` struct

  ## Examples

      evidence = Evidence.new(
        source_adapter: "czech_ares",
        source_category: :czech,
        confidence: 0.98
      )
  """
  @spec new(keyword()) :: t()
  def new(attrs) when is_list(attrs) do
    %__MODULE__{
      id: generate_id(),
      source_adapter: Keyword.fetch!(attrs, :source_adapter),
      source_category: Keyword.fetch!(attrs, :source_category),
      source_url: Keyword.get(attrs, :source_url),
      retrieved_at: Keyword.get(attrs, :retrieved_at, DateTime.utc_now()),
      confidence: Keyword.fetch!(attrs, :confidence),
      raw_data: Keyword.get(attrs, :raw_data, %{}),
      extracted_fields: Keyword.get(attrs, :extracted_fields, %{}),
      transformation_log: Keyword.get(attrs, :transformation_log, []),
      ttl_seconds: Keyword.get(attrs, :ttl_seconds, @default_ttl),
      metadata: Keyword.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Validates an evidence record for completeness and correctness.
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = evidence) do
    is_binary(evidence.id) and
      byte_size(evidence.id) > 0 and
      is_binary(evidence.source_adapter) and
      byte_size(evidence.source_adapter) > 0 and
      evidence.source_category in @supported_categories and
      is_number(evidence.confidence) and
      evidence.confidence >= 0.0 and
      evidence.confidence <= 1.0 and
      not is_nil(evidence.retrieved_at)
  end

  def valid?(_), do: false

  @doc """
  Checks if evidence has expired based on its TTL.
  """
  @spec stale?(t()) :: boolean()
  def stale?(%__MODULE__{} = evidence) do
    stale?(evidence, evidence.ttl_seconds)
  end

  @doc """
  Checks if evidence is older than the given number of seconds.
  """
  @spec stale?(t(), non_neg_integer()) :: boolean()
  def stale?(%__MODULE__{retrieved_at: retrieved_at}, max_age_seconds) when not is_nil(retrieved_at) do
    DateTime.diff(DateTime.utc_now(), retrieved_at, :second) > max_age_seconds
  end

  def stale?(%__MODULE__{}, _max_age_seconds), do: true

  @doc """
  Returns the age of the evidence in seconds.
  """
  @spec age_seconds(t()) :: non_neg_integer()
  def age_seconds(%__MODULE__{retrieved_at: retrieved_at}) when not is_nil(retrieved_at) do
    DateTime.utc_now() |> DateTime.diff(retrieved_at, :second) |> max(0)
  end

  def age_seconds(%__MODULE__{}), do: 0

  @doc """
  Returns the list of supported source categories.
  """
  @spec supported_categories() :: [source_category()]
  def supported_categories, do: @supported_categories

  @doc """
  Converts evidence to a JSON-serializable map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = evidence) do
    %{
      id: evidence.id,
      source_adapter: evidence.source_adapter,
      source_category: Atom.to_string(evidence.source_category),
      source_url: evidence.source_url,
      retrieved_at: DateTime.to_iso8601(evidence.retrieved_at),
      confidence: evidence.confidence,
      raw_data: evidence.raw_data,
      extracted_fields: evidence.extracted_fields,
      transformation_log: evidence.transformation_log,
      ttl_seconds: evidence.ttl_seconds,
      metadata: evidence.metadata
    }
  end

  @doc """
  Returns the confidence tier label for a given confidence value.
  """
  @spec confidence_tier(float()) :: String.t()
  def confidence_tier(confidence) when confidence >= 0.95, do: "official_registry"
  def confidence_tier(confidence) when confidence >= 0.80, do: "commercial_database"
  def confidence_tier(confidence) when confidence >= 0.60, do: "web_scraping"
  def confidence_tier(confidence) when confidence >= 0.40, do: "derived"
  def confidence_tier(_confidence), do: "unverified"

  # -- Private Functions --

  @spec generate_id() :: String.t()
  defp generate_id do
    binary = :crypto.strong_rand_bytes(16)

    binary
    |> Base.encode16(case: :lower)
    |> then(fn hex ->
      <<a::binary-size(8), b::binary-size(4), _::binary-size(1), c::binary-size(3), _::binary-size(1), d::binary-size(3),
        e::binary-size(12)>> = hex

      "#{a}-#{b}-4#{c}-a#{d}-#{e}"
    end)
  end
end
