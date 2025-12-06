#!/usr/bin/env elixir

# Advanced OSINT Multi-Engine Operation
# Target: REDACTED@idwager.com

defmodule AdvancedOSINTOperation do
  require Logger

  @target_email "REDACTED@idwager.com"

  def execute do
    Logger.info("""
    ============================================================
    ADVANCED OSINT MULTI-ENGINE OPERATION
    ============================================================
    Target: #{@target_email}
    Timestamp: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    ============================================================
    """)

    # Use OsintEngines module for comprehensive search
    case Prismatic.Agents.Osint.OsintEngines.execute(@target_email, %{}) do
      {:ok, result} ->
        Logger.info("OSINT Engines execution successful")
        display_engine_results(result)

        # Generate Google dorks
        case Prismatic.Agents.Osint.OsintEngines.execute_google_dorks(@target_email, %{}) do
          {:ok, dork_result} ->
            Logger.info("Google dorks generated successfully")
            display_dork_results(dork_result)
          {:error, reason} ->
            Logger.error("Failed to generate Google dorks: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.error("OSINT Engines execution failed: #{inspect(reason)}")
    end

    # Execute web crawl on the domain
    domain_url = "http://#{extract_domain(@target_email)}"
    case Prismatic.Agents.Osint.OsintEngines.execute_web_crawl(domain_url, %{}) do
      {:ok, crawl_result} ->
        Logger.info("Web crawl successful")
        display_crawl_results(crawl_result)
      {:error, reason} ->
        Logger.error("Web crawl failed: #{inspect(reason)}")
    end
  end

  defp display_engine_results(result) do
    Logger.info("""

    ============================================================
    OSINT ENGINE RESULTS
    ============================================================
    Agent: #{result.agent_id}
    Artifact Type: #{result.artifact_type}
    Confidence: #{result.confidence}
    Source: #{result.source}

    DOMAIN INTELLIGENCE:
    #{format_map(result.data.domain_intelligence)}

    POTENTIAL SOCIAL PROFILES:
    #{format_list(result.data.potential_social_profiles)}

    SEARCH SUGGESTIONS:
    #{format_list(result.data.search_suggestions)}

    METADATA:
    Real Data: #{result.metadata.real_data}
    Sources Queried: #{inspect(result.metadata.sources_queried)}
    Generated At: #{result.metadata.generated_at}
    ============================================================
    """)
  end

  defp display_dork_results(result) do
    Logger.info("""

    ============================================================
    GOOGLE DORKING RESULTS
    ============================================================
    Agent: #{result.agent_id}
    Dorks Generated: #{result.data.dorks_generated}
    Categories: #{inspect(result.data.categories)}

    GENERATED DORKS:
    #{format_dorks(result.data.dorks)}

    Note: #{result.data.note}
    ============================================================
    """)
  end

  defp display_crawl_results(result) do
    Logger.info("""

    ============================================================
    WEB CRAWL RESULTS
    ============================================================
    Agent: #{result.agent_id}
    URL: #{result.data.url}
    Crawled: #{result.data.crawled}

    #{if result.data.crawled do
      """
      Content Length: #{result.data.content_length} bytes
      Extracted Emails: #{inspect(result.data.extracted_emails)}
      Technologies Detected: #{inspect(result.data.technologies_detected)}
      Links Found: #{length(result.data.extracted_links || [])}
      """
    else
      "Error: #{result.data.error}"
    end}
    ============================================================
    """)
  end

  defp format_map(nil), do: "No data available"
  defp format_map(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} ->
      "  #{k}: #{format_value(v)}"
    end)
    |> Enum.join("\n")
  end

  defp format_list(nil), do: "No data available"
  defp format_list(list) when is_list(list) do
    list
    |> Enum.map(fn item ->
      case item do
        %{platform: platform, url: url} ->
          "  - #{platform}: #{url}"
        item when is_binary(item) ->
          "  - #{item}"
        _ ->
          "  - #{inspect(item)}"
      end
    end)
    |> Enum.join("\n")
  end

  defp format_dorks(nil), do: "No dorks generated"
  defp format_dorks(dorks) when is_list(dorks) do
    dorks
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, queries} ->
      queries_str = queries
        |> Enum.map(fn q -> "    #{q.query}" end)
        |> Enum.join("\n")

      "  #{category}:\n#{queries_str}"
    end)
    |> Enum.join("\n\n")
  end

  defp format_value(value) when is_map(value), do: inspect(value, pretty: true, limit: :infinity)
  defp format_value(value) when is_list(value) do
    if length(value) > 0 do
      "\n" <> Enum.map(value, fn v -> "    - #{inspect(v)}" end) |> Enum.join("\n")
    else
      "[]"
    end
  end
  defp format_value(value), do: inspect(value)

  defp extract_domain(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      _ -> ""
    end
  end
end

# Execute the advanced operation
AdvancedOSINTOperation.execute()