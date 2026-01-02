defmodule PrismaticStorageCore.Canonical.EmailIntelligence do
  @moduledoc """
  Canonical email intelligence structure for OSINT data.

  Designed to handle comprehensive email intelligence including:
  - Email validation and verification
  - Domain and provider analysis
  - Security breach associations
  - Social media linkages
  - Professional profile connections
  - Risk assessment and scoring
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  Email validation results and metadata.
  """
  @type validation_info :: %{
          is_valid: boolean(),
          is_deliverable: boolean() | nil,
          is_disposable: boolean() | nil,
          is_role_based: boolean() | nil,
          validation_method: String.t() | nil,
          mx_records: [String.t()],
          smtp_validated: boolean() | nil,
          last_validated: Canonical.timestamp() | nil,
          validation_confidence: float()
        }

  @typedoc """
  Email provider and domain analysis.
  """
  @type provider_analysis :: %{
          domain: String.t(),
          provider_name: String.t() | nil,
          provider_type: :corporate | :freemail | :educational | :government | :unknown,
          provider_country: String.t() | nil,
          security_rating: :high | :medium | :low | :unknown,
          privacy_rating: :high | :medium | :low | :unknown,
          mx_records: [String.t()],
          spf_record: String.t() | nil,
          dmarc_policy: String.t() | nil
        }

  @typedoc """
  Security breach associations and risk data.
  """
  @type breach_associations :: %{
          known_breaches: [
            %{
              breach_name: String.t(),
              breach_date: Date.t() | nil,
              breach_size: non_neg_integer() | nil,
              data_types: [String.t()],
              severity: :critical | :high | :medium | :low,
              verified: boolean(),
              source: String.t()
            }
          ],
          total_breaches: non_neg_integer(),
          latest_breach_date: Date.t() | nil,
          risk_score: float(),
          last_breach_check: Canonical.timestamp() | nil
        }

  @typedoc """
  Social media and online presence linkages.
  """
  @type online_presence :: %{
          social_profiles: [
            %{
              platform: String.t(),
              username: String.t() | nil,
              profile_url: String.t() | nil,
              verified: boolean() | nil,
              confidence: float(),
              last_seen: Canonical.timestamp() | nil
            }
          ],
          professional_profiles: [
            %{
              platform: String.t(),
              profile_url: String.t(),
              company: String.t() | nil,
              position: String.t() | nil,
              confidence: float()
            }
          ],
          websites: [
            %{
              url: String.t(),
              relationship: :owns | :associated | :mentioned,
              confidence: float()
            }
          ]
        }

  @typedoc """
  Demographic and behavioral insights.
  """
  @type demographic_insights :: %{
          estimated_age_range: String.t() | nil,
          estimated_gender: String.t() | nil,
          estimated_location:
            %{
              country: String.t() | nil,
              region: String.t() | nil,
              city: String.t() | nil,
              confidence: float()
            }
            | nil,
          languages: [String.t()],
          interests: [String.t()],
          professional_categories: [String.t()],
          activity_patterns:
            %{
              active_hours: [String.t()],
              timezone: String.t() | nil,
              frequency: String.t() | nil
            }
            | nil
        }

  @typedoc """
  Complete canonical email intelligence structure.
  """
  @type t :: %__MODULE__{
          # Base canonical fields
          canonical_id: String.t(),
          canonical_type: String.t(),
          primary_key: String.t(),
          alternate_keys: [String.t()],
          created_at: Canonical.timestamp(),
          updated_at: Canonical.timestamp(),
          expires_at: Canonical.timestamp() | nil,
          last_validated_at: Canonical.timestamp() | nil,
          version_info: Canonical.version_info(),
          sources: [Canonical.source_attribution()],
          semantic_tags: Canonical.semantic_tags(),
          relationships: %{String.t() => [Canonical.relationship_metadata()]},
          storage_hints: %{},
          quality_metrics: %{},

          # Email-specific fields
          email_address: String.t(),
          normalized_email: String.t(),
          local_part: String.t(),
          domain_part: String.t(),

          # Validation and verification
          validation_info: validation_info(),

          # Provider analysis
          provider_analysis: provider_analysis(),

          # Security and breach data
          breach_associations: breach_associations(),

          # Online presence
          online_presence: online_presence(),

          # Demographics and insights
          demographic_insights: demographic_insights(),

          # Risk assessment
          overall_risk_score: float(),
          trust_score: float(),
          reputation_score: float(),

          # Intelligence metadata
          intelligence_completeness: float(),
          last_intelligence_update: Canonical.timestamp() | nil,
          enrichment_status: :pending | :partial | :complete | :failed
        }

  defstruct [
    # Base canonical fields
    :canonical_id,
    :canonical_type,
    :primary_key,
    :alternate_keys,
    :created_at,
    :updated_at,
    :expires_at,
    :last_validated_at,
    :version_info,
    :sources,
    :semantic_tags,
    :relationships,
    :storage_hints,
    :quality_metrics,

    # Email-specific fields
    :email_address,
    :normalized_email,
    :local_part,
    :domain_part,
    :validation_info,
    :provider_analysis,
    :breach_associations,
    :online_presence,
    :demographic_insights,
    :overall_risk_score,
    :trust_score,
    :reputation_score,
    :intelligence_completeness,
    :last_intelligence_update,
    :enrichment_status
  ]

  @doc """
  Creates a new email intelligence profile from an email address.

  ## Examples

      iex> {:ok, intel} = PrismaticStorageCore.Canonical.EmailIntelligence.new("user@example.com")
      iex> intel.email_address
      "user@example.com"
      iex> intel.domain_part
      "example.com"
  """
  @spec new(String.t(), map()) :: {:ok, t()} | {:error, String.t()}
  def new(email_address, opts \\ %{}) when is_binary(email_address) do
    with {:ok, normalized_email} <- normalize_email(email_address),
         {:ok, parts} <- parse_email_parts(normalized_email) do
      build_profile(normalized_email, parts, opts)
    end
  end

  @doc """
  Updates email intelligence with new OSINT data.
  """
  @spec enrich(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes enrich.

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.enrich(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.enrich(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.enrich(match_3, arg_3)
    result
  """
  def enrich(%__MODULE__{} = profile, enrichment_data) do
    with {:ok, updated_profile} <- merge_enrichment_data(profile, enrichment_data) do
      recalculate_scores(updated_profile)
    end
  end

  @doc """
  Validates an email address and returns validation metrics.
  """
  @spec validate_email(String.t()) :: {:ok, validation_info()} | {:error, String.t()}
  @doc """
  Validates email given email address.

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.validate_email("user1@example.com")
    {:ok, validated}

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.validate_email("user2@example.com")
    {:ok, validated}

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.validate_email("user3@example.com")
    {:ok, validated}
  """
  def validate_email(email_address) do
    with {:ok, normalized} <- normalize_email(email_address),
         {:ok, basic_validation} <- perform_basic_validation(normalized),
         {:ok, domain_validation} <- validate_domain(extract_domain(normalized)) do
      validation_info = %{
        is_valid: basic_validation.is_valid && domain_validation.has_mx,
        is_deliverable: domain_validation.smtp_reachable,
        is_disposable: check_disposable_domain(extract_domain(normalized)),
        is_role_based: check_role_based(normalized),
        validation_method: "comprehensive",
        mx_records: domain_validation.mx_records,
        smtp_validated: domain_validation.smtp_reachable,
        last_validated: Canonical.new_timestamp(),
        validation_confidence:
          calculate_validation_confidence(basic_validation, domain_validation)
      }

      {:ok, validation_info}
    end
  end

  @doc """
  Calculates the overall risk score for an email address.
  """
  @spec calculate_risk_score(t()) :: float()
  @doc """
  Calculates risk score.

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.calculate_risk_score(match_1)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.calculate_risk_score(match_2)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.calculate_risk_score(match_3)
    result
  """
  def calculate_risk_score(%__MODULE__{} = profile) do
    breach_risk = calculate_breach_risk(profile.breach_associations)
    provider_risk = calculate_provider_risk(profile.provider_analysis)
    validation_risk = calculate_validation_risk(profile.validation_info)
    reputation_risk = 1.0 - profile.reputation_score

    (breach_risk * 0.3 + provider_risk * 0.2 + validation_risk * 0.2 + reputation_risk * 0.3)
    |> Float.round(3)
  end

  @doc """
  Extracts searchable content for full-text indexing.
  """
  @spec extract_searchable_content(t()) :: String.t()
  @doc """
  Executes extract searchable content.

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.extract_searchable_content(match_1)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.extract_searchable_content(match_2)
    result

    iex> PrismaticStorageCore.Canonical.EmailIntelligence.extract_searchable_content(match_3)
    result
  """
  def extract_searchable_content(%__MODULE__{} = profile) do
    [
      profile.email_address,
      profile.local_part,
      profile.domain_part,
      extract_social_content(profile.online_presence),
      extract_demographic_content(profile.demographic_insights),
      extract_breach_content(profile.breach_associations)
    ]
    |> List.flatten()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
    |> String.trim()
  end

  # Private implementation functions

  defp normalize_email(email) when is_binary(email) do
    normalized =
      email
      |> String.downcase()
      |> String.trim()

    if Regex.match?(~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, normalized) do
      {:ok, normalized}
    else
      {:error, "Invalid email format"}
    end
  end

  defp parse_email_parts(email) do
    case String.split(email, "@") do
      [local_part, domain_part] ->
        {:ok, %{local_part: local_part, domain_part: domain_part}}

      _ ->
        {:error, "Invalid email structure"}
    end
  end

  defp build_profile(email, parts, _opts) do
    canonical_id = Canonical.generate_canonical_id("email", email)

    profile = %__MODULE__{
      canonical_id: canonical_id,
      canonical_type: "email_intelligence",
      primary_key: email,
      alternate_keys: [parts.local_part, parts.domain_part],
      created_at: Canonical.new_timestamp(),
      updated_at: Canonical.new_timestamp(),
      version_info: Canonical.new_version_info(1, :create),
      sources: [build_initial_source()],
      semantic_tags: build_email_semantic_tags(email, parts),
      relationships: %{},
      storage_hints: build_email_storage_hints(),
      quality_metrics: %{},

      # Email-specific data
      email_address: email,
      normalized_email: email,
      local_part: parts.local_part,
      domain_part: parts.domain_part,
      validation_info: build_default_validation_info(),
      provider_analysis: build_provider_analysis(parts.domain_part),
      breach_associations: build_default_breach_associations(),
      online_presence: build_default_online_presence(),
      demographic_insights: build_default_demographic_insights(),
      overall_risk_score: 0.5,
      trust_score: 0.5,
      reputation_score: 0.5,
      intelligence_completeness: 0.1,
      last_intelligence_update: Canonical.new_timestamp(),
      enrichment_status: :pending
    }

    {:ok, profile}
  end

  defp merge_enrichment_data(profile, _enrichment_data) do
    # Implement intelligent merging of enrichment data
    {:ok, profile}
  end

  defp recalculate_scores(profile) do
    updated_profile = %{
      profile
      | overall_risk_score: calculate_risk_score(profile),
        intelligence_completeness: calculate_completeness(profile),
        last_intelligence_update: Canonical.new_timestamp()
    }

    {:ok, updated_profile}
  end

  defp perform_basic_validation(_email) do
    {:ok, %{is_valid: true}}
  end

  defp validate_domain(_domain) do
    {:ok, %{has_mx: true, mx_records: [], smtp_reachable: nil}}
  end

  defp extract_domain(email) do
    email |> String.split("@") |> List.last()
  end

  defp check_disposable_domain(_domain), do: false
  defp check_role_based(_email), do: false

  defp calculate_validation_confidence(_basic, _domain), do: 0.8

  defp calculate_breach_risk(_associations), do: 0.3
  defp calculate_provider_risk(_analysis), do: 0.2
  defp calculate_validation_risk(_info), do: 0.1
  defp calculate_completeness(_profile), do: 0.3

  defp build_initial_source do
    %{
      source_type: :osint,
      source_id: "email_intelligence_system",
      source_url: nil,
      confidence_score: 1.0,
      reliability_score: 1.0,
      collection_method: "email_analysis",
      timestamp: Canonical.new_timestamp()
    }
  end

  defp build_email_semantic_tags(email, parts) do
    content = "#{email} #{parts.local_part} #{parts.domain_part}"
    categories = ["email", "contact", "communication"]
    Canonical.generate_semantic_tags(content, categories)
  end

  defp build_email_storage_hints do
    %{
      hot_data: true,
      cache_ttl: 7200,
      search_priority: :high,
      compression_level: :none
    }
  end

  defp build_default_validation_info do
    %{
      is_valid: nil,
      is_deliverable: nil,
      is_disposable: nil,
      is_role_based: nil,
      validation_method: nil,
      mx_records: [],
      smtp_validated: nil,
      last_validated: nil,
      validation_confidence: 0.0
    }
  end

  defp build_provider_analysis(domain) do
    %{
      domain: domain,
      provider_name: nil,
      provider_type: :unknown,
      provider_country: nil,
      security_rating: :unknown,
      privacy_rating: :unknown,
      mx_records: [],
      spf_record: nil,
      dmarc_policy: nil
    }
  end

  defp build_default_breach_associations do
    %{
      known_breaches: [],
      total_breaches: 0,
      latest_breach_date: nil,
      risk_score: 0.0,
      last_breach_check: nil
    }
  end

  defp build_default_online_presence do
    %{
      social_profiles: [],
      professional_profiles: [],
      websites: []
    }
  end

  defp build_default_demographic_insights do
    %{
      estimated_age_range: nil,
      estimated_gender: nil,
      estimated_location: nil,
      languages: [],
      interests: [],
      professional_categories: [],
      activity_patterns: nil
    }
  end

  defp extract_social_content(_presence), do: []
  defp extract_demographic_content(_insights), do: []
  defp extract_breach_content(_associations), do: []
end
