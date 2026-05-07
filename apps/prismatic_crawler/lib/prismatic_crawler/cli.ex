defmodule PrismaticCrawler.CLI do
  @moduledoc """
  Command-line interface for intelligent business intelligence crawling.

  Handles fuzzy/incomplete search queries with comprehensive due diligence.
  """

  require Logger

  alias PrismaticCrawler.{PodnikatelCrawler, SearchStrategy, StateManager}

  @doc """
  Main CLI entry point for company intelligence gathering.

  Examples:
    search_company("Martin Pavlik, Padeliky, Brno")
    search_company("ACME s.r.o.")
    search_company("restaurant Prague")
  """
  @spec search_company(term(), term()) :: term()
  def search_company(query_string, opts \\ []) do
    Logger.info("\n🔍 PRISMATIC BUSINESS INTELLIGENCE CRAWLER")
    Logger.info("=" |> String.duplicate(50))
    Logger.info("Query: #{query_string}")
    Logger.info("Started at: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}")
    Logger.info("")

    # Parse and enhance the search query
    search_strategies = SearchStrategy.analyze_query(query_string)

    Logger.info("🧠 INTELLIGENT QUERY ANALYSIS:")
    Logger.info("  Detected components: #{inspect(search_strategies.components)}")
    Logger.info("  Search strategies: #{length(search_strategies.strategies)} variants")
    Logger.info("  Confidence level: #{search_strategies.confidence_level}%")
    Logger.info("")

    # Execute comprehensive search
    results = execute_comprehensive_search(search_strategies, opts)

    # Display results
    display_results(results, query_string)

    results
  end

  @doc """
  Get status of ongoing searches.
  """
  @spec list_active_searches() :: list()
  def list_active_searches do
    sessions = StateManager.list_sessions()

    Logger.info("\n📊 ACTIVE SEARCH SESSIONS:")
    Logger.info("=" |> String.duplicate(30))

    case sessions do
      [] ->
        Logger.info("No active sessions found.")

      _ ->
        Enum.each(sessions, fn session ->
          Logger.info("#{session.session_id}")
          Logger.info("  Site: #{session.site}")
          Logger.info("  Status: #{session.status}")
          Logger.info("  Progress: #{session.progress}%")
          Logger.info("  Started: #{session.start_time |> DateTime.to_string()}")
          Logger.info("")
        end)
    end
  end

  ## Private Functions

  defp execute_comprehensive_search(search_strategies, opts) do
    all_results = []

    Logger.info("🚀 EXECUTING COMPREHENSIVE SEARCH:")
    Logger.info("")

    Enum.with_index(search_strategies.strategies, 1)
    |> Enum.reduce(all_results, fn {strategy, index}, acc ->
      Logger.info("Strategy #{index}/#{length(search_strategies.strategies)}: #{strategy.query}")
      Logger.info("  Type: #{strategy.type}")
      Logger.info("  Expected relevance: #{strategy.relevance}%")

      case execute_single_strategy(strategy, opts) do
        {:ok, results} ->
          Logger.info("  ✅ Found #{length(results)} results")
          Logger.info("")
          acc ++ results

        {:error, reason} ->
          Logger.info("  ❌ Failed: #{inspect(reason)}")
          Logger.info("")
          acc
      end
    end)
  end

  defp execute_single_strategy(strategy, opts) do
    # Start crawler for this strategy
    {:ok, crawler_pid} = PodnikatelCrawler.search_company(strategy.query, opts)

    # Monitor progress
    monitor_search_progress(crawler_pid, strategy.query)

    # Get final results
    companies = PodnikatelCrawler.get_companies(strategy.query)
    {:ok, companies}

  rescue
    error ->
      Logger.error("Search strategy failed: #{inspect(error)}")
      {:error, error}
  end

  defp monitor_search_progress(_crawler_pid, query) do
    Stream.iterate(0, &(&1 + 1))
    |> Enum.reduce_while(nil, fn _iteration, _acc ->
      case PodnikatelCrawler.get_progress(query) do
        progress when is_map(progress) ->
          if progress.completion_percentage >= 100 do
            Logger.info("    Completed: #{progress.companies_found} companies found")
            {:halt, :done}
          else
            Logger.info("    Progress: #{progress.completion_percentage}% (Page #{progress.current_page}/#{progress.total_pages || "?"})")
            # ARCHER SUPREME CHARLIE SQUAD FIX: Responsive monitoring with early termination
            receive do
              {:stop_monitoring} -> {:halt, :stopped}
              {:force_refresh} -> {:cont, nil}
            after
              2000 -> {:cont, nil}
            end
          end

        _ ->
          receive do
            {:stop_monitoring} -> {:halt, :stopped}
          after
            1000 -> {:cont, nil}
          end
      end
    end)
  end

  defp display_results(results, original_query) do
    Logger.info("\n📋 COMPREHENSIVE BUSINESS INTELLIGENCE REPORT")
    Logger.info("=" |> String.duplicate(50))
    Logger.info("Original query: #{original_query}")
    Logger.info("Total companies found: #{length(results)}")
    Logger.info("Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}")
    Logger.info("")

    if Enum.empty?(results) do
      Logger.info("❌ No companies found matching the criteria.")
      suggest_alternative_searches(original_query)
    else
      # Group and rank results
      ranked_results = rank_results_by_relevance(results, original_query)

      # Display top matches
      Logger.info("🏆 TOP MATCHES:")
      ranked_results
      |> Enum.take(5)
      |> Enum.with_index(1)
      |> Enum.each(&display_company_summary(&1, :detailed))

      # Display statistics
      display_search_statistics(ranked_results)

      # Export options
      offer_export_options(ranked_results, original_query)
    end
  end

  defp rank_results_by_relevance(results, original_query) do
    query_tokens =
      original_query
      |> String.downcase()
      |> String.split(~r/[,\s]+/)
      |> Enum.filter(&(String.length(&1) > 1))

    results
    |> Enum.map(fn company ->
      relevance_score = calculate_relevance_score(company, query_tokens)
      Map.put(company, :relevance_score, relevance_score)
    end)
    |> Enum.sort_by(& &1.relevance_score, :desc)
  end

  defp calculate_relevance_score(company, query_tokens) do
    company_text = [
      company.name,
      company.description,
      company.preview_data.location,
      Enum.join(company.preview_data.tags || [], " ")
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
    |> String.downcase()

    Enum.reduce(query_tokens, 0, fn token, score ->
      if String.contains?(company_text, token) do
        score + 10
      else
        score
      end
    end)
  end

  defp display_company_summary({company, index}, detail_level) do
    Logger.info("#{index}. #{company.name}")

    if detail_level == :detailed do
      Logger.info("   📍 Location: #{company.preview_data.location || "Not specified"}")
      Logger.info("   📞 Phone: #{company.preview_data.phone || "Not available"}")
      Logger.info("   🌐 Website: #{company.preview_data.website || "Not available"}")
      Logger.info("   ⭐ Rating: #{company.preview_data.rating || "Not rated"}")

      if company.description && company.description != "" do
        description = String.slice(company.description, 0, 100)
        Logger.info("   📝 Description: #{description}#{if String.length(company.description) > 100, do: "...", else: ""}")
      end

      if company.preview_data.tags && company.preview_data.tags != [] do
        Logger.info("   🏷️  Tags: #{Enum.join(company.preview_data.tags, ", ")}")
      end

      Logger.info("   🔗 Source: #{company.url}")
      Logger.info("   🎯 Relevance: #{company.relevance_score || 0}%")
    end

    Logger.info("")
  end

  defp display_search_statistics(results) do
    Logger.info("📊 SEARCH STATISTICS:")

    # Location distribution
    locations =
      results
      |> Enum.map(&(&1.preview_data.location))
      |> Enum.filter(& &1 && &1 != "")
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_loc, count} -> count end, :desc)
      |> Enum.take(5)

    if locations != [] do
      Logger.info("  📍 Top locations:")
      Enum.each(locations, fn {location, count} ->
        Logger.info("    #{location}: #{count} companies")
      end)
    end

    # Rating distribution
    ratings =
      results
      |> Enum.map(&(&1.preview_data.rating))
      |> Enum.filter(& &1)

    if ratings != [] do
      avg_rating = Enum.sum(ratings) / length(ratings) |> Float.round(2)
      IO.puts("  ⭐ Average rating: #{avg_rating} (#{length(ratings)} rated companies)")
    end

    # Data completeness
    complete_profiles =
      results
      |> Enum.count(fn company ->
        !is_nil(company.preview_data.phone) &&
        !is_nil(company.preview_data.location) &&
        !is_nil(company.description)
      end)

    completion_rate = (complete_profiles / length(results) * 100) |> Float.round(1)
    IO.puts("  📈 Profile completeness: #{completion_rate}% (#{complete_profiles}/#{length(results)})")
    Logger.info("")
  end

  defp suggest_alternative_searches(original_query) do
    Logger.info("💡 SUGGESTIONS:")

    # Extract potential components for alternative searches
    tokens = String.split(original_query, ~r/[,\s]+/)

    Logger.info("  Try searching for individual components:")
    Enum.each(tokens, fn token ->
      if String.length(token) > 2 do
        Logger.info("    - #{token}")
      end
    end)

    Logger.info("  Try broader search terms:")
    Logger.info("    - Use only the company/person name")
    Logger.info("    - Use only the location")
    Logger.info("    - Use only the business type")
    Logger.info("")
  end

  defp offer_export_options(results, query) do
    Logger.info("💾 EXPORT OPTIONS:")
    Logger.info("  1. JSON export")
    Logger.info("  2. CSV export")
    Logger.info("  3. Detailed HTML report")
    Logger.info("  4. Meilisearch index (already indexed)")
    Logger.info("")

    case IO.gets("Select export option (1-4, or Enter to skip): ") |> String.trim() do
      "1" -> export_json(results, query)
      "2" -> export_csv(results, query)
      "3" -> export_html(results, query)
      "4" -> Logger.info("Data already indexed in Meilisearch for semantic search!")
      _ -> Logger.info("Export skipped.")
    end
  end

  defp export_json(results, query) do
    filename = "business_intelligence_#{sanitize_filename(query)}_#{timestamp()}.json"

    export_data = %{
      query: query,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      total_results: length(results),
      companies: results
    }

    case File.write(filename, Jason.encode!(export_data, pretty: true)) do
      :ok -> Logger.info("✅ JSON exported to: #{filename}")
      {:error, reason} -> Logger.info("❌ Export failed: #{inspect(reason)}")
    end
  end

  defp export_csv(results, query) do
    filename = "business_intelligence_#{sanitize_filename(query)}_#{timestamp()}.csv"

    headers = ["Name", "Location", "Phone", "Website", "Rating", "Description", "Source URL"]

    csv_content = [
      Enum.join(headers, ","),
      results
      |> Enum.map(fn company ->
        [
          escape_csv(company.name),
          escape_csv(company.preview_data.location || ""),
          escape_csv(company.preview_data.phone || ""),
          escape_csv(company.preview_data.website || ""),
          company.preview_data.rating || "",
          escape_csv(String.slice(company.description || "", 0, 100)),
          escape_csv(company.url)
        ]
        |> Enum.join(",")
      end)
    ]
    |> Enum.join("\n")

    case File.write(filename, csv_content) do
      :ok -> Logger.info("✅ CSV exported to: #{filename}")
      {:error, reason} -> Logger.info("❌ Export failed: #{inspect(reason)}")
    end
  end

  defp export_html(results, query) do
    filename = "business_intelligence_#{sanitize_filename(query)}_#{timestamp()}.html"

    html_content = """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Business Intelligence Report - #{query}</title>
      <meta charset="utf-8">
      <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        .header { background: #f5f5f5; padding: 20px; border-radius: 8px; }
        .company { border: 1px solid #ddd; margin: 20px 0; padding: 20px; border-radius: 8px; }
        .company h3 { color: #2c3e50; margin-top: 0; }
        .meta { color: #666; font-size: 0.9em; }
        .tags { background: #e8f4f8; padding: 10px; border-radius: 4px; margin: 10px 0; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>Business Intelligence Report</h1>
        <p><strong>Query:</strong> #{query}</p>
        <p><strong>Generated:</strong> #{DateTime.utc_now() |> DateTime.truncate(:second)}</p>
        <p><strong>Total Results:</strong> #{length(results)}</p>
      </div>

      #{Enum.map_join(results, "\n", &company_to_html/1)}
    </body>
    </html>
    """

    case File.write(filename, html_content) do
      :ok -> Logger.info("✅ HTML report exported to: #{filename}")
      {:error, reason} -> Logger.info("❌ Export failed: #{inspect(reason)}")
    end
  end

  defp company_to_html(company) do
    """
    <div class="company">
      <h3>#{escape_html(company.name)}</h3>
      <div class="meta">
        <p><strong>Location:</strong> #{escape_html(company.preview_data.location || "Not specified")}</p>
        <p><strong>Phone:</strong> #{escape_html(company.preview_data.phone || "Not available")}</p>
        <p><strong>Website:</strong> #{if company.preview_data.website, do: "<a href=\"#{company.preview_data.website}\">#{escape_html(company.preview_data.website)}</a>", else: "Not available"}</p>
        <p><strong>Rating:</strong> #{company.preview_data.rating || "Not rated"}</p>
      </div>
      #{if company.description, do: "<p>#{escape_html(company.description)}</p>", else: ""}
      #{if company.preview_data.tags && company.preview_data.tags != [], do: "<div class=\"tags\"><strong>Tags:</strong> #{Enum.join(company.preview_data.tags, ", ")}</div>", else: ""}
      <p class="meta"><a href="#{company.url}">View Original</a></p>
    </div>
    """
  end

  defp escape_csv(text) do
    if String.contains?(text, [",", "\"", "\n"]) do
      "\"#{String.replace(text, "\"", "\"\"")}\""
    else
      text
    end
  end

  defp escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end

  defp sanitize_filename(text) do
    text
    |> String.replace(~r/[^\w\s-]/, "")
    |> String.replace(~r/\s+/, "_")
    |> String.downcase()
  end

  defp timestamp do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
  end
end
