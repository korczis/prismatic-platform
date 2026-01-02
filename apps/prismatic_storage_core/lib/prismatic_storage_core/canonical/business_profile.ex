defmodule PrismaticStorageCore.Canonical.BusinessProfile do
  @moduledoc """
  Canonical business profile structure for OSINT data.

  Designed to handle business information from sources like podnikatel.cz,
  company registries, business directories, and other commercial databases.

  ## Structure

  This structure is optimized for:
  - Business intelligence gathering
  - Relationship mapping between businesses
  - Financial and legal status tracking
  - Geographic and operational analysis
  - Compliance and risk assessment
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  Address information with geographic coordinates.
  """
  @type address :: %{
          street: String.t() | nil,
          city: String.t() | nil,
          region: String.t() | nil,
          postal_code: String.t() | nil,
          country: String.t() | nil,
          country_code: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          formatted_address: String.t() | nil,
          address_type: :registered | :operational | :mailing | :other
        }

  @typedoc """
  Financial information and status.
  """
  @type financial_info :: %{
          registration_number: String.t() | nil,
          tax_id: String.t() | nil,
          vat_number: String.t() | nil,
          legal_form: String.t() | nil,
          capital: %{amount: Decimal.t() | nil, currency: String.t() | nil},
          financial_status: :active | :inactive | :suspended | :dissolved | :unknown,
          credit_rating: String.t() | nil,
          risk_score: float() | nil
        }

  @typedoc """
  Contact information structure.
  """
  @type contact_info :: %{
          phones: [%{number: String.t(), type: :main | :mobile | :fax | :other}],
          emails: [%{email: String.t(), type: :main | :support | :sales | :other}],
          websites: [%{url: String.t(), type: :main | :social | :ecommerce | :other}],
          social_media: [%{platform: String.t(), handle: String.t(), url: String.t()}]
        }

  @typedoc """
  Operational details and business metrics.
  """
  @type operational_info :: %{
          employee_count: non_neg_integer() | nil,
          employee_count_range: String.t() | nil,
          established_date: Date.t() | nil,
          industry_codes: [
            %{code: String.t(), classification: String.t(), description: String.t()}
          ],
          business_activities: [String.t()],
          certifications: [String.t()],
          licenses: [String.t()],
          subsidiaries: [String.t()],
          parent_company: String.t() | nil
        }

  @typedoc """
  Complete canonical business profile structure.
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

          # Business-specific fields
          business_name: String.t(),
          business_name_variants: [String.t()],
          trading_names: [String.t()],
          description: String.t() | nil,
          short_description: String.t() | nil,

          # Address and location
          addresses: [address()],
          primary_address: address() | nil,

          # Financial and legal
          financial_info: financial_info(),

          # Contact information
          contact_info: contact_info(),

          # Operational details
          operational_info: operational_info(),

          # Status tracking
          business_status: :active | :inactive | :suspended | :dissolved | :unknown,
          last_status_check: Canonical.timestamp() | nil,

          # Compliance and risk
          compliance_status: %{
            gdpr_compliant: boolean() | nil,
            sanctions_checked: boolean() | nil,
            aml_status: String.t() | nil,
            last_compliance_check: Canonical.timestamp() | nil
          },

          # Intelligence metadata
          intelligence_score: float(),
          data_completeness: float(),
          verification_status: :verified | :partial | :unverified | :disputed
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

    # Business-specific fields
    :business_name,
    :business_name_variants,
    :trading_names,
    :description,
    :short_description,
    :addresses,
    :primary_address,
    :financial_info,
    :contact_info,
    :operational_info,
    :business_status,
    :last_status_check,
    :compliance_status,
    :intelligence_score,
    :data_completeness,
    :verification_status
  ]

  @doc """
  Creates a new business profile from raw business data.

  ## Examples

      iex> data = %{
      ...>   business_name: "ACME Corp",
      ...>   registration_number: "12345678",
      ...>   address: "123 Main St, Prague"
      ...> }
      iex> {:ok, profile} = PrismaticStorageCore.Canonical.BusinessProfile.new(data)
      iex> profile.business_name
      "ACME Corp"
  """
  @spec new(map()) :: {:ok, t()} | {:error, String.t()}
  def new(raw_data) when is_map(raw_data) do
    with {:ok, normalized_data} <- normalize_business_data(raw_data) do
      build_profile(normalized_data)
    end
  end

  @doc """
  Updates an existing business profile with new data.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes update.

    iex> PrismaticStorageCore.Canonical.BusinessProfile.update(match_1, ~D[2024-01-01])
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.update(match_2, ~D[2024-01-02])
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.update(match_3, ~D[2024-01-03])
    result
  """
  def update(%__MODULE__{} = profile, updates) do
    with {:ok, normalized_updates} <- normalize_business_data(updates) do
      merge_profile_data(profile, normalized_updates)
    end
  end

  @doc """
  Calculates the intelligence score based on data completeness and quality.
  """
  @spec calculate_intelligence_score(t()) :: float()
  @doc """
  Calculates intelligence score.

    iex> PrismaticStorageCore.Canonical.BusinessProfile.calculate_intelligence_score(match_1)
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.calculate_intelligence_score(match_2)
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.calculate_intelligence_score(match_3)
    result
  """
  def calculate_intelligence_score(%__MODULE__{} = profile) do
    completeness = calculate_completeness(profile)
    quality = calculate_quality_score(profile)
    verification = verification_score(profile.verification_status)

    (completeness * 0.4 + quality * 0.4 + verification * 0.2)
    |> Float.round(3)
  end

  @doc """
  Extracts searchable content for full-text indexing.
  """
  @spec extract_searchable_content(t()) :: String.t()
  @doc """
  Executes extract searchable content.

    iex> PrismaticStorageCore.Canonical.BusinessProfile.extract_searchable_content(match_1)
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.extract_searchable_content(match_2)
    result

    iex> PrismaticStorageCore.Canonical.BusinessProfile.extract_searchable_content(match_3)
    result
  """
  def extract_searchable_content(%__MODULE__{} = profile) do
    [
      profile.business_name,
      profile.business_name_variants,
      profile.trading_names,
      profile.description,
      extract_address_text(profile.addresses),
      extract_contact_text(profile.contact_info),
      extract_industry_text(profile.operational_info)
    ]
    |> List.flatten()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
    |> String.trim()
  end

  # Private implementation functions

  defp normalize_business_data(raw_data) do
    # Normalize and validate business data structure
    # This would include data cleaning, format standardization, etc.
    {:ok, raw_data}
  end

  defp build_profile(normalized_data) do
    canonical_id = Canonical.generate_canonical_id("business", get_primary_key(normalized_data))

    profile = %__MODULE__{
      canonical_id: canonical_id,
      canonical_type: "business_profile",
      primary_key: get_primary_key(normalized_data),
      alternate_keys: get_alternate_keys(normalized_data),
      created_at: Canonical.new_timestamp(),
      updated_at: Canonical.new_timestamp(),
      version_info: Canonical.new_version_info(1, :create),
      sources: [build_source_attribution(normalized_data)],
      semantic_tags: build_semantic_tags(normalized_data),
      relationships: %{},
      storage_hints: build_storage_hints(),
      quality_metrics: %{},

      # Business-specific data
      business_name: Map.get(normalized_data, :business_name, ""),
      business_name_variants: Map.get(normalized_data, :business_name_variants, []),
      trading_names: Map.get(normalized_data, :trading_names, []),
      description: Map.get(normalized_data, :description),
      short_description: Map.get(normalized_data, :short_description),
      addresses: build_addresses(normalized_data),
      primary_address: build_primary_address(normalized_data),
      financial_info: build_financial_info(normalized_data),
      contact_info: build_contact_info(normalized_data),
      operational_info: build_operational_info(normalized_data),
      business_status: Map.get(normalized_data, :business_status, :unknown),
      last_status_check: Canonical.new_timestamp(),
      compliance_status: build_compliance_status(),
      intelligence_score: 0.0,
      data_completeness: 0.0,
      verification_status: :unverified
    }

    # Calculate derived metrics
    profile = %{
      profile
      | intelligence_score: calculate_intelligence_score(profile),
        data_completeness: calculate_completeness(profile),
        quality_metrics: calculate_quality_metrics(profile)
    }

    {:ok, profile}
  end

  defp merge_profile_data(existing_profile, _updates) do
    # Implement intelligent merging logic here
    # This would handle conflict resolution, version increments, etc.
    {:ok, existing_profile}
  end

  defp get_primary_key(data) do
    Map.get(data, :registration_number) ||
      Map.get(data, :tax_id) ||
      Map.get(data, :business_name) ||
      "unknown_#{:erlang.system_time(:millisecond)}"
  end

  defp get_alternate_keys(data) do
    [
      Map.get(data, :registration_number),
      Map.get(data, :tax_id),
      Map.get(data, :vat_number)
    ]
    |> Enum.filter(&is_binary/1)
  end

  defp build_source_attribution(data) do
    %{
      source_type: Map.get(data, :source_type, :crawler),
      source_id: Map.get(data, :source_id, "unknown"),
      source_url: Map.get(data, :source_url),
      confidence_score: Map.get(data, :confidence_score, 0.5),
      reliability_score: Map.get(data, :reliability_score, 0.5),
      collection_method: Map.get(data, :collection_method, "automated_crawler"),
      timestamp: Canonical.new_timestamp()
    }
  end

  defp build_semantic_tags(data) do
    content = "#{Map.get(data, :business_name, "")} #{Map.get(data, :description, "")}"
    categories = ["business", "company"] ++ Map.get(data, :industry_categories, [])
    Canonical.generate_semantic_tags(content, categories)
  end

  defp build_storage_hints do
    %{
      hot_data: true,
      cache_ttl: 3600,
      search_priority: :high,
      compression_level: :light
    }
  end

  defp build_addresses(data) do
    raw_addresses = Map.get(data, :addresses) || Map.get(data, :address) || []

    case raw_addresses do
      [] ->
        []

      [single_address] when is_binary(single_address) ->
        [parse_address_string(single_address)]

      [single_address] when is_map(single_address) ->
        [normalize_address_structure(single_address)]

      addresses when is_list(addresses) ->
        addresses
        |> Enum.map(&normalize_address_entry/1)
        |> Enum.reject(&is_nil/1)

      address when is_binary(address) ->
        [parse_address_string(address)]

      address when is_map(address) ->
        [normalize_address_structure(address)]

      _ ->
        []
    end
  end

  defp build_primary_address(data) do
    addresses = build_addresses(data)

    cond do
      Enum.empty?(addresses) ->
        nil

      # Look for primary address flag
      Enum.any?(addresses, &Map.get(&1, :is_primary)) ->
        Enum.find(addresses, &Map.get(&1, :is_primary))

      # Use headquarters/main office
      Enum.any?(
        addresses,
        &String.contains?(Map.get(&1, :type) || "", ["headquarters", "main", "office"])
      ) ->
        Enum.find(
          addresses,
          &String.contains?(Map.get(&1, :type) || "", ["headquarters", "main", "office"])
        )

      # Use first business/registered address
      Enum.any?(addresses, &(Map.get(&1, :type) in ["business", "registered", "commercial"])) ->
        Enum.find(addresses, &(Map.get(&1, :type) in ["business", "registered", "commercial"]))

      # Default to first address
      true ->
        List.first(addresses)
    end
  end

  defp build_financial_info(data) do
    %{
      revenue: extract_financial_value(data, [:revenue, :annual_revenue, :turnover]),
      profit: extract_financial_value(data, [:profit, :net_profit, :net_income]),
      assets: extract_financial_value(data, [:assets, :total_assets]),
      liabilities: extract_financial_value(data, [:liabilities, :total_liabilities]),
      equity: extract_financial_value(data, [:equity, :shareholder_equity]),
      employees:
        extract_numeric_value(data, [:employees, :employee_count, :staff_count, :workforce_size]),
      founded_year: extract_numeric_value(data, [:founded, :founded_year, :establishment_year]),
      fiscal_year_end: Map.get(data, :fiscal_year_end) || Map.get(data, :year_end),
      currency: Map.get(data, :currency) || Map.get(data, :base_currency) || "USD",
      financial_status: Map.get(data, :financial_status) || :unknown,
      credit_rating: Map.get(data, :credit_rating),
      last_financial_update:
        Map.get(data, :last_financial_update) || Map.get(data, :financial_timestamp)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp build_contact_info(data) do
    %{
      phone: extract_contact_value(data, [:phone, :telephone, :phone_number, :primary_phone]),
      fax: extract_contact_value(data, [:fax, :fax_number]),
      email: extract_contact_value(data, [:email, :primary_email, :contact_email]),
      website: extract_contact_value(data, [:website, :url, :web_address, :homepage]),
      linkedin: extract_contact_value(data, [:linkedin, :linkedin_url]),
      facebook: extract_contact_value(data, [:facebook, :facebook_url]),
      twitter: extract_contact_value(data, [:twitter, :twitter_handle]),
      instagram: extract_contact_value(data, [:instagram, :instagram_handle]),
      alternative_emails:
        extract_contact_list(data, [:alt_emails, :alternative_emails, :secondary_emails]),
      alternative_phones:
        extract_contact_list(data, [:alt_phones, :alternative_phones, :secondary_phones]),
      contact_person: Map.get(data, :contact_person) || Map.get(data, :primary_contact),
      support_email: Map.get(data, :support_email) || Map.get(data, :customer_support),
      sales_email: Map.get(data, :sales_email) || Map.get(data, :sales_contact)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) or v == [] end)
    |> Map.new()
  end

  defp build_operational_info(data) do
    %{
      industry:
        Map.get(data, :industry) || Map.get(data, :industry_code) ||
          Map.get(data, :primary_industry),
      sector: Map.get(data, :sector) || Map.get(data, :business_sector),
      business_type:
        Map.get(data, :business_type) || Map.get(data, :entity_type) ||
          Map.get(data, :company_type),
      legal_form: Map.get(data, :legal_form) || Map.get(data, :legal_structure),
      sic_code: Map.get(data, :sic_code) || Map.get(data, :standard_industrial_classification),
      naics_code:
        Map.get(data, :naics_code) || Map.get(data, :north_american_industry_classification),
      operating_status:
        Map.get(data, :operating_status) || Map.get(data, :business_status) || :active,
      registration_number:
        Map.get(data, :registration_number) || Map.get(data, :company_registration),
      tax_id: Map.get(data, :tax_id) || Map.get(data, :tax_identification_number),
      vat_number: Map.get(data, :vat_number) || Map.get(data, :vat_registration),
      trade_registry: Map.get(data, :trade_registry) || Map.get(data, :commercial_registry),
      licenses: extract_licenses_list(data),
      certifications: extract_certifications_list(data),
      operating_countries:
        extract_countries_list(data, [:countries, :operating_countries, :markets]),
      parent_company: Map.get(data, :parent_company) || Map.get(data, :parent_organization),
      subsidiaries: extract_subsidiaries_list(data),
      business_hours: Map.get(data, :business_hours) || Map.get(data, :operating_hours)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) or v == [] end)
    |> Map.new()
  end

  defp build_compliance_status, do: %{}

  defp calculate_completeness(_profile), do: 0.5
  defp calculate_quality_score(_profile), do: 0.5
  defp calculate_quality_metrics(_profile), do: %{}

  defp verification_score(:verified), do: 1.0
  defp verification_score(:partial), do: 0.7
  defp verification_score(:unverified), do: 0.3
  defp verification_score(:disputed), do: 0.1

  defp extract_address_text(_addresses), do: []
  defp extract_contact_text(_contact_info), do: []
  defp extract_industry_text(_operational_info), do: []

  # Helper functions for address processing
  defp normalize_address_entry(address) when is_binary(address), do: parse_address_string(address)

  defp normalize_address_entry(address) when is_map(address),
    do: normalize_address_structure(address)

  defp normalize_address_entry(_), do: nil

  defp parse_address_string(address_str) when is_binary(address_str) do
    %{
      full_address: String.trim(address_str),
      type: :business,
      is_primary: false,
      country: extract_country_from_string(address_str)
    }
  end

  defp normalize_address_structure(address_map) when is_map(address_map) do
    %{
      street: Map.get(address_map, :street) || Map.get(address_map, :address_line_1),
      street_2: Map.get(address_map, :street_2) || Map.get(address_map, :address_line_2),
      city: Map.get(address_map, :city) || Map.get(address_map, :locality),
      state: Map.get(address_map, :state) || Map.get(address_map, :region),
      postal_code: Map.get(address_map, :postal_code) || Map.get(address_map, :zip_code),
      country: Map.get(address_map, :country) || Map.get(address_map, :country_code),
      type: Map.get(address_map, :type) || :business,
      is_primary: Map.get(address_map, :is_primary) || false,
      full_address: Map.get(address_map, :full_address) || build_full_address_string(address_map)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_country_from_string(address_str) do
    cond do
      String.contains?(address_str, ["Czech Republic", "Czechia", "CZ"]) -> "CZ"
      String.contains?(address_str, ["Slovakia", "Slovak Republic", "SK"]) -> "SK"
      String.contains?(address_str, ["Germany", "Deutschland", "DE"]) -> "DE"
      String.contains?(address_str, ["Austria", "Österreich", "AT"]) -> "AT"
      String.contains?(address_str, ["Poland", "Polska", "PL"]) -> "PL"
      String.contains?(address_str, ["United States", "USA", "US"]) -> "US"
      true -> nil
    end
  end

  defp build_full_address_string(address_map) do
    [
      Map.get(address_map, :street),
      Map.get(address_map, :street_2),
      Map.get(address_map, :city),
      Map.get(address_map, :state),
      Map.get(address_map, :postal_code),
      Map.get(address_map, :country)
    ]
    |> Enum.filter(&(is_binary(&1) and String.length(&1) > 0))
    |> Enum.join(", ")
  end

  # Helper functions for financial data
  defp extract_financial_value(data, keys) when is_list(keys) do
    keys
    |> Enum.find_value(&extract_financial_value(data, &1))
  end

  defp extract_financial_value(data, key) when is_atom(key) do
    case Map.get(data, key) do
      value when is_number(value) -> value
      value when is_binary(value) -> parse_financial_string(value)
      _ -> nil
    end
  end

  defp parse_financial_string(str) when is_binary(str) do
    # Remove currency symbols and common formatting
    cleaned =
      str
      |> String.replace(~r/[$€£¥₹₽₴₸₿]/, "")
      |> String.replace(~r/[,\s]/, "")
      |> String.replace(".", "")

    case Float.parse(cleaned) do
      {value, ""} -> value
      _ -> nil
    end
  end

  defp extract_numeric_value(data, keys) when is_list(keys) do
    keys
    |> Enum.find_value(&extract_numeric_value(data, &1))
  end

  defp extract_numeric_value(data, key) when is_atom(key) do
    case Map.get(data, key) do
      value when is_integer(value) ->
        value

      value when is_binary(value) ->
        case Integer.parse(value) do
          {int_value, ""} -> int_value
          _ -> nil
        end

      _ ->
        nil
    end
  end

  # Helper functions for contact data
  defp extract_contact_value(data, keys) when is_list(keys) do
    keys
    |> Enum.find_value(&extract_contact_value(data, &1))
  end

  defp extract_contact_value(data, key) when is_atom(key) do
    value = Map.get(data, key)
    if is_binary(value) and value != "", do: String.trim(value), else: nil
  end

  defp extract_contact_list(data, keys) when is_list(keys) do
    keys
    |> Enum.find_value(&extract_contact_list(data, &1))
    |> case do
      list when is_list(list) -> list |> Enum.filter(&is_binary/1) |> Enum.map(&String.trim/1)
      _ -> []
    end
  end

  defp extract_contact_list(data, key) when is_atom(key) do
    case Map.get(data, key) do
      list when is_list(list) -> list
      _ -> nil
    end
  end

  # Helper functions for operational data
  defp extract_licenses_list(data) do
    (Map.get(data, :licenses) || Map.get(data, :business_licenses) || [])
    |> ensure_list()
    |> Enum.map(&normalize_license_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_certifications_list(data) do
    (Map.get(data, :certifications) || Map.get(data, :certificates) || [])
    |> ensure_list()
    |> Enum.map(&normalize_certification_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_countries_list(data, keys) when is_list(keys) do
    keys
    |> Enum.find_value(&Map.get(data, &1))
    |> ensure_list()
    |> Enum.filter(&is_binary/1)
  end

  defp extract_subsidiaries_list(data) do
    (Map.get(data, :subsidiaries) || Map.get(data, :subsidiary_companies) || [])
    |> ensure_list()
    |> Enum.map(&normalize_subsidiary_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp ensure_list(nil), do: []
  defp ensure_list(item) when not is_list(item), do: [item]
  defp ensure_list(list) when is_list(list), do: list

  defp normalize_license_entry(license) when is_binary(license), do: %{name: license}
  defp normalize_license_entry(license) when is_map(license), do: license
  defp normalize_license_entry(_), do: nil

  defp normalize_certification_entry(cert) when is_binary(cert), do: %{name: cert}
  defp normalize_certification_entry(cert) when is_map(cert), do: cert
  defp normalize_certification_entry(_), do: nil

  defp normalize_subsidiary_entry(sub) when is_binary(sub), do: %{name: sub}
  defp normalize_subsidiary_entry(sub) when is_map(sub), do: sub
  defp normalize_subsidiary_entry(_), do: nil
end
