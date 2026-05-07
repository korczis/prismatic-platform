defmodule Mix.Tasks.Prismatic.Registry.Search do
  @moduledoc """
  Search Czech registries for comprehensive due diligence.

  ## Usage

      # Search for person or business
      mix prismatic.registry.search "Martin Pavlik"
      mix prismatic.registry.search "Padeliky Brno"

      # Specific search types
      mix prismatic.registry.search "Martin Pavlik" --type person
      mix prismatic.registry.search "12345678" --type business --ico
      mix prismatic.registry.search "Katlářská, Brno" --type property

      # Output formats
      mix prismatic.registry.search "Martin Pavlik" --format json
      mix prismatic.registry.search "Martin Pavlik" --format detailed
      mix prismatic.registry.search "Martin Pavlik" --output report.json

  ## Options

      --type TYPE        Search type: person, business, property, auto (default)
      --format FORMAT    Output format: summary (default), detailed, json
      --output FILE      Save results to file
      --registries LIST  Specific registries: ares,justice,isir,cuzk (default: all)
      --timeout SECONDS  Search timeout in seconds (default: 60)
      --parallel         Run searches in parallel (default: true)
      --verbose          Verbose output with debugging information

  ## Examples

      # Basic person search
      mix prismatic.registry.search "Martin Pavlik"

      # Business search with IČO
      mix prismatic.registry.search "12345678" --type business --ico

      # Property search
      mix prismatic.registry.search "Katlářská 123, Brno" --type property

      # Detailed JSON output
      mix prismatic.registry.search "Martin Pavlik" --format json --output martin_pavlik_report.json

      # Only specific registries
      mix prismatic.registry.search "Martin Pavlik" --registries ares,isir --verbose
  """

  use Mix.Task

  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JusticeClient

  @shortdoc "Search Czech registries for due diligence"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start applications required for HTTP requests
    Application.ensure_all_started(:req)
    Application.ensure_all_started(:floki)

    {options, [query], _} = parse_args(args)

    if String.trim(query) == "" do
      Mix.shell().error("Error: Search query cannot be empty")
      print_usage()
      System.halt(1)
    end

    # Validate options
    options = validate_and_normalize_options(options)

    if Map.get(options, :verbose) do
      Mix.shell().info("Starting Czech registry search...")
      Mix.shell().info("Query: #{query}")
      Mix.shell().info("Options: #{inspect(options)}")
    end

    # Perform search
    result = perform_search(query, options)

    # Output results
    output_results(result, options)
  end

  defp parse_args(args) do
    OptionParser.parse(
      args,
      strict: [
        type: :string,
        format: :string,
        output: :string,
        registries: :string,
        timeout: :integer,
        parallel: :boolean,
        verbose: :boolean,
        ico: :boolean,
        help: :boolean,
        limit: :integer
      ],
      aliases: [
        t: :type,
        f: :format,
        o: :output,
        r: :registries,
        v: :verbose,
        h: :help,
        l: :limit
      ]
    )
  end

  defp validate_and_normalize_options(options) do
    options
    |> normalize_type()
    |> normalize_format()
    |> normalize_registries()
    |> normalize_timeout()
    |> normalize_parallel()
  end

  defp normalize_type(options) do
    type = Map.get(options, :type) || "auto"

    valid_types = ["auto", "person", "business", "property"]

    if type in valid_types do
      Keyword.put(options, :type, String.to_existing_atom(type))
    else
      Mix.shell().error(
        "Error: Invalid type '#{type}'. Valid types: #{Enum.join(valid_types, ", ")}"
      )

      System.halt(1)
    end
  end

  defp normalize_format(options) do
    format = Map.get(options, :format) || "summary"

    valid_formats = ["summary", "detailed", "json"]

    if format in valid_formats do
      Keyword.put(options, :format, String.to_existing_atom(format))
    else
      Mix.shell().error(
        "Error: Invalid format '#{format}'. Valid formats: #{Enum.join(valid_formats, ", ")}"
      )

      System.halt(1)
    end
  end

  defp normalize_registries(options) do
    case Map.get(options, :registries) do
      nil ->
        Keyword.put(options, :registries, [:ares, :justice, :isir, :cuzk])

      registries_str ->
        registry_names =
          registries_str
          |> String.split(",")
          |> Enum.map(&String.trim/1)

        valid_registry_names = ["ares", "justice", "isir", "cuzk"]
        invalid_registries = registry_names -- valid_registry_names

        if invalid_registries == [] do
          registries = Enum.map(registry_names, &String.to_existing_atom/1)
          Keyword.put(options, :registries, registries)
        else
          Mix.shell().error("Error: Invalid registries: #{Enum.join(invalid_registries, ", ")}")
          Mix.shell().error("Valid registries: #{Enum.join(valid_registry_names, ", ")}")
          System.halt(1)
        end
    end
  end

  defp normalize_timeout(options) do
    timeout = Map.get(options, :timeout, 60)

    if timeout > 0 and timeout <= 300 do
      Keyword.put(options, :timeout, timeout * 1000)
    else
      Mix.shell().error("Error: Timeout must be between 1 and 300 seconds")
      System.halt(1)
    end
  end

  defp normalize_parallel(options) do
    Keyword.put(options, :parallel, Map.get(options, :parallel) != false)
  end

  defp perform_search(query, options) do
    start_time = System.monotonic_time(:millisecond)

    if Map.get(options, :verbose) do
      Mix.shell().info("Performing #{Map.get(options, :type)} search for: #{query}")
    end

    result =
      case Map.get(options, :type) do
        :auto ->
          CzechRegistryClient.comprehensive_search(query)

        :person ->
          CzechRegistryClient.search_person(query)

        :business ->
          if Map.get(options, :ico) do
            search_business_by_ico(query)
          else
            CzechRegistryClient.search_business(query)
          end

        :property ->
          CzechRegistryClient.search_property(query)
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    if Map.get(options, :verbose) do
      Mix.shell().info("Search completed in #{duration}ms")
    end

    case result do
      {:ok, data} ->
        Map.put(data, :search_metadata, %{
          query: query,
          type: Map.get(options, :type),
          duration_ms: duration,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      {:error, reason} ->
        Mix.shell().error("Search failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp search_business_by_ico(ico) do
    with {:ok, ares_data} <- AresClient.get_by_ico(ico),
         {:ok, justice_data} <- JusticeClient.get_commercial_details(ico) do
      {:ok,
       %{
         ares: ares_data,
         justice: justice_data,
         consolidated: merge_business_data(ares_data, justice_data)
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp merge_business_data(ares_data, justice_data) do
    %{
      ico: ares_data.ico,
      name: ares_data.name || justice_data.basic_info.name,
      address: ares_data.address || justice_data.basic_info.address,
      legal_form: ares_data.legal_form || justice_data.basic_info.legal_form,
      registration_date: ares_data.registration_date || justice_data.basic_info.registration_date,
      business_activities: ares_data.business_activities,
      statutory_representatives: justice_data.statutory_representatives,
      court_registration: justice_data.court_registration
    }
  end

  defp output_results(results, options) do
    case Map.get(options, :format) do
      :summary -> output_summary(results, options)
      :detailed -> output_detailed(results, options)
      :json -> output_json(results, options)
    end

    # Save to file if requested
    if output_file = Map.get(options, :output) do
      save_to_file(results, output_file, options)
    end
  end

  defp output_summary(results, options) do
    Mix.shell().info("=== CZECH REGISTRY SEARCH SUMMARY ===")
    Mix.shell().info("")

    if metadata = Map.get(results, :search_metadata) do
      Mix.shell().info("Query: #{metadata.query}")
      Mix.shell().info("Type: #{metadata.type}")
      Mix.shell().info("Duration: #{metadata.duration_ms}ms")
      Mix.shell().info("Timestamp: #{metadata.timestamp}")
      Mix.shell().info("")
    end

    case results do
      %{summary: summary} ->
        output_comprehensive_summary(summary, results, options)

      %{ares: _ares} ->
        output_business_summary(results, options)

      %{business_connections: _} ->
        output_person_summary(results, options)

      %{consolidated_properties: _} ->
        output_property_summary(results, options)

      _ ->
        Mix.shell().info("Results: #{inspect(results)}")
    end
  end

  defp output_comprehensive_summary(summary, results, options) do
    Mix.shell().info("📊 COMPREHENSIVE SEARCH RESULTS")
    Mix.shell().info("Registries searched: #{summary.registries_searched}")
    Mix.shell().info("Total matches: #{summary.total_matches}")
    Mix.shell().info("Risk level: #{summary.risk_level}")
    Mix.shell().info("Confidence: #{Float.round(summary.confidence_score, 1)}%")
    Mix.shell().info("")

    if summary.key_findings != [] do
      Mix.shell().info("🔍 KEY FINDINGS:")

      Enum.each(summary.key_findings, fn finding ->
        Mix.shell().info("  • #{finding}")
      end)

      Mix.shell().info("")
    end

    # Show results from each registry
    Enum.each([:ares, :justice, :isir, :cuzk], fn registry ->
      if registry_data = results[registry] do
        output_registry_summary(registry, registry_data, options)
      end
    end)
  end

  defp output_registry_summary(registry, data, _options) do
    registry_name = registry_display_name(registry)

    case data do
      %{status: :success, data: registry_results} ->
        count = Enum.count(registry_results)
        Mix.shell().info("#{registry_name}: #{count} results")

        if count > 0 and count <= 3 do
          Enum.each(registry_results, fn result ->
            summary = format_result_summary(result, registry)
            Mix.shell().info("  • #{summary}")
          end)
        end

      %{status: :error, reason: reason} ->
        Mix.shell().info("#{registry_name}: Error - #{inspect(reason)}")

      _ ->
        Mix.shell().info("#{registry_name}: No data")
    end
  end

  defp output_business_summary(results, _options) do
    Mix.shell().info("🏢 BUSINESS SEARCH RESULTS")

    if ares_data = Map.get(results, :ares) do
      Mix.shell().info("Company: #{ares_data.name}")
      Mix.shell().info("IČO: #{ares_data.ico}")
      Mix.shell().info("Legal form: #{format_legal_form(ares_data.legal_form)}")
      Mix.shell().info("Address: #{format_address(ares_data.address)}")

      if ares_data.vat_payer do
        Mix.shell().info("VAT payer: Yes (DIČ: #{ares_data.dic})")
      end

      Mix.shell().info("Registration date: #{ares_data.registration_date}")
    end

    if justice_data = Map.get(results, :justice) do
      Mix.shell().info("")
      Mix.shell().info("📋 Court Registration:")

      if justice_data.statutory_representatives != [] do
        Mix.shell().info("Statutory representatives:")

        Enum.each(justice_data.statutory_representatives, fn rep ->
          Mix.shell().info("  • #{rep.name} (#{rep.function})")
        end)
      end
    end
  end

  defp output_person_summary(results, _options) do
    Mix.shell().info("👤 PERSON SEARCH RESULTS")

    if results.business_connections != [] do
      Mix.shell().info("Business connections: #{Enum.count(results.business_connections)}")

      Enum.take(results.business_connections, 3)
      |> Enum.each(fn business ->
        Mix.shell().info("  • #{business.name} (#{business.ico})")
      end)
    end

    if results.court_records != [] do
      Mix.shell().info("Court records: #{Enum.count(results.court_records)}")
    end

    if results.insolvency_records != [] do
      Mix.shell().info("⚠️  Insolvency records: #{Enum.count(results.insolvency_records)}")
    end

    if results.property_ownership != [] do
      Mix.shell().info("Property ownership: #{Enum.count(results.property_ownership)} properties")
    end

    if risk = results.risk_indicators do
      Mix.shell().info("")
      Mix.shell().info("🚨 Risk Assessment:")
      Mix.shell().info("  Business risk: #{risk.business_risk}")
      Mix.shell().info("  Legal risk: #{risk.legal_risk}")
      Mix.shell().info("  Financial risk: #{risk.financial_risk}")
      Mix.shell().info("  Property risk: #{risk.property_risk}")
    end
  end

  defp output_property_summary(results, _options) do
    Mix.shell().info("🏠 PROPERTY SEARCH RESULTS")

    properties = results.consolidated_properties
    properties_count = Enum.count(properties)

    Mix.shell().info("Properties found: #{properties_count}")

    Enum.take(properties, 5)
    |> Enum.each(fn property ->
      Mix.shell().info("  • #{property.address} (#{property.parcel_number})")
      Mix.shell().info("    Owner: #{property.owner}")
      Mix.shell().info("    Area: #{property.area}")
    end)

    if properties_count > 5 do
      Mix.shell().info("  ... and #{properties_count - 5} more properties")
    end
  end

  defp output_detailed(results, options) do
    output_summary(results, options)
    Mix.shell().info("")
    Mix.shell().info("=== DETAILED RESULTS ===")
    Mix.shell().info("")

    case results do
      %{ares: ares, justice: justice} when not is_nil(ares) and not is_nil(justice) ->
        output_detailed_business(ares, justice)

      %{summary: _summary} ->
        output_detailed_comprehensive(results)

      _ ->
        Mix.shell().info(inspect(results, pretty: true, limit: :infinity))
    end
  end

  defp output_detailed_business(ares_data, justice_data) do
    Mix.shell().info("📊 DETAILED BUSINESS ANALYSIS")
    Mix.shell().info("")

    Mix.shell().info("ARES Data:")
    Mix.shell().info("  Name: #{ares_data.name}")
    Mix.shell().info("  IČO: #{ares_data.ico}")
    Mix.shell().info("  DIČ: #{ares_data.dic}")
    Mix.shell().info("  VAT Payer: #{ares_data.vat_payer}")
    Mix.shell().info("  Status: #{ares_data.status}")
    Mix.shell().info("  Registration: #{ares_data.registration_date}")
    Mix.shell().info("  Address: #{format_address(ares_data.address)}")

    if ares_data.business_activities != [] do
      Mix.shell().info("  Business Activities:")

      Enum.each(ares_data.business_activities, fn activity ->
        main_indicator = if activity.main, do: " (MAIN)", else: ""
        Mix.shell().info("    • #{activity.name}#{main_indicator}")
      end)
    end

    Mix.shell().info("")
    Mix.shell().info("Justice.cz Data:")

    if justice_data.statutory_representatives != [] do
      Mix.shell().info("  Statutory Representatives:")

      Enum.each(justice_data.statutory_representatives, fn rep ->
        Mix.shell().info("    • #{rep.name}")
        Mix.shell().info("      Function: #{rep.function}")
        Mix.shell().info("      From: #{rep.from_date}")
        if rep.to_date, do: Mix.shell().info("      To: #{rep.to_date}")
      end)
    end

    if justice_data.share_capital do
      Mix.shell().info(
        "  Share Capital: #{justice_data.share_capital.amount} #{justice_data.share_capital.currency}"
      )
    end
  end

  defp output_detailed_comprehensive(results) do
    Enum.each([:ares, :justice, :isir, :cuzk], fn registry ->
      if registry_data = results[registry] do
        Mix.shell().info("#{String.upcase(to_string(registry))} REGISTRY:")

        case registry_data do
          %{status: :success, data: data} ->
            if data == [] do
              Mix.shell().info("  No results found")
            else
              Enum.each(data, fn item ->
                Mix.shell().info("  • #{format_detailed_item(item, registry)}")
              end)
            end

          %{status: :error, reason: reason} ->
            Mix.shell().info("  Error: #{inspect(reason)}")

          _ ->
            Mix.shell().info("  No data available")
        end

        Mix.shell().info("")
      end
    end)
  end

  defp output_json(results, _options) do
    json = Jason.encode!(results, pretty: true)
    Mix.shell().info(json)
  end

  defp save_to_file(results, filename, options) do
    content =
      case Map.get(options, :format) do
        :json ->
          Jason.encode!(results, pretty: true)

        _ ->
          # For non-JSON formats, create a structured text report
          generate_text_report(results, options)
      end

    case File.write(filename, content) do
      :ok ->
        if Map.get(options, :verbose) do
          Mix.shell().info("Results saved to: #{filename}")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to save file: #{inspect(reason)}")
    end
  end

  defp generate_text_report(results, _options) do
    # Generate a comprehensive text report
    header = ["=== CZECH REGISTRY SEARCH REPORT ===", ""]

    metadata_lines =
      case Map.get(results, :search_metadata) do
        nil ->
          []

        metadata ->
          [
            "Query: #{metadata.query}",
            "Search Type: #{metadata.type}",
            "Duration: #{metadata.duration_ms}ms",
            "Timestamp: #{metadata.timestamp}",
            ""
          ]
      end

    summary_lines =
      case Map.get(results, :summary) do
        nil ->
          []

        summary ->
          base_summary = [
            "SUMMARY:",
            "  Registries searched: #{summary.registries_searched}",
            "  Total matches: #{summary.total_matches}",
            "  Risk level: #{summary.risk_level}",
            "  Confidence: #{Float.round(summary.confidence_score, 1)}%",
            ""
          ]

          if summary.key_findings != [] do
            base_summary ++
              ["KEY FINDINGS:"] ++
              Enum.map(summary.key_findings, &"  • #{&1}") ++
              [""]
          else
            base_summary
          end
      end

    detailed_lines =
      ["DETAILED RESULTS:", ""] ++
        Enum.flat_map([:ares, :justice, :isir, :cuzk], fn registry ->
          case results[registry] do
            nil ->
              []

            registry_data ->
              registry_name = registry_display_name(registry)
              result_lines = ["#{registry_name}:"]

              content_lines =
                case registry_data do
                  %{status: :success, data: data} ->
                    if data == [] do
                      ["  No results found"]
                    else
                      Enum.map(data, &"  • #{format_detailed_item(&1, registry)}")
                    end

                  %{status: :error, reason: reason} ->
                    ["  Error: #{inspect(reason)}"]

                  _ ->
                    ["  No data available"]
                end

              result_lines ++ content_lines ++ [""]
          end
        end)

    all_lines = header ++ metadata_lines ++ summary_lines ++ detailed_lines
    Enum.join(all_lines, "\n")
  end

  # Utility functions

  defp registry_display_name(:ares), do: "ARES (Business Registry)"
  defp registry_display_name(:justice), do: "Justice.cz (Court Records)"
  defp registry_display_name(:isir), do: "ISIR (Insolvency Registry)"
  defp registry_display_name(:cuzk), do: "ČÚZK (Property Registry)"
  defp registry_display_name(registry), do: String.upcase(to_string(registry))

  defp format_result_summary(result, :ares) do
    "#{result.name} (IČO: #{result.ico})"
  end

  defp format_result_summary(result, :justice) do
    "#{result.name} - #{result.court}"
  end

  defp format_result_summary(result, :isir) do
    "Case #{result.case_number}: #{result.debtor} (#{result.status})"
  end

  defp format_result_summary(result, :cuzk) do
    "#{result.address} - Owner: #{result.owner}"
  end

  defp format_result_summary(result, _registry) do
    inspect(result)
  end

  defp format_detailed_item(item, :ares) do
    "#{item.name} (IČO: #{item.ico}, DIČ: #{item.dic}) - #{format_address(item.address)}"
  end

  defp format_detailed_item(item, :justice) do
    "#{item.name} - Court: #{item.court} - Status: #{item.status}"
  end

  defp format_detailed_item(item, :isir) do
    "Case: #{item.case_number} - Debtor: #{item.debtor} - Status: #{item.status} - Court: #{item.court}"
  end

  defp format_detailed_item(item, :cuzk) do
    "Address: #{item.address} - Parcel: #{item.parcel_number} - Owner: #{item.owner} - Area: #{item.area}"
  end

  defp format_detailed_item(item, _registry) do
    inspect(item)
  end

  defp format_legal_form(nil), do: "N/A"

  defp format_legal_form(%{name: name}), do: name

  defp format_legal_form(legal_form) when is_binary(legal_form), do: legal_form

  defp format_legal_form(_), do: "N/A"

  defp format_address(nil), do: "N/A"

  defp format_address(%{full_address: address}) when is_binary(address), do: address

  defp format_address(%{street: street, city: city}) when is_binary(street) and is_binary(city) do
    "#{street}, #{city}"
  end

  defp format_address(address) when is_binary(address), do: address

  defp format_address(_), do: "N/A"

  defp print_usage do
    Mix.shell().info("""
    Usage: mix prismatic.registry.search QUERY [OPTIONS]

    Search Czech registries for comprehensive due diligence.

    Examples:
      mix prismatic.registry.search "Martin Pavlik"
      mix prismatic.registry.search "Padeliky Brno" --type business
      mix prismatic.registry.search "12345678" --type business --ico
      mix prismatic.registry.search "Martin Pavlik" --format json --output report.json

    Options:
      --type TYPE        Search type: person, business, property, auto (default)
      --format FORMAT    Output format: summary (default), detailed, json
      --output FILE      Save results to file
      --registries LIST  Specific registries: ares,justice,isir,cuzk (default: all)
      --timeout SECONDS  Search timeout in seconds (default: 60)
      --parallel         Run searches in parallel (default: true)
      --verbose          Verbose output with debugging information
      --ico              Search by IČO (for business searches)
      --help             Show this help message
    """)
  end
end
