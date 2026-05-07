defmodule Prismatic.Investigations.DataCollector do
  @moduledoc """
  Orchestrates data collection from multiple sources for investigations.

  Executes connectors in parallel, handles errors, and stores results.

  ## Examples

      # Fetch all sources for investigation
      iex> DataCollector.fetch_all(investigation)
      {:ok, %Investigation{}}

      # Fetch specific source
      iex> DataCollector.fetch_source(investigation, "czech_justice")
      {:ok, %DataSourceResult{}}
  """

  require Logger

  alias Prismatic.DataSources.Registry
  alias Prismatic.Investigations.{DataSourceResult, Investigation}

  @doc """
  Fetch data from all configured sources for investigation.

  Executes connectors in parallel based on priority, handles failures gracefully.
  """
  @spec fetch_all(term()) :: {:ok, term()} | {:error, term()}
  def fetch_all(%Investigation{template: template} = investigation) do
    data_sources = get_in(template, ["data_sources"]) || []

    Logger.info("Starting data collection for investigation #{investigation.id}")

    # Group by priority for sequential execution of priority levels
    sources_by_priority =
      data_sources
      |> Enum.group_by(& &1["priority"])
      |> Enum.sort()

    # Execute priority levels sequentially, sources within level in parallel
    results =
      Enum.reduce_while(sources_by_priority, [], fn {priority, sources}, acc ->
        Logger.info("Fetching priority #{priority} sources: #{length(sources)} connectors")

        case fetch_priority_level(investigation, sources) do
          {:ok, level_results} ->
            {:cont, acc ++ level_results}

          {:error, reason} ->
            Logger.error("Priority level #{priority} failed: #{inspect(reason)}")
            {:halt, {:error, {:priority_level_failed, priority, reason}}}
        end
      end)

    case results do
      {:error, _} = error ->
        error

      results when is_list(results) ->
        # Update investigation progress
        total = length(data_sources)
        completed = Enum.count(results, &(&1.status == "completed"))
        progress = round(completed / total * 100)

        # Update progress in investigation metadata
        updated_metadata =
          Map.put(investigation.metadata, "progress", %{
            "percent" => progress,
            "stage" => "research",
            "updated_at" => DateTime.utc_now() |> DateTime.truncate(:second)
          })

        case Prismatic.Investigations.update_investigation(investigation, %{
               metadata: updated_metadata
             }) do
          {:ok, updated_investigation} -> {:ok, updated_investigation}
          {:error, _} -> {:ok, investigation}
        end
    end
  end

  @doc """
  Fetch data from specific source.
  """
  @spec fetch_source(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def fetch_source(%Investigation{} = investigation, connector_name, config \\ %{}) do
    target = %{
      type: investigation.target_type,
      value: investigation.target_value
    }

    # Create result record
    {:ok, result} =
      DataSourceResult.create(%{
        investigation_id: investigation.id,
        connector_name: connector_name,
        status: "fetching"
      })

    # Execute connector
    case Registry.execute(connector_name, target, config) do
      {:ok, data} ->
        DataSourceResult.mark_completed(result, data)

      {:error, reason} ->
        error_msg = "Connector failed: #{inspect(reason)}"
        DataSourceResult.mark_failed(result, error_msg)
    end
  end

  ## Private Functions

  defp fetch_priority_level(investigation, sources) do
    tasks =
      sources
      |> Enum.map(fn source_config ->
        Task.async(fn ->
          fetch_source_with_config(investigation, source_config)
        end)
      end)

    # Wait for all tasks with timeout
    timeout = :timer.minutes(5)

    results =
      Task.await_many(tasks, timeout)
      |> Enum.map(fn
        {:ok, result} -> result
        {:error, reason} -> {:error, reason}
      end)

    if Enum.any?(results, &match?({:error, _}, &1)) do
      errors = Enum.filter(results, &match?({:error, _}, &1))
      {:error, {:some_sources_failed, errors}}
    else
      {:ok, results}
    end
  end

  defp fetch_source_with_config(investigation, source_config) do
    connector_name = source_config["connector"]
    config = source_config["config"] || %{}

    Logger.info("Fetching #{connector_name} for investigation #{investigation.id}")

    fetch_source(investigation, connector_name, config)
  end
end
