defmodule HawkeyeTest.RegionRegistry do
  @moduledoc """
  Auto-discovers and manages region providers.

  Automatically scans for modules implementing `HawkeyeTest.RegionProvider`
  behaviour and provides a unified API for accessing region-specific data.

  ## Usage

      # List all available regions
      regions = HawkeyeTest.RegionRegistry.list_regions()
      # => ["CZ", "SK", "DE", "US"]

      # Get specific provider
      provider = HawkeyeTest.RegionRegistry.get_provider("CZ")
      # => HawkeyeTest.Regions.CzechRepublic

      # Get company data from specific region
      companies = HawkeyeTest.RegionRegistry.get_companies("CZ", industry: "SaaS")

      # Generate test scenarios across multiple regions
      scenarios = HawkeyeTest.RegionRegistry.generate_scenarios(
        regions: ["CZ", "SK"],
        count_per_region: 10
      )
  """

  require Logger

  @region_provider_modules [
    HawkeyeTest.Regions.CzechRepublic
    # HawkeyeTest.Regions.Slovakia,
    # HawkeyeTest.Regions.Germany,
    # HawkeyeTest.Regions.UnitedStates
  ]

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  List all available region codes.

  ## Example

      iex> HawkeyeTest.RegionRegistry.list_regions()
      ["CZ", "SK", "DE", "US"]
  """
  def list_regions do
    providers()
    |> Enum.map(& &1.region_code())
    |> Enum.sort()
  end

  @doc """
  List all region providers with metadata.

  ## Example

      iex> HawkeyeTest.RegionRegistry.list_providers()
      [
        %{
          code: "CZ",
          name: "Czech Republic",
          module: HawkeyeTest.Regions.CzechRepublic,
          locale: "cs",
          currency: "CZK"
        },
        ...
      ]
  """
  def list_providers do
    providers()
    |> Enum.map(fn provider ->
      %{
        code: provider.region_code(),
        name: provider.region_name(),
        module: provider,
        locale: provider.locale(),
        currency: provider.currency(),
        timezone: provider.timezone()
      }
    end)
    |> Enum.sort_by(& &1.code)
  end

  @doc """
  Get provider module for specific region code.

  ## Example

      iex> HawkeyeTest.RegionRegistry.get_provider("CZ")
      HawkeyeTest.Regions.CzechRepublic

      iex> HawkeyeTest.RegionRegistry.get_provider("XX")
      {:error, :region_not_found}
  """
  def get_provider(region_code) when is_binary(region_code) do
    region_code = String.upcase(region_code)

    providers()
    |> Enum.find({:error, :region_not_found}, fn provider ->
      provider.region_code() == region_code
    end)
  end

  @doc """
  Get provider! - raises if region not found.
  """
  def get_provider!(region_code) do
    case get_provider(region_code) do
      {:error, :region_not_found} ->
        raise ArgumentError, "Region #{region_code} not found. Available: #{inspect(list_regions())}"

      provider ->
        provider
    end
  end

  @doc """
  Validate all region providers.

  Ensures each provider has all required data files.

  ## Example

      iex> HawkeyeTest.RegionRegistry.validate_all()
      %{
        valid: ["CZ", "SK"],
        invalid: [{"DE", ["Missing companies.yaml"]}]
      }
  """
  def validate_all do
    results =
      providers()
      |> Enum.map(fn provider ->
        case provider.validate() do
          :ok -> {:valid, provider.region_code()}
          {:error, errors} -> {:invalid, {provider.region_code(), errors}}
        end
      end)

    valid = for {:valid, code} <- results, do: code
    invalid = for {:invalid, data} <- results, do: data

    %{
      valid: valid,
      invalid: invalid,
      total: length(results),
      valid_count: length(valid),
      invalid_count: length(invalid)
    }
  end

  # ============================================================================
  # CONVENIENCE API - Region-agnostic data access
  # ============================================================================

  @doc """
  Get companies from specific region.

  ## Example

      companies = HawkeyeTest.RegionRegistry.get_companies("CZ",
        industry: "SaaS",
        size: :enterprise,
        limit: 10
      )
  """
  def get_companies(region_code, opts \\ []) do
    provider = get_provider!(region_code)
    provider.get_companies(opts)
  end

  @doc """
  Get a random company from specific region.
  """
  def random_company(region_code, opts \\ []) do
    provider = get_provider!(region_code)
    provider.random_company(opts)
  end

  @doc """
  Generate a person from specific region.
  """
  def generate_person(region_code, opts \\ []) do
    provider = get_provider!(region_code)
    provider.generate_person(opts)
  end

  @doc """
  Get IP ranges for a company.
  """
  def get_ip_ranges(region_code, company) do
    provider = get_provider!(region_code)
    provider.get_ip_ranges(company)
  end

  @doc """
  Generate test scenarios across one or more regions.

  ## Example

      scenarios = HawkeyeTest.RegionRegistry.generate_scenarios(
        regions: ["CZ", "SK"],
        count_per_region: 5,
        journey_types: [:high_intent, :evaluation]
      )

      # Returns 10 scenarios (5 per region)
  """
  def generate_scenarios(opts \\ []) do
    regions = Keyword.get(opts, :regions, list_regions())
    count_per_region = Keyword.get(opts, :count_per_region, 10)
    journey_types = Keyword.get(opts, :journey_types, [:high_intent, :evaluation, :casual_browse])

    for region_code <- regions,
        _ <- 1..count_per_region do
      provider = get_provider!(region_code)
      company = provider.random_company()
      person = provider.generate_person()
      journey_type = Enum.random(journey_types)

      # Build scenario using HawkeyeTest.ScenarioBuilder
      HawkeyeTest.ScenarioBuilder.build_scenario(
        region_code: region_code,
        company: company,
        person: person,
        journey_type: journey_type
      )
    end
  end

  # ============================================================================
  # STATISTICS
  # ============================================================================

  @doc """
  Get statistics about available test data across all regions.

  ## Example

      iex> HawkeyeTest.RegionRegistry.statistics()
      %{
        total_regions: 4,
        total_companies: 250,
        companies_by_region: %{
          "CZ" => 80,
          "SK" => 50,
          "DE" => 70,
          "US" => 50
        },
        industries: ["SaaS", "E-commerce", "Fintech", "Cybersecurity"],
        total_ip_ranges: 1200
      }
  """
  def statistics do
    all_providers = providers()

    companies_by_region =
      all_providers
      |> Enum.map(fn provider ->
        {provider.region_code(), length(provider.get_companies())}
      end)
      |> Enum.into(%{})

    all_industries =
      all_providers
      |> Enum.flat_map(& &1.industries())
      |> Enum.uniq()
      |> Enum.sort()

    %{
      total_regions: length(all_providers),
      total_companies: Enum.sum(Map.values(companies_by_region)),
      companies_by_region: companies_by_region,
      industries: all_industries,
      regions: list_providers()
    }
  end

  # ============================================================================
  # PRIVATE - Auto-discovery
  # ============================================================================

  defp providers do
    @region_provider_modules
    |> Enum.filter(&provider_available?/1)
  end

  defp provider_available?(module) do
    Code.ensure_loaded?(module) &&
      function_exported?(module, :region_code, 0)
  rescue
    _error -> false
  end
end
