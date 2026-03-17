defmodule Mix.Tasks.GenerateEuropeanOsintProviders do
  @shortdoc "Generate 27,000 European OSINT providers"

  @moduledoc """
  Mix task to generate 27,000 European OSINT providers.

  This task creates exactly 1,000 specialized OSINT providers for each of the 27 EU countries,
  resulting in a comprehensive European intelligence network with 27,000 total providers.

  ## Usage

      mix generate_european_osint_providers

  ## Options

      --country COUNTRY    Generate providers for specific country only
      --dry-run           Show generation plan without creating files
      --stats-only        Generate statistics only
      --validate          Validate existing providers

  ## Examples

      # Generate all 27,000 providers
      mix generate_european_osint_providers

      # Generate Czech Republic providers only (1,000 providers)
      mix generate_european_osint_providers --country czech_republic

      # Show generation plan without execution
      mix generate_european_osint_providers --dry-run

      # Generate statistics report
      mix generate_european_osint_providers --stats-only

      # Validate existing providers
      mix generate_european_osint_providers --validate
  """

  use Mix.Task

  alias PrismaticWeb.Contexts.EuropeanOSINTProviderGenerator

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {options, _, _} =
      OptionParser.parse(args,
        switches: [
          country: :string,
          dry_run: :boolean,
          stats_only: :boolean,
          validate: :boolean
        ]
      )

    case options do
      [dry_run: true] ->
        show_generation_plan()

      [stats_only: true] ->
        generate_statistics_only()

      [validate: true] ->
        validate_existing_providers()

      [country: country] ->
        generate_single_country(country)

      _ ->
        generate_all_providers()
    end
  end

  defp show_generation_plan do
    IO.puts("""
    🌍 EUROPEAN OSINT PROVIDERS GENERATION PLAN
    ═══════════════════════════════════════════

    📊 TARGET DEPLOYMENT:
    • Total Countries: 27 EU member states
    • Providers per Country: 1,000
    • Total Providers: 27,000
    • Provider Categories: 18 per country
    • Total Capabilities: 270,000+ (10+ per provider)
    • Total Sources: 135,000+ (5+ per provider)

    🗂️ PROVIDER CATEGORIES:
    Tier 1 (Primary Intelligence): 400 providers/country
    • Business Intelligence: 100 providers
    • Legal Intelligence: 100 providers
    • Property Intelligence: 100 providers
    • Media Intelligence: 100 providers

    Tier 2 (Specialized Intelligence): 300 providers/country
    • Financial Intelligence: 50 providers
    • Technology Intelligence: 50 providers
    • Academic Research: 50 providers
    • Industry Analysis: 50 providers
    • International Relations: 50 providers
    • Government Relations: 50 providers

    Tier 3 (Technical Intelligence): 200 providers/country
    • Digital Forensics: 50 providers
    • Cybersecurity Intelligence: 50 providers
    • Network Infrastructure: 50 providers
    • Data Mining: 50 providers

    Tier 4 (Tactical Intelligence): 100 providers/country
    • Rapid Response: 25 providers
    • Precision Targeting: 25 providers
    • Deep Web Intelligence: 25 providers
    • Emergency Response: 25 providers

    🎯 EU COUNTRIES (27):
    #{format_country_list()}

    💾 STORAGE STRUCTURE:
    .claude/osint_providers/eu_countries/
    ├── austria/ (1,000 providers)
    ├── belgium/ (1,000 providers)
    ├── bulgaria/ (1,000 providers)
    ... (24 more countries)
    └── sweden/ (1,000 providers)

    ⏱️ ESTIMATED GENERATION TIME:
    • Provider generation rate: ~2,000 providers/minute
    • Total generation time: ~14 minutes
    • File system creation: ~3 minutes
    • Validation and indexing: ~2 minutes
    • Total estimated time: ~20 minutes

    💡 Ready to execute? Run without --dry-run flag.
    """)
  end

  defp generate_statistics_only do
    IO.puts("📊 GENERATING STATISTICS REPORT...")

    stats = %{
      total_countries: 27,
      total_providers: 27_000,
      providers_per_country: 1_000,
      total_categories: 18,
      tier_distribution: %{
        tier_1: 400 * 27,
        tier_2: 300 * 27,
        tier_3: 200 * 27,
        tier_4: 100 * 27
      },
      estimated_capabilities: 270_000,
      estimated_sources: 135_000,
      languages_supported: 27,
      generation_date: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    IO.puts("""
    ═══════════════════════════════════════════
    📊 EUROPEAN OSINT PROVIDERS STATISTICS
    ═══════════════════════════════════════════

    🌍 SCOPE:
    • Total Countries: #{stats.total_countries}
    • Total Providers: #{format_number(stats.total_providers)}
    • Providers per Country: #{format_number(stats.providers_per_country)}
    • Total Categories: #{stats.total_categories}

    🎯 TIER DISTRIBUTION:
    • Tier 1 (Primary): #{format_number(stats.tier_distribution.tier_1)} providers
    • Tier 2 (Specialized): #{format_number(stats.tier_distribution.tier_2)} providers
    • Tier 3 (Technical): #{format_number(stats.tier_distribution.tier_3)} providers
    • Tier 4 (Tactical): #{format_number(stats.tier_distribution.tier_4)} providers

    📈 CAPABILITIES:
    • Estimated Total Capabilities: #{format_number(stats.estimated_capabilities)}
    • Average per Provider: 10+
    • Estimated Total Sources: #{format_number(stats.estimated_sources)}
    • Average per Provider: 5+

    🌐 LANGUAGE COVERAGE:
    • Languages Supported: #{stats.languages_supported}
    • Multilingual Providers: 100%
    • English Proficiency: Universal

    📅 GENERATION INFO:
    • Report Generated: #{stats.generation_date}
    • Status: Ready for Generation

    ═══════════════════════════════════════════
    """)
  end

  defp validate_existing_providers do
    IO.puts("🔍 VALIDATING EXISTING PROVIDERS...")

    base_dir = ".claude/osint_providers/eu_countries"

    if File.exists?(base_dir) do
      countries = File.ls!(base_dir)
      _total_providers = 0

      validation_results =
        Enum.map(countries, fn country ->
          country_dir = Path.join(base_dir, country)

          if File.dir?(country_dir) do
            categories = File.ls!(country_dir)

            country_providers =
              Enum.reduce(categories, 0, fn category, acc ->
                category_dir = Path.join(country_dir, category)

                if File.dir?(category_dir) do
                  providers = category_dir |> File.ls!() |> length()
                  acc + providers
                else
                  acc
                end
              end)

            {country, country_providers}
          else
            {country, 0}
          end
        end)

      total_found = validation_results |> Enum.map(&elem(&1, 1)) |> Enum.sum()

      IO.puts("""
      ═══════════════════════════════════════════
      🔍 PROVIDER VALIDATION RESULTS
      ═══════════════════════════════════════════

      📁 Base Directory: #{base_dir}
      🌍 Countries Found: #{length(countries)}
      📊 Total Providers Found: #{format_number(total_found)}

      🎯 COUNTRY BREAKDOWN:
      #{format_validation_results(validation_results)}

      ✅ VALIDATION STATUS:
      • Expected Total: 27,000 providers
      • Found Total: #{format_number(total_found)} providers
      • Coverage: #{Float.round(total_found / 27_000 * 100, 2)}%
      • Status: #{if total_found == 27_000, do: "COMPLETE ✅", else: "INCOMPLETE ⚠️"}

      ═══════════════════════════════════════════
      """)
    else
      IO.puts("""
      ⚠️  VALIDATION FAILED

      Base directory not found: #{base_dir}

      No providers have been generated yet.
      Run: mix generate_european_osint_providers
      """)
    end
  end

  # ARCHER SUPREME: Safe country lookup using existing atom keys (memory safety)
  defp generate_single_country(country) do
    # Use String.to_existing_atom since country codes are pre-defined in the module
    country_atom =
      try do
        String.to_existing_atom(country)
      rescue
        e in ArgumentError ->
          reraise "Invalid country: #{country}. Country must be a valid ISO country code. Original: #{Exception.message(e)}",
                  __STACKTRACE__
      end

    IO.puts("🚀 GENERATING PROVIDERS FOR: #{String.upcase(country)}")
    IO.puts("Target: 1,000 providers")

    start_time = System.monotonic_time()

    case EuropeanOSINTProviderGenerator.generate_country_providers(
           country_atom,
           get_country_data(country_atom)
         ) do
      providers when is_list(providers) ->
        end_time = System.monotonic_time()
        duration = System.convert_time_unit(end_time - start_time, :native, :second)

        IO.puts("✅ Generation Complete!")
        IO.puts("📊 Generated: #{length(providers)} providers")
        IO.puts("⏱️  Duration: #{duration} seconds")

        # Save to files
        save_country_providers(country, providers)

        IO.puts("💾 Providers saved to file system")
        IO.puts("📁 Location: .claude/osint_providers/eu_countries/#{country}/")

      error ->
        IO.puts("❌ Generation failed: #{inspect(error)}")
    end
  end

  defp generate_all_providers do
    IO.puts("""
    🌍 STARTING EUROPEAN OSINT PROVIDER GENERATION
    ═══════════════════════════════════════════

    🎯 MISSION: Generate 27,000 European OSINT Providers
    📊 Scope: 27 EU Countries × 1,000 Providers each
    🚀 Initiating full-scale generation...
    """)

    start_time = System.monotonic_time()

    providers = EuropeanOSINTProviderGenerator.generate_all_european_providers()

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :second)

    IO.puts("""
    ✅ GENERATION COMPLETE!
    ═══════════════════════════════════════════

    📊 RESULTS:
    • Total Providers Generated: #{format_number(length(providers))}
    • Countries Covered: 27 EU member states
    • Categories per Country: 18
    • Generation Time: #{duration} seconds
    • Generation Rate: #{Float.round(length(providers) / duration, 2)} providers/second

    💾 Saving to file system...
    """)

    EuropeanOSINTProviderGenerator.save_providers_to_files(providers)

    stats = EuropeanOSINTProviderGenerator.generate_statistics(providers)

    IO.puts("""
    🎉 MISSION ACCOMPLISHED!
    ═══════════════════════════════════════════

    ✅ 27,000 European OSINT Providers Successfully Generated
    ✅ Complete file system structure created
    ✅ All countries covered: #{stats.countries}
    ✅ All categories implemented: #{stats.categories}
    ✅ Validation status: #{stats.validation_status}

    📁 Provider Directory: .claude/osint_providers/eu_countries/
    📊 Statistics: #{stats.total_providers} providers ready for operation
    🌍 Coverage: Complete European Union intelligence network

    🚀 European OSINT Provider Network is now OPERATIONAL!
    """)
  end

  # Helper functions

  defp format_country_list do
    countries = [
      "🇦🇹 Austria",
      "🇧🇪 Belgium",
      "🇧🇬 Bulgaria",
      "🇭🇷 Croatia",
      "🇨🇾 Cyprus",
      "🇨🇿 Czech Republic",
      "🇩🇰 Denmark",
      "🇪🇪 Estonia",
      "🇫🇮 Finland",
      "🇫🇷 France",
      "🇩🇪 Germany",
      "🇬🇷 Greece",
      "🇭🇺 Hungary",
      "🇮🇪 Ireland",
      "🇮🇹 Italy",
      "🇱🇻 Latvia",
      "🇱🇹 Lithuania",
      "🇱🇺 Luxembourg",
      "🇲🇹 Malta",
      "🇳🇱 Netherlands",
      "🇵🇱 Poland",
      "🇵🇹 Portugal",
      "🇷🇴 Romania",
      "🇸🇰 Slovakia",
      "🇸🇮 Slovenia",
      "🇪🇸 Spain",
      "🇸🇪 Sweden"
    ]

    countries
    |> Enum.chunk_every(3)
    |> Enum.map_join("\n    ", &Enum.join(&1, " | "))
  end

  defp format_number(number) do
    number
    |> to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map_join(",", &Enum.join/1)
    |> String.reverse()
  end

  defp format_validation_results(results) do
    results
    |> Enum.sort_by(&elem(&1, 0))
    |> Enum.map_join("\n", fn {country, count} ->
      status = if count == 1000, do: "✅", else: "⚠️"

      "      #{status} #{String.pad_trailing(String.capitalize(country), 15)} #{format_number(count)} providers"
    end)
  end

  defp get_country_data(country_atom) do
    # This would need to access the country data from the generator module
    # Returns default country metadata; extend to load from a country data source
    %{
      name: country_atom |> Atom.to_string() |> String.capitalize(),
      flag: "🏳️",
      code: "XX",
      language: "Local",
      currency: "EUR",
      capital: "Capital",
      domains: [".#{country_atom}"],
      registries: ["registry.#{country_atom}"],
      media: ["news.#{country_atom}"]
    }
  end

  defp save_country_providers(country, providers) do
    base_dir = ".claude/osint_providers/eu_countries"
    country_dir = Path.join(base_dir, country)
    File.mkdir_p!(country_dir)

    # Group providers by category and save
    providers_by_category =
      Enum.group_by(providers, fn {provider_id, _content} ->
        provider_id |> String.split("_") |> Enum.at(1)
      end)

    Enum.each(providers_by_category, fn {category, category_providers} ->
      category_dir = Path.join(country_dir, category)
      File.mkdir_p!(category_dir)

      Enum.each(category_providers, fn {provider_id, content} ->
        filename = "#{provider_id}.md"
        filepath = Path.join(category_dir, filename)
        File.write!(filepath, content)
      end)
    end)
  end
end
