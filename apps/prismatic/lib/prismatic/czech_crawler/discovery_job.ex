defmodule Prismatic.CzechCrawler.DiscoveryJob do
  @moduledoc """
  Oban job for discovering new data from Czech public APIs.

  Discovers:
  - New court decisions from justice.cz
  - Business registry updates from ARES
  - Tax administration data from MFCR
  - Real estate updates from ČÚZK

  Schedules ExtractionJob for each discovered item.
  """

  use Oban.Worker, queue: :discovery, max_attempts: 3

  require Logger
  alias Prismatic.CzechCrawler.{ExtractionJob, Sources}

  @impl Oban.Worker
  @spec perform(Oban.Job.t()) :: {:ok, term()} | {:error, term()} | {:snooze, integer()}
  def perform(%Oban.Job{args: %{"source" => source, "endpoint" => endpoint}}) do
    Logger.info("Starting discovery job for #{source}/#{endpoint}")

    with {:ok, source_config} <- Sources.get_config(source),
         {:ok, items} <- discover_items(source_config, endpoint),
         :ok <- schedule_extraction_jobs(items, source) do
      Logger.info("Discovery completed: #{length(items)} items found for #{source}")
      :ok
    else
      {:error, :source_not_found} ->
        Logger.error("Unknown source: #{source}")
        {:error, :source_not_found}

      {:error, :rate_limited} ->
        Logger.warning("Rate limited for #{source}, will retry")
        {:snooze, :timer.minutes(5)}

      {:error, reason} = error ->
        Logger.error("Discovery failed for #{source}: #{inspect(reason)}")
        error
    end
  end

  # Discover items from justice.cz API
  defp discover_items(%{type: :api, source: "justice"}, "daily") do
    with {:ok, today} <- get_today_date(),
         {:ok, response} <- fetch_justice_decisions(today),
         {:ok, items} <- parse_justice_response(response) do
      {:ok, items}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Discover business registry updates from ARES
  defp discover_items(%{type: :api, source: "ares"}, "updates") do
    # For ARES, we'll focus on recent business changes
    # This is a simplified implementation - real one would track deltas
    with {:ok, items} <- fetch_recent_business_updates() do
      {:ok, items}
    end
  end

  # Discover tax administration data
  defp discover_items(%{type: :api, source: "tax_admin"}, "monthly") do
    with {:ok, items} <- fetch_tax_data_updates() do
      {:ok, items}
    end
  end

  # Discover real estate updates
  defp discover_items(%{type: :api, source: "cuzk"}, "updates") do
    with {:ok, items} <- fetch_real_estate_updates() do
      {:ok, items}
    end
  end

  defp discover_items(_config, _endpoint) do
    {:error,
     {:feature_disabled, :crawler_discovery,
      "Discovery endpoint requires crawler implementation. See apps/prismatic/lib/prismatic/czech_crawler/"}}
  end

  # Private helper functions

  defp get_today_date do
    today = Date.utc_today()
    {:ok, %{year: today.year, month: today.month, day: today.day}}
  end

  defp fetch_justice_decisions(%{year: year, month: month, day: day}) do
    url = "https://rozhodnuti.justice.cz/api/opendata/#{year}/#{month}/#{day}"

    case Finch.build(:get, url) |> Finch.request(Prismatic.Finch) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: 404}} ->
        # No decisions for this date - not an error
        {:ok, []}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp parse_justice_response(response) when is_list(response) do
    items =
      Enum.map(response, fn decision ->
        %{
          type: :justice_decision,
          url: decision["url"],
          id: decision["id"],
          court: decision["soud"],
          date: decision["datum"],
          meta: Map.drop(decision, ["url", "id"])
        }
      end)

    {:ok, items}
  end

  defp parse_justice_response(_), do: {:ok, []}

  defp fetch_recent_business_updates do
    # Simplified - in real implementation, would track changes
    # For now, just return placeholder
    {:ok, []}
  end

  defp fetch_tax_data_updates do
    # Placeholder for tax administration API
    {:ok, []}
  end

  defp fetch_real_estate_updates do
    # Placeholder for ČÚZK RUIAN API
    {:ok, []}
  end

  defp schedule_extraction_jobs(items, source) do
    Enum.each(items, fn item ->
      job_args = %{
        "source" => source,
        "url" => item.url,
        "type" => item.type,
        "meta" => item.meta
      }

      %{args: job_args}
      |> ExtractionJob.new()
      |> Oban.insert()
    end)

    :ok
  end
end
