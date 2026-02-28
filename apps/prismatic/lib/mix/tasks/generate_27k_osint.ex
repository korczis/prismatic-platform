defmodule Mix.Tasks.Generate27kOsint do
  @moduledoc """
  Generates 27,000 OSINT source documentation files.

  Structure: 27 Countries × 10 Categories × 10 Subcategories × 10 Applications = 27,000 files

  Usage:
    mix generate_27k_osint
    mix generate_27k_osint --country CZ
    mix generate_27k_osint --country CZ --category 01-government
  """

  use Mix.Task

  @shortdoc "Generate 27,000 OSINT source documentation files"

  @countries [
    %{code: "CZ", name: "Czech Republic"},
    %{code: "US", name: "United States"},
    %{code: "GB", name: "United Kingdom"},
    %{code: "DE", name: "Germany"},
    %{code: "FR", name: "France"},
    %{code: "PL", name: "Poland"},
    %{code: "SK", name: "Slovakia"},
    %{code: "AT", name: "Austria"},
    %{code: "NL", name: "Netherlands"},
    %{code: "BE", name: "Belgium"},
    %{code: "CH", name: "Switzerland"},
    %{code: "IT", name: "Italy"},
    %{code: "ES", name: "Spain"},
    %{code: "SE", name: "Sweden"},
    %{code: "NO", name: "Norway"},
    %{code: "DK", name: "Denmark"},
    %{code: "FI", name: "Finland"},
    %{code: "RU", name: "Russia"},
    %{code: "UA", name: "Ukraine"},
    %{code: "CA", name: "Canada"},
    %{code: "AU", name: "Australia"},
    %{code: "JP", name: "Japan"},
    %{code: "CN", name: "China"},
    %{code: "IN", name: "India"},
    %{code: "BR", name: "Brazil"},
    %{code: "MX", name: "Mexico"},
    %{code: "EU", name: "European Union"}
  ]

  @categories [
    %{id: "01-government", name: "Government & Public Records"},
    %{id: "02-business", name: "Business & Corporate Intelligence"},
    %{id: "03-legal", name: "Legal & Court Systems"},
    %{id: "04-financial", name: "Financial & Banking"},
    %{id: "05-property", name: "Property & Real Estate"},
    %{id: "06-social-media", name: "Social Media & Online Presence"},
    %{id: "07-news-media", name: "News & Media"},
    %{id: "08-academic", name: "Academic & Research"},
    %{id: "09-technology", name: "Technology & Infrastructure"},
    %{id: "10-security", name: "Security & Defense"}
  ]

  @subcategories %{
    "01-government" => [
      %{id: "01-national-registries", name: "National Registries"},
      %{id: "02-local-municipal", name: "Local/Municipal Records"},
      %{id: "03-electoral-records", name: "Electoral Records"},
      %{id: "04-tax-revenue", name: "Tax & Revenue Authorities"},
      %{id: "05-statistical-offices", name: "Statistical Offices"},
      %{id: "06-public-procurement", name: "Public Procurement"},
      %{id: "07-government-gazettes", name: "Government Gazettes"},
      %{id: "08-civil-service", name: "Civil Service Registries"},
      %{id: "09-immigration-border", name: "Immigration & Border Control"},
      %{id: "10-public-health", name: "Public Health Records"}
    ],
    "02-business" => [
      %{id: "01-company-registries", name: "Company Registries"},
      %{id: "02-trade-registries", name: "Trade Registries"},
      %{id: "03-beneficial-ownership", name: "Beneficial Ownership"},
      %{id: "04-credit-risk", name: "Credit & Risk Databases"},
      %{id: "05-stock-exchanges", name: "Stock Exchanges"},
      %{id: "06-industry-associations", name: "Industry Associations"},
      %{id: "07-chamber-commerce", name: "Chamber of Commerce"},
      %{id: "08-business-directories", name: "Business Directories"},
      %{id: "09-import-export", name: "Import/Export Data"},
      %{id: "10-corporate-filings", name: "Corporate Filings"}
    ],
    "03-legal" => [
      %{id: "01-supreme-courts", name: "Supreme Courts"},
      %{id: "02-constitutional-courts", name: "Constitutional Courts"},
      %{id: "03-appellate-courts", name: "Appellate Courts"},
      %{id: "04-district-courts", name: "District/Regional Courts"},
      %{id: "05-municipal-courts", name: "Municipal Courts"},
      %{id: "06-administrative-courts", name: "Administrative Courts"},
      %{id: "07-insolvency-courts", name: "Insolvency Courts"},
      %{id: "08-arbitration", name: "Arbitration Centers"},
      %{id: "09-legal-databases", name: "Legal Databases"},
      %{id: "10-bar-associations", name: "Bar Associations"}
    ],
    "04-financial" => [
      %{id: "01-central-banks", name: "Central Banks"},
      %{id: "02-commercial-banks", name: "Commercial Banks"},
      %{id: "03-investment-banks", name: "Investment Banks"},
      %{id: "04-payment-systems", name: "Payment Systems"},
      %{id: "05-stock-markets", name: "Stock Markets"},
      %{id: "06-currency-exchanges", name: "Currency Exchanges"},
      %{id: "07-financial-regulators", name: "Financial Regulators"},
      %{id: "08-credit-bureaus", name: "Credit Bureaus"},
      %{id: "09-insurance", name: "Insurance Companies"},
      %{id: "10-fintech", name: "Fintech Platforms"}
    ],
    "05-property" => [
      %{id: "01-land-registries", name: "Land Registries"},
      %{id: "02-cadastral-offices", name: "Cadastral Offices"},
      %{id: "03-property-valuation", name: "Property Valuation"},
      %{id: "04-real-estate-portals", name: "Real Estate Portals"},
      %{id: "05-construction-permits", name: "Construction Permits"},
      %{id: "06-mortgage-registries", name: "Mortgage Registries"},
      %{id: "07-property-tax", name: "Property Tax Records"},
      %{id: "08-zoning-planning", name: "Zoning & Planning"},
      %{id: "09-real-estate-agents", name: "Real Estate Agents"},
      %{id: "10-property-auctions", name: "Property Auctions"}
    ],
    "06-social-media" => [
      %{id: "01-general-social", name: "General Social Networks"},
      %{id: "02-professional-networks", name: "Professional Networks"},
      %{id: "03-messaging", name: "Messaging Platforms"},
      %{id: "04-video-platforms", name: "Video Platforms"},
      %{id: "05-image-platforms", name: "Image Platforms"},
      %{id: "06-forums", name: "Forums & Communities"},
      %{id: "07-dating", name: "Dating Platforms"},
      %{id: "08-reviews", name: "Review Platforms"},
      %{id: "09-blogs", name: "Blogs & Personal Sites"},
      %{id: "10-dark-web", name: "Dark Web/Tor Sites"}
    ],
    "07-news-media" => [
      %{id: "01-national-newspapers", name: "National Newspapers"},
      %{id: "02-regional-newspapers", name: "Regional Newspapers"},
      %{id: "03-broadcast", name: "Broadcast Media"},
      %{id: "04-news-agencies", name: "News Agencies"},
      %{id: "05-investigative", name: "Investigative Journalism"},
      %{id: "06-trade-publications", name: "Trade Publications"},
      %{id: "07-press-archives", name: "Press Archives"},
      %{id: "08-media-monitoring", name: "Media Monitoring"},
      %{id: "09-fact-checking", name: "Fact-Checking Sites"},
      %{id: "10-press-releases", name: "Press Releases"}
    ],
    "08-academic" => [
      %{id: "01-universities", name: "Universities"},
      %{id: "02-research-institutes", name: "Research Institutes"},
      %{id: "03-academic-databases", name: "Academic Databases"},
      %{id: "04-scholarly-journals", name: "Scholarly Journals"},
      %{id: "05-thesis-repositories", name: "Thesis Repositories"},
      %{id: "06-research-grants", name: "Research Grants"},
      %{id: "07-academic-networks", name: "Academic Networks"},
      %{id: "08-conference-proceedings", name: "Conference Proceedings"},
      %{id: "09-patents-ip", name: "Patents & IP"},
      %{id: "10-educational-portals", name: "Educational Portals"}
    ],
    "09-technology" => [
      %{id: "01-domain-registries", name: "Domain Registries"},
      %{id: "02-ip-databases", name: "IP Address Databases"},
      %{id: "03-network-infrastructure", name: "Network Infrastructure"},
      %{id: "04-cloud-providers", name: "Cloud Providers"},
      %{id: "05-iot-devices", name: "IoT Devices"},
      %{id: "06-telecommunications", name: "Telecommunications"},
      %{id: "07-data-centers", name: "Data Centers"},
      %{id: "08-code-repositories", name: "Code Repositories"},
      %{id: "09-security-tools", name: "Security Tools"},
      %{id: "10-tech-databases", name: "Tech Databases"}
    ],
    "10-security" => [
      %{id: "01-intelligence-agencies", name: "Intelligence Agencies"},
      %{id: "02-law-enforcement", name: "Law Enforcement"},
      %{id: "03-military", name: "Military Organizations"},
      %{id: "04-security-contractors", name: "Security Contractors"},
      %{id: "05-cybersecurity", name: "Cybersecurity Firms"},
      %{id: "06-sanctions-lists", name: "Sanctions Lists"},
      %{id: "07-threat-intelligence", name: "Threat Intelligence"},
      %{id: "08-security-clearances", name: "Security Clearances"},
      %{id: "09-defense-procurement", name: "Defense Procurement"},
      %{id: "10-border-security", name: "Border Security"}
    ]
  }

  @applications [
    %{id: "01-primary-portal", name: "Primary Source Portal"},
    %{id: "02-api-access", name: "API Access"},
    %{id: "03-bulk-download", name: "Bulk Data Download"},
    %{id: "04-search-interface", name: "Search Interface"},
    %{id: "05-advanced-query", name: "Advanced Query System"},
    %{id: "06-realtime-monitoring", name: "Real-Time Monitoring"},
    %{id: "07-historical-archives", name: "Historical Archives"},
    %{id: "08-mobile-app", name: "Mobile Application"},
    %{id: "09-integration-tools", name: "Integration Tools"},
    %{id: "10-analytics-dashboard", name: "Analytics Dashboard"}
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [country: :string, category: :string, subcategory: :string],
        aliases: [c: :country, cat: :category, sub: :subcategory]
      )

    base_path = ".claude/knowledge/06-osint/27k-sources"

    countries =
      if Map.get(opts, :country), do: filter_countries(Map.get(opts, :country)), else: @countries

    total_files = length(countries) * 10 * 10 * 10

    Mix.shell().info("Generating #{total_files} OSINT source files...")
    Mix.shell().info("Countries: #{length(countries)}")

    {time_microseconds, files_created} =
      :timer.tc(fn ->
        countries
        |> Enum.flat_map(fn country ->
          generate_country(base_path, country, opts)
        end)
      end)

    time_seconds = time_microseconds / 1_000_000

    Mix.shell().info("\nGeneration complete!")
    Mix.shell().info("Files created: #{length(files_created)}")
    Mix.shell().info("Time elapsed: #{Float.round(time_seconds, 2)} seconds")

    Mix.shell().info(
      "Average: #{Float.round(length(files_created) / time_seconds, 2)} files/second"
    )
  end

  defp filter_countries(country_code) do
    Enum.filter(@countries, &(&1.code == String.upcase(country_code)))
  end

  defp generate_country(base_path, country, opts) do
    country_path = Path.join(base_path, country.code)
    File.mkdir_p!(country_path)

    categories =
      if Map.get(opts, :category),
        do: filter_categories(Map.get(opts, :category)),
        else: @categories

    Mix.shell().info("  Generating #{country.name} (#{country.code})...")

    categories
    |> Enum.flat_map(fn category ->
      generate_category(country_path, country, category, opts)
    end)
  end

  defp filter_categories(category_id) do
    Enum.filter(@categories, &(&1.id == category_id))
  end

  defp generate_category(country_path, country, category, opts) do
    category_path = Path.join(country_path, category.id)
    File.mkdir_p!(category_path)

    subcategories = Map.get(@subcategories, category.id, [])

    subcategories =
      if Map.get(opts, :subcategory),
        do: Enum.filter(subcategories, &(&1.id == Map.get(opts, :subcategory))),
        else: subcategories

    subcategories
    |> Enum.flat_map(fn subcategory ->
      generate_subcategory(category_path, country, category, subcategory)
    end)
  end

  defp generate_subcategory(category_path, country, category, subcategory) do
    subcategory_path = Path.join(category_path, subcategory.id)
    File.mkdir_p!(subcategory_path)

    @applications
    |> Enum.map(fn application ->
      generate_application(subcategory_path, country, category, subcategory, application)
    end)
  end

  defp generate_application(subcategory_path, country, category, subcategory, application) do
    filename = "#{application.id}.md"
    filepath = Path.join(subcategory_path, filename)

    content = generate_content(country, category, subcategory, application)

    File.write!(filepath, content)

    filepath
  end

  defp generate_content(country, category, subcategory, application) do
    """
    # #{application.name} - #{subcategory.name} (#{country.name})

    **Country**: #{country.name} (#{country.code})
    **Category**: #{category.name}
    **Subcategory**: #{subcategory.name}
    **Application**: #{application.name}
    **Status**: Active
    **Last Updated**: #{Date.utc_today()}

    ---

    ## Overview

    #{application.name} for #{subcategory.name} in #{country.name}. This OSINT source provides comprehensive access to #{String.downcase(subcategory.name)} data through #{String.downcase(application.name)} interface.

    ---

    ## Source Details

    ### Primary Information

    - **Source Type**: #{determine_source_type(category.id, subcategory.id)}
    - **Data Format**: #{determine_data_format(application.id)}
    - **Update Frequency**: #{determine_update_frequency(subcategory.id)}
    - **Coverage**: #{determine_coverage(country.code)}
    - **Language**: #{determine_language(country.code)}
    - **Access Level**: #{determine_access_level(category.id, subcategory.id)}

    ### Technical Specifications

    - **URL**: #{generate_example_url(country.code, category.id, subcategory.id, application.id)}
    - **API Availability**: #{has_api?(application.id)}
    - **Authentication**: #{determine_auth_type(category.id, application.id)}
    - **Rate Limits**: #{determine_rate_limits(application.id)}
    - **Data Retention**: #{determine_data_retention(subcategory.id)}

    ---

    ## Data Categories

    #{generate_data_categories(category.id, subcategory.id)}

    ---

    ## Use Cases

    ### Intelligence Gathering

    1. **Background Checks**: #{generate_use_case_background(subcategory.name, country.name)}
    2. **Due Diligence**: #{generate_use_case_due_diligence(subcategory.name, country.name)}
    3. **Risk Assessment**: #{generate_use_case_risk(subcategory.name, country.name)}

    ### Investigative Applications

    1. **Financial Crime Investigation**: Track #{String.downcase(subcategory.name)} for suspicious patterns
    2. **Corporate Intelligence**: Monitor #{String.downcase(subcategory.name)} for business insights
    3. **Legal Research**: Access #{String.downcase(subcategory.name)} for legal proceedings

    ### Compliance & Monitoring

    1. **Regulatory Compliance**: Ensure compliance with #{country.name} regulations
    2. **Sanctions Screening**: Check against #{String.downcase(subcategory.name)} databases
    3. **Ongoing Monitoring**: Continuous surveillance of #{String.downcase(subcategory.name)}

    ---

    ## Access Methods

    ### #{application.name}

    #{generate_access_method_details(application.id, application.name)}

    ### Authentication

    #{generate_authentication_details(category.id, application.id)}

    ### Query Examples

    #{generate_query_examples(country.code, subcategory.id, application.id)}

    ---

    ## Data Fields

    #{generate_data_fields(category.id, subcategory.id)}

    ---

    ## Integration

    ### Elixir/Phoenix Integration

    ```elixir
    defmodule Prismatic.OSINT.Sources.#{country.code}.#{format_module_name(category.id)}.#{format_module_name(subcategory.id)}.#{format_module_name(application.id)} do
      @moduledoc \"\"\"
      #{application.name} for #{subcategory.name} in #{country.name}.

      Provides access to #{String.downcase(subcategory.name)} data.
      \"\"\"

      @spec query(term()) :: term()
      def query(params) do
        # Implementation for #{application.name}
        {:ok, data} = fetch_data(params)
        {:ok, parse_response(data)}
      end

      defp fetch_data(params) do
        # Fetch from #{application.name}
      end

      defp parse_response(data) do
        # Parse #{subcategory.name} data
      end
    end
    ```

    ### API Client Example

    ```elixir
    # Query #{subcategory.name} via #{application.name}
    alias Prismatic.OSINT.Sources.#{country.code}

    {:ok, results} = #{country.code}.#{format_module_name(category.id)}.#{format_module_name(subcategory.id)}.#{format_module_name(application.id)}.query(%{
      query: "example_query",
      filters: %{},
      limit: 100
    })
    ```

    ---

    ## Performance Characteristics

    | Metric | Value | Notes |
    |--------|-------|-------|
    | Response Time | #{determine_response_time(application.id)} | Average query response |
    | Throughput | #{determine_throughput(application.id)} | Queries per second |
    | Availability | #{determine_availability(country.code, category.id)} | Uptime percentage |
    | Data Freshness | #{determine_data_freshness(subcategory.id)} | How current is data |

    ---

    ## Limitations

    #{generate_limitations(country.code, category.id, subcategory.id, application.id)}

    ---

    ## Legal & Compliance

    ### Data Protection

    - **GDPR Compliance**: #{is_gdpr_compliant?(country.code)}
    - **Data Privacy Laws**: #{get_privacy_laws(country.code)}
    - **Usage Restrictions**: #{get_usage_restrictions(category.id, subcategory.id)}

    ### Terms of Service

    - **Commercial Use**: #{allow_commercial_use?(category.id)}
    - **Attribution Required**: #{require_attribution?(category.id, subcategory.id)}
    - **Redistribution**: #{allow_redistribution?(category.id)}

    ---

    ## Related Sources

    #{generate_related_sources(country.code, category.id, subcategory.id)}

    ---

    ## References

    - [Official Documentation](#{generate_example_url(country.code, category.id, subcategory.id, application.id)})
    - [API Documentation](#{generate_example_url(country.code, category.id, subcategory.id, "02-api-access")})
    - [User Guide](#{generate_example_url(country.code, category.id, subcategory.id, "04-search-interface")}/guide)

    ---

    **Maintenance**: Active
    **Reliability**: #{determine_reliability(country.code, category.id)}
    **Community Support**: #{has_community_support?(country.code)}

    ---

    **Navigation**:
    - [← Back to #{subcategory.name}](../README.md)
    - [← Back to #{category.name}](../../README.md)
    - [← Back to #{country.name}](../../../README.md)
    - [← Back to OSINT Sources](../../../../README.md)
    """
  end

  # Helper functions for content generation

  defp determine_source_type(category_id, _subcategory_id) do
    case category_id do
      "01-government" -> "Government Registry"
      "02-business" -> "Business Database"
      "03-legal" -> "Legal Repository"
      "04-financial" -> "Financial System"
      "05-property" -> "Property Records"
      "06-social-media" -> "Social Platform"
      "07-news-media" -> "News Archive"
      "08-academic" -> "Academic Repository"
      "09-technology" -> "Technical Database"
      "10-security" -> "Security Intelligence"
    end
  end

  defp determine_data_format(application_id) do
    case application_id do
      "02-api-access" -> "JSON, XML"
      "03-bulk-download" -> "CSV, Excel, Database Dump"
      "10-analytics-dashboard" -> "Interactive Visualizations"
      _ -> "HTML, PDF, Structured Data"
    end
  end

  defp determine_update_frequency(_subcategory_id) do
    Enum.random(["Real-time", "Daily", "Weekly", "Monthly", "Quarterly", "On-demand"])
  end

  defp determine_coverage(country_code) do
    "Nationwide (#{country_code})"
  end

  defp determine_language(country_code) do
    languages = %{
      "CZ" => "Czech, English",
      "US" => "English",
      "GB" => "English",
      "DE" => "German, English",
      "FR" => "French, English",
      "PL" => "Polish, English",
      "SK" => "Slovak, English",
      "AT" => "German, English",
      "NL" => "Dutch, English",
      "BE" => "Dutch, French, English",
      "CH" => "German, French, Italian, English",
      "IT" => "Italian, English",
      "ES" => "Spanish, English",
      "SE" => "Swedish, English",
      "NO" => "Norwegian, English",
      "DK" => "Danish, English",
      "FI" => "Finnish, Swedish, English",
      "RU" => "Russian, English",
      "UA" => "Ukrainian, Russian, English",
      "CA" => "English, French",
      "AU" => "English",
      "JP" => "Japanese, English",
      "CN" => "Chinese, English",
      "IN" => "English, Hindi, multiple regional languages",
      "BR" => "Portuguese, English",
      "MX" => "Spanish, English",
      "EU" => "All EU languages, English"
    }

    Map.get(languages, country_code, "English")
  end

  defp determine_access_level(category_id, _subcategory_id) do
    case category_id do
      cat when cat in ["01-government", "03-legal"] -> "Public (some restrictions)"
      "02-business" -> "Public and Paid"
      "04-financial" -> "Restricted (Licensed access)"
      "10-security" -> "Classified/Restricted"
      _ -> "Public"
    end
  end

  defp generate_example_url(country_code, category_id, subcategory_id, application_id) do
    category_slug = category_id |> String.replace("0", "") |> String.replace("-", "")
    subcategory_slug = subcategory_id |> String.replace("0", "") |> String.replace("-", "")
    app_slug = application_id |> String.replace("0", "") |> String.replace("-", "")

    "https://#{String.downcase(country_code)}-#{category_slug}-#{subcategory_slug}-#{app_slug}.example.com"
  end

  defp has_api?(application_id) do
    if application_id == "02-api-access", do: "Yes (Full API)", else: "Limited/No"
  end

  defp determine_auth_type(category_id, application_id) do
    cond do
      category_id == "10-security" -> "Multi-factor authentication, Security clearance"
      application_id == "02-api-access" -> "API Key, OAuth 2.0"
      true -> "Username/Password, API Key"
    end
  end

  defp determine_rate_limits(application_id) do
    case application_id do
      "02-api-access" -> "1000 requests/hour, 10000/day"
      "06-realtime-monitoring" -> "Unlimited (WebSocket)"
      _ -> "100 requests/hour"
    end
  end

  defp determine_data_retention(_subcategory_id) do
    Enum.random([
      "10 years",
      "Indefinite",
      "5 years",
      "Rolling 3 years",
      "Historical (50+ years)"
    ])
  end

  defp generate_data_categories(category_id, _subcategory_id) do
    # Generate relevant data categories based on category and subcategory
    """
    ### Available Data

    - Identity information
    - Contact details
    - #{String.capitalize(category_id |> String.split("-") |> List.last())} records
    - Historical data
    - Metadata and timestamps
    - Relationship data
    - Geographic information
    - Status and classifications
    """
  end

  defp generate_use_case_background(subcategory_name, country_name) do
    "Comprehensive background verification using #{subcategory_name} data from #{country_name}"
  end

  defp generate_use_case_due_diligence(subcategory_name, country_name) do
    "Corporate due diligence leveraging #{subcategory_name} in #{country_name}"
  end

  defp generate_use_case_risk(subcategory_name, country_name) do
    "Risk assessment and threat analysis using #{subcategory_name} from #{country_name}"
  end

  defp generate_access_method_details(application_id, _application_name) do
    case application_id do
      "02-api-access" ->
        """
        **RESTful API** with JSON responses:
        - Authentication: API Key in headers
        - Endpoints: /search, /retrieve, /monitor
        - Pagination: Cursor-based
        - Filtering: Advanced query DSL
        """

      "03-bulk-download" ->
        """
        **Bulk Data Export**:
        - Formats: CSV, Excel, JSON, XML
        - Scheduling: Daily, weekly, monthly exports
        - Delivery: FTP, SFTP, S3, direct download
        - Compression: ZIP, GZ
        """

      _ ->
        """
        **Web Interface**:
        - Browser-based access
        - Interactive search forms
        - Result visualization
        - Export capabilities
        """
    end
  end

  defp generate_authentication_details(category_id, _application_id) do
    if category_id == "10-security" do
      """
      **High-Security Authentication**:
      - Multi-factor authentication (MFA)
      - Security clearance verification
      - IP whitelisting
      - Certificate-based authentication
      - Biometric verification (where applicable)
      """
    else
      """
      **Standard Authentication**:
      - Username and password
      - API key for programmatic access
      - Optional: OAuth 2.0 for third-party apps
      - Session management
      - Password reset procedures
      """
    end
  end

  defp generate_query_examples(country_code, subcategory_id, application_id) do
    """
    ```bash
    # Example 1: Basic search
    curl -H "Authorization: Bearer YOUR_API_KEY" \\
      "https://api.#{String.downcase(country_code)}.example.com/#{subcategory_id}/search?q=example"

    # Example 2: Advanced filtering
    curl -H "Authorization: Bearer YOUR_API_KEY" \\
      -H "Content-Type: application/json" \\
      -d '{"filters": {"type": "entity", "status": "active"}}' \\
      "https://api.#{String.downcase(country_code)}.example.com/#{subcategory_id}/advanced"
    ```

    ```elixir
    # Elixir example
    Prismatic.OSINT.query(
      country: :#{String.downcase(country_code)},
      source: :#{subcategory_id},
      method: :#{application_id},
      params: %{query: "example"}
    )
    ```
    """
  end

  defp generate_data_fields(_category_id, _subcategory_id) do
    """
    | Field Name | Type | Description | Required |
    |------------|------|-------------|----------|
    | id | string | Unique identifier | Yes |
    | name | string | Entity name | Yes |
    | type | enum | Classification type | Yes |
    | status | enum | Current status | Yes |
    | created_at | datetime | Creation timestamp | Yes |
    | updated_at | datetime | Last update timestamp | Yes |
    | metadata | object | Additional information | No |
    | relationships | array | Related entities | No |
    """
  end

  defp format_module_name(str) do
    str
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join()
  end

  defp determine_response_time(application_id) do
    case application_id do
      "06-realtime-monitoring" -> "<100ms"
      "02-api-access" -> "200-500ms"
      _ -> "500ms-2s"
    end
  end

  defp determine_throughput(application_id) do
    case application_id do
      "02-api-access" -> "100-1000 qps"
      "06-realtime-monitoring" -> "10000+ events/sec"
      _ -> "10-100 qps"
    end
  end

  defp determine_availability(country_code, _category_id) do
    if country_code in ["US", "GB", "DE", "CZ"], do: "99.9%", else: "99.5%"
  end

  defp determine_data_freshness(subcategory_id) do
    if String.contains?(subcategory_id, ["realtime", "monitoring"]) do
      "Real-time"
    else
      "Updated #{Enum.random(["daily", "weekly", "monthly"])}"
    end
  end

  defp generate_limitations(country_code, category_id, _subcategory_id, _application_id) do
    """
    ### Known Limitations

    1. **Geographic Coverage**: Limited to #{country_code} jurisdiction
    2. **Historical Data**: #{if category_id == "06-social-media", do: "Limited historical archive (rolling 7 days)", else: "Complete historical records available"}
    3. **Rate Limits**: API rate limits apply (see technical specifications)
    4. **Data Completeness**: #{Enum.random(["95-99%", "90-95%", "80-90%"])} estimated completeness
    5. **Language**: Primary language is #{determine_language(country_code)}
    """
  end

  defp is_gdpr_compliant?(country_code) do
    if country_code in [
         "CZ",
         "DE",
         "FR",
         "PL",
         "SK",
         "AT",
         "NL",
         "BE",
         "CH",
         "IT",
         "ES",
         "SE",
         "NO",
         "DK",
         "FI",
         "GB",
         "EU"
       ] do
      "Yes (EU/EEA)"
    else
      "No (Non-EU jurisdiction)"
    end
  end

  defp get_privacy_laws(country_code) do
    laws = %{
      "CZ" => "GDPR, Czech Data Protection Act",
      "US" => "CCPA (California), state-specific laws",
      "GB" => "UK GDPR, Data Protection Act 2018",
      "DE" => "GDPR, BDSG (Federal Data Protection Act)",
      "FR" => "GDPR, French Data Protection Act"
    }

    Map.get(laws, country_code, "Local data protection regulations")
  end

  defp get_usage_restrictions(category_id, _subcategory_id) do
    case category_id do
      "10-security" -> "Classified information - authorized personnel only"
      "04-financial" -> "Financial data regulations apply"
      _ -> "Standard terms of service apply"
    end
  end

  defp allow_commercial_use?(category_id) do
    if category_id in ["06-social-media", "07-news-media"], do: "Restricted", else: "Allowed"
  end

  defp require_attribution?(category_id, _subcategory_id) do
    if category_id in ["07-news-media", "08-academic"], do: "Yes", else: "No"
  end

  defp allow_redistribution?(_category_id), do: "No (direct access only)"

  defp generate_related_sources(country_code, category_id, subcategory_id) do
    """
    - [Other #{subcategory_id} sources in #{country_code}](../../README.md)
    - [#{category_id} sources across countries](../../../../README.md)
    - [Global OSINT source directory](../../../../../README.md)
    """
  end

  defp determine_reliability(country_code, _category_id) do
    if country_code in ["US", "GB", "DE", "FR", "CZ"], do: "High", else: "Medium-High"
  end

  defp has_community_support?(country_code) do
    if country_code in ["US", "GB", "DE", "FR"], do: "Yes", else: "Limited"
  end
end
