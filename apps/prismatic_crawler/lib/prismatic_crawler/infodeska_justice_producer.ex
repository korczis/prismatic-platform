defmodule PrismaticCrawler.InfodeskaJusticeProducer do
  @moduledoc """
  GenStage producer for InfodeskaJustice court discovery.

  Discovers all Czech courts and emits them as Broadway events.
  """

  use GenStage
  require Logger

  alias PrismaticCrawler.HttpClient

  @base_url "https://infodeska.justice.cz"

  defstruct [
    :options,
    :courts,
    :processed_count,
    :total_count,
    :status
  ]

  def start_link(options) do
    GenStage.start_link(__MODULE__, options, name: __MODULE__)
  end

  @impl true
  def init(options) do
    Logger.info("Starting InfodeskaJustice court producer with options: #{inspect(options)}")

    state = %__MODULE__{
      options: parse_options(options),
      courts: [],
      processed_count: 0,
      total_count: 0,
      status: :initializing
    }

    # Start court discovery
    send(self(), :discover_courts)

    {:producer, state}
  end

  @impl true
  def handle_demand(demand, state) when state.status == :ready do
    {events, new_state} = take_events(demand, state)

    if length(events) > 0 do
      Logger.info("Producing #{length(events)} court events (#{new_state.processed_count}/#{new_state.total_count})")
    end

    {:noreply, events, new_state}
  end

  @impl true
  def handle_demand(_demand, state) do
    # Not ready yet, return empty events
    {:noreply, [], state}
  end

  @impl true
  def handle_info(:discover_courts, state) do
    Logger.info("Discovering Czech courts from infodeska.justice.cz...")

    case fetch_courts_list() do
      {:ok, courts} ->
        limited_courts = limit_courts(courts, state.options.max_courts)

        Logger.info("Discovered #{length(limited_courts)} courts (limited from #{length(courts)})")

        new_state = %{state |
          courts: limited_courts,
          total_count: length(limited_courts),
          status: :ready
        }

        {:noreply, [], new_state}

      {:error, reason} ->
        Logger.error("Failed to discover courts: #{inspect(reason)}")

        new_state = %{state | status: :failed}
        {:noreply, [], new_state}
    end
  end

  # Take events from courts queue
  defp take_events(demand, state) do
    {courts_to_process, remaining_courts} = Enum.split(state.courts, demand)

    events = Enum.map(courts_to_process, fn court ->
      %Broadway.Message{
        data: %{court: court, options: state.options},
        acknowledger: {__MODULE__, :ack_id, :ack_data}
      }
    end)

    new_state = %{state |
      courts: remaining_courts,
      processed_count: state.processed_count + length(courts_to_process)
    }

    {events, new_state}
  end

  defp parse_options(opts) do
    %{
      max_courts: Keyword.get(opts, :max_courts),
      max_docs_per_court: Keyword.get(opts, :max_docs_per_court, 1000),
      download_pdfs: Keyword.get(opts, :download_pdfs, true),
      index_to_meilisearch: Keyword.get(opts, :index_to_meilisearch, true),
      extract_text: Keyword.get(opts, :extract_text, true),
      meilisearch_url: Keyword.get(opts, :meilisearch_url, "http://localhost:7700"),
      storage_path: "./tmp/infodeska_justice_cz"
    }
  end

  defp limit_courts(courts, nil), do: courts
  defp limit_courts(courts, max), do: Enum.take(courts, max)

  # Court discovery logic (same as original)
  defp fetch_courts_list do
    url = "#{@base_url}/subjekty.aspx?typ=SOUD"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        courts = parse_courts_list(html)
        {:ok, courts}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_courts_list(html) do
    {:ok, document} = Floki.parse_document(html)

    document
    |> Floki.find("a[href*='subjkod=']")
    |> Enum.map(fn element ->
      href = Floki.attribute(element, "href") |> List.first()
      name = Floki.text(element) |> String.trim()

      case extract_subjkod(href) do
        {:ok, subjkod} -> %{name: name, subjkod: subjkod, url: "#{@base_url}/#{href}"}
        :error -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_subjkod(href) do
    case Regex.run(~r/subjkod=(\d+)/, href) do
      [_, subjkod] -> {:ok, subjkod}
      _ -> :error
    end
  end

  # Broadway acknowledger callbacks
  def ack(:ack_id, successful, failed) do
    Logger.debug("Court producer ACK: #{length(successful)} successful, #{length(failed)} failed")
  end

  # Get producer status
  def get_status do
    case GenStage.call(__MODULE__, :get_status) do
      state when is_map(state) -> state
      _ -> %{status: :unknown}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      total_courts: state.total_count,
      processed_courts: state.processed_count,
      remaining_courts: length(state.courts)
    }

    {:reply, status, [], state}
  end
end
