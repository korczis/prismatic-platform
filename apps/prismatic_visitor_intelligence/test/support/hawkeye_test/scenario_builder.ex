defmodule HawkeyeTest.ScenarioBuilder do
  @moduledoc """
  Builds complete test scenarios by combining all components.

  A scenario includes:
  - Company (from region provider)
  - Person (employee of company)
  - IP address (based on location type)
  - Visitor journey (browsing pattern)
  - Expected outcomes (for validation)

  ## Usage

      scenario = HawkeyeTest.ScenarioBuilder.build_scenario(
        region_code: "CZ",
        company_filter: [industry: "SaaS"],
        person_opts: [seniority: :c_level],
        journey_type: :high_intent,
        location_type: :corporate_office
      )

      # Or use pre-defined scenarios
      scenario = HawkeyeTest.ScenarioBuilder.avast_cto_high_intent()
  """

  alias HawkeyeTest.{RegionRegistry, Types}
  alias HawkeyeTest.Generators.{VisitorJourneyGenerator, IPSimulator}
  alias Types.TestScenario

  @doc """
  Build a custom test scenario.

  ## Options

  - `:region_code` - Region code (e.g., "CZ") (required)
  - `:company_filter` - Keyword list to filter companies (optional)
  - `:person_opts` - Options for person generation (optional)
  - `:journey_type` - Type of journey (default: :high_intent)
  - `:location_type` - IP location type (default: :corporate_office)
  - `:name` - Scenario name (optional)
  - `:description` - Scenario description (optional)
  """
  def build_scenario(opts) do
    region_code = Keyword.fetch!(opts, :region_code)
    company_filter = Keyword.get(opts, :company_filter, [])
    person_opts = Keyword.get(opts, :person_opts, [])
    journey_type = Keyword.get(opts, :journey_type, :high_intent)
    location_type = Keyword.get(opts, :location_type, :corporate_office)

    # Get company from region
    company = RegionRegistry.random_company(region_code, company_filter)

    # Generate person
    base_person = RegionRegistry.generate_person(region_code, person_opts)

    # Add job title and professional details
    person =
      base_person
      |> add_job_details(opts)
      |> add_company_email(company)

    # Generate IP address
    ip_address = IPSimulator.generate_ip(company, location_type: location_type)

    # Generate visitor journey
    journey =
      VisitorJourneyGenerator.generate(
        person: person,
        company: company,
        journey_type: journey_type,
        ip_address: ip_address
      )

    # Build scenario
    %TestScenario{
      name: Keyword.get(opts, :name, generate_scenario_name(company, person, journey_type)),
      description:
        Keyword.get(
          opts,
          :description,
          generate_scenario_description(company, person, journey_type)
        ),
      region_code: region_code,
      company: company,
      person: person,
      journey: journey,
      expected_company_match: true,
      expected_person_match: person.seniority in [:c_level, :vp, :director],
      expected_confidence: journey.expected_confidence,
      expected_status: journey.expected_status,
      assertions: build_assertions(company, person, journey),
      tags: build_tags(company, person, journey_type, location_type),
      priority: priority_for_scenario(person, journey_type)
    }
  end

  @doc """
  Build multiple scenarios for a region.

  ## Example

      scenarios = HawkeyeTest.ScenarioBuilder.build_scenarios(
        region_code: "CZ",
        count: 10,
        journey_types: [:high_intent, :evaluation]
      )
  """
  def build_scenarios(opts) do
    count = Keyword.get(opts, :count, 10)
    journey_types = Keyword.get(opts, :journey_types, [:high_intent, :evaluation, :casual_browse])

    for _ <- 1..count do
      journey_type = Enum.random(journey_types)
      location_type = Enum.random([:corporate_office, :home_office, :mobile])

      build_scenario(
        Keyword.merge(opts, journey_type: journey_type, location_type: location_type)
      )
    end
  end

  # ============================================================================
  # PRE-DEFINED SCENARIOS
  # ============================================================================

  @doc """
  Avast CTO looking for security tool (high-value scenario).
  """
  def avast_cto_high_intent do
    build_scenario(
      region_code: "CZ",
      company_filter: [name: "Avast"],
      person_opts: [gender: :male],
      journey_type: :high_intent,
      location_type: :corporate_office,
      name: "Avast CTO - High Intent Security Tool Evaluation",
      description: "CTO from Avast browsing from corporate network, high purchase intent"
    )
    |> override_person_details(
      title: "Chief Technology Officer",
      seniority: :c_level,
      department: :executive,
      decision_maker?: true
    )
  end

  @doc """
  Productboard PM from home office (medium confidence).
  """
  def productboard_pm_home_office do
    build_scenario(
      region_code: "CZ",
      company_filter: [name: "Productboard"],
      person_opts: [gender: :female],
      journey_type: :evaluation,
      location_type: :home_office,
      name: "Productboard PM - Home Office Evaluation",
      description: "Product Manager evaluating tool from home, residential IP"
    )
    |> override_person_details(
      title: "Senior Product Manager",
      seniority: :senior,
      department: :product,
      decision_maker?: true
    )
  end

  @doc """
  Junior developer via VPN (low confidence).
  """
  def junior_dev_vpn do
    build_scenario(
      region_code: "CZ",
      company_filter: [industry: "SaaS"],
      person_opts: [gender: :male],
      journey_type: :technical_research,
      location_type: :vpn,
      name: "Junior Dev - VPN Technical Research",
      description: "Junior developer researching via VPN, should have lower confidence"
    )
    |> override_person_details(
      title: "Junior Software Engineer",
      seniority: :junior,
      department: :engineering,
      decision_maker?: false
    )
  end

  @doc """
  Get all pre-defined scenarios.
  """
  def predefined_scenarios do
    [
      avast_cto_high_intent(),
      productboard_pm_home_office(),
      junior_dev_vpn()
    ]
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp add_job_details(person, opts) do
    # Generate job title if not provided
    title =
      Keyword.get_lazy(opts, :title, fn ->
        generate_title(opts[:seniority] || Enum.random([:senior, :mid, :junior]))
      end)

    seniority = infer_seniority(title)
    department = infer_department(title)

    %{
      person
      | title: title,
        seniority: seniority,
        department: department,
        decision_maker?: is_decision_maker?(seniority)
    }
  end

  defp add_company_email(person, company) do
    provider = RegionRegistry.get_provider!(company.region_code)

    email =
      provider.generate_email(
        person.first_name,
        person.last_name,
        company
      )

    %{person | email: email}
  end

  defp override_person_details(scenario, details) do
    updated_person = struct(scenario.person, details)
    %{scenario | person: updated_person}
  end

  defp generate_title(:c_level) do
    Enum.random(["CEO", "CTO", "CIO", "CISO", "COO"])
  end

  defp generate_title(:vp) do
    Enum.random([
      "VP of Engineering",
      "VP of Product",
      "VP of Sales",
      "VP of Marketing"
    ])
  end

  defp generate_title(:director) do
    Enum.random([
      "Director of Engineering",
      "Director of Product",
      "Engineering Director"
    ])
  end

  defp generate_title(:manager) do
    Enum.random([
      "Engineering Manager",
      "Product Manager",
      "Team Lead",
      "Technical Lead"
    ])
  end

  defp generate_title(:senior) do
    Enum.random([
      "Senior Software Engineer",
      "Senior Developer",
      "Staff Engineer",
      "Principal Engineer"
    ])
  end

  defp generate_title(:mid) do
    Enum.random([
      "Software Engineer",
      "Developer",
      "Backend Engineer",
      "Frontend Engineer"
    ])
  end

  defp generate_title(:junior) do
    Enum.random([
      "Junior Developer",
      "Associate Engineer",
      "Graduate Developer"
    ])
  end

  defp infer_seniority(title) do
    title_lower = String.downcase(title)

    cond do
      title_lower =~ ~r/\b(ceo|cto|cio|ciso|coo|chief)\b/ -> :c_level
      title_lower =~ ~r/\bvp\b/ -> :vp
      title_lower =~ ~r/\bdirector\b/ -> :director
      title_lower =~ ~r/\b(manager|lead)\b/ -> :manager
      title_lower =~ ~r/\b(senior|staff|principal)\b/ -> :senior
      title_lower =~ ~r/\b(junior|associate|graduate)\b/ -> :junior
      true -> :mid
    end
  end

  defp infer_department(title) do
    title_lower = String.downcase(title)

    cond do
      title_lower =~ ~r/\b(engineer|developer|tech|software)\b/ -> :engineering
      title_lower =~ ~r/\bproduct\b/ -> :product
      title_lower =~ ~r/\bsales\b/ -> :sales
      title_lower =~ ~r/\bmarketing\b/ -> :marketing
      title_lower =~ ~r/\b(ceo|coo|chief)\b/ -> :executive
      true -> :other
    end
  end

  defp is_decision_maker?(seniority) when seniority in [:c_level, :vp, :director], do: true
  defp is_decision_maker?(:manager), do: true
  defp is_decision_maker?(_), do: false

  defp generate_scenario_name(company, person, journey_type) do
    "#{company.name} - #{person.title || "Employee"} - #{journey_type}"
  end

  defp generate_scenario_description(company, person, journey_type) do
    journey_desc =
      case journey_type do
        :high_intent -> "high purchase intent"
        :evaluation -> "evaluating product"
        :technical_research -> "technical research"
        :casual_browse -> "casual browsing"
        :job_seeker -> "looking for job"
        :quick_check -> "quick visit"
        _ -> "unknown intent"
      end

    "#{person.title || "Employee"} from #{company.name}, #{journey_desc}"
  end

  defp build_assertions(company, person, journey) do
    [
      {:company_name, company.name},
      {:person_title, person.title},
      {:confidence_above, journey.expected_confidence - 0.10},
      {:status, journey.expected_status}
    ]
  end

  defp build_tags(company, person, journey_type, location_type) do
    [
      company.industry,
      to_string(company.size),
      to_string(person.seniority),
      to_string(journey_type),
      to_string(location_type),
      company.region_code
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp priority_for_scenario(person, journey_type) do
    cond do
      person.seniority == :c_level and journey_type == :high_intent -> :critical
      person.decision_maker? and journey_type in [:high_intent, :evaluation] -> :high
      journey_type in [:high_intent, :evaluation] -> :medium
      true -> :low
    end
  end
end
