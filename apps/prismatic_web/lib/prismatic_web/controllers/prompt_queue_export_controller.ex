defmodule PrismaticWeb.PromptQueueExportController do
  @moduledoc """
  Controller for exporting Prompt Queue execution history in various formats.

  Supports:
  - JSON export with full score breakdown
  - CSV export with essential metrics
  - Real-time export generation (<5s for 1000+ records)

  Part of A3: Export + Visualization (Mycelial Unlock Plan)
  """

  use PrismaticWeb, :controller

  alias Prismatic.Prompts.PromptQueue

  @doc """
  Export queue history as JSON with complete score breakdown.

  ## Query Parameters
    - `limit` - Number of items to export (default: 100, max: 1000)
    - `offset` - Pagination offset (default: 0)
    - `status` - Filter by status (queued, running, succeeded, failed, cancelled)
    - `format` - "pretty" for human-readable JSON (default: compact)

  ## Response Format
  ```json
  {
    "metadata": {
      "exported_at": "2025-10-29T12:00:00.000000Z",
      "total_records": 100,
      "filters": {...}
    },
    "items": [
      {
        "uuid": "550e8400-...",
        "source": "prompt_ide",
        "client": "claude",
        "status": "succeeded",
        "priority": 100,
        "created_at": "2025-10-29T11:00:00.000000Z",
        "runs": [
          {
            "started_at": "2025-10-29T11:00:01.000000Z",
            "finished_at": "2025-10-29T11:00:01.350Z",
            "duration_ms": 350,
            "status": "succeeded",
            "metrics": {
              "score": 92.5,
              "score_breakdown": {
                "latency_score": 95.0,
                "reliability_score": 100.0,
                "token_efficiency": 98.0,
                "cost_efficiency": 100.0
              },
              "latency_ms": 350,
              "tokens_used": 480,
              "tokens_requested": 500,
              "cost_cents": 0.14,
              "provider": "claude"
            }
          }
        ]
      }
    ]
  }
  ```
  """
  @spec export_json(term(), term()) :: term()
  def export_json(conn, params) do
    with {:ok, options} <- parse_export_options(params),
         {:ok, items} <- fetch_export_data(options) do
      response = %{
        metadata: %{
          exported_at: DateTime.truncate(DateTime.utc_now(), :second),
          total_records: length(items),
          filters: Map.take(options, [:status, :limit, :offset])
        },
        items: Enum.map(items, &format_item_for_json/1)
      }

      conn
      |> put_resp_content_type("application/json")
      |> put_resp_header(
        "content-disposition",
        ~s(attachment; filename="queue_export_#{timestamp()}.json")
      )
      |> json(response)
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: inspect(reason)})
    end
  end

  @doc """
  Export queue history as CSV with essential metrics.

  ## CSV Columns
  1. UUID - Unique identifier
  2. Source - Origin system (prompt_ide, api)
  3. Client - LLM provider (claude, openai, local)
  4. Status - Execution status
  5. Priority - Queue priority
  6. Score - Overall quality score (0-100)
  7. Latency (ms) - Execution latency
  8. Tokens Used - Token consumption
  9. Cost (cents) - Execution cost
  10. Created At - Timestamp
  11. Duration (ms) - Total execution time

  ## Query Parameters
    - `limit` - Number of items to export (default: 100, max: 1000)
    - `offset` - Pagination offset (default: 0)
    - `status` - Filter by status

  ## Response
  Returns CSV file with proper headers and UTF-8 encoding.
  """
  @spec export_csv(term(), term()) :: term()
  def export_csv(conn, params) do
    with {:ok, options} <- parse_export_options(params),
         {:ok, items} <- fetch_export_data(options) do
      csv_content = generate_csv(items)

      conn
      |> put_resp_content_type("text/csv")
      |> put_resp_header(
        "content-disposition",
        ~s(attachment; filename="queue_export_#{timestamp()}.csv")
      )
      |> send_resp(200, csv_content)
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: inspect(reason)})
    end
  end

  # Private Functions

  defp parse_export_options(params) do
    limit = parse_integer(params["limit"], default: 100, max: 1000)
    offset = parse_integer(params["offset"], default: 0, max: 10_000)

    options = %{
      limit: limit,
      offset: offset,
      status: params["status"]
    }

    {:ok, options}
  end

  defp parse_integer(value, opts) do
    default = Keyword.get(opts, :default, 0)
    max = Keyword.get(opts, :max, 1000)

    case Integer.parse(value || "#{default}") do
      {int, _} -> min(int, max)
      :error -> default
    end
  end

  defp fetch_export_data(options) do
    filters = maybe_add_filter([], :status, Map.get(options, :status))

    history_options = [
      limit: Map.get(options, :limit),
      offset: Map.get(options, :offset)
    ]

    items =
      case filters do
        [] -> PromptQueue.history(history_options)
        _ -> filter_items(PromptQueue.history(history_options), filters)
      end

    {:ok, items}
  end

  defp maybe_add_filter(filters, _key, nil), do: filters

  defp maybe_add_filter(filters, key, value) do
    [{key, value} | filters]
  end

  defp filter_items(items, filters) do
    Enum.filter(items, fn item ->
      Enum.all?(filters, fn {key, value} ->
        Map.get(item, key) == value
      end)
    end)
  end

  defp format_item_for_json(item) do
    %{
      uuid: item.uuid,
      source: item.source,
      client: item.client,
      status: item.status,
      priority: item.priority,
      created_at: item.inserted_at,
      runs: Enum.map(item.runs || [], &format_run_for_json/1)
    }
  end

  defp format_run_for_json(run) do
    %{
      started_at: run.started_at,
      finished_at: run.finished_at,
      duration_ms: calculate_duration_ms(run),
      status: run.status,
      metrics: run.metrics
    }
  end

  defp calculate_duration_ms(%{started_at: started_at, finished_at: finished_at})
       when not is_nil(started_at) and not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  defp calculate_duration_ms(_), do: nil

  defp generate_csv(items) do
    headers = [
      "UUID",
      "Source",
      "Client",
      "Status",
      "Priority",
      "Score",
      "Latency (ms)",
      "Tokens Used",
      "Cost (cents)",
      "Created At",
      "Duration (ms)"
    ]

    rows =
      Enum.map(items, fn item ->
        latest_run = List.first(item.runs || [])
        metrics = latest_run && latest_run.metrics

        [
          item.uuid,
          item.source,
          item.client,
          item.status,
          item.priority,
          extract_score(metrics),
          extract_metric(metrics, "latency_ms"),
          extract_metric(metrics, "tokens_used"),
          extract_metric(metrics, "cost_cents"),
          format_timestamp(item.inserted_at),
          calculate_duration_ms(latest_run || %{})
        ]
      end)

    csv_encode([headers | rows])
  end

  defp extract_score(nil), do: ""

  defp extract_score(metrics) when is_map(metrics) do
    cond do
      Map.has_key?(metrics, :score) -> Float.round(metrics.score, 1)
      Map.has_key?(metrics, "score") -> Float.round(metrics["score"], 1)
      true -> ""
    end
  end

  defp extract_metric(nil, _key), do: ""

  # Safe metrics keys whitelist
  # Note: keeping as inline list to avoid unused module attribute warning
  defp extract_metric(metrics, key) when is_map(metrics) do
    # Try string key first
    case Map.get(metrics, key) do
      nil ->
        # Only convert to atom if in whitelist
        atom_key =
          case key do
            k when k in ["latency_ms", "tokens_used", "cost_cents", "score", "provider", "tokens_requested"] ->
              String.to_existing_atom(k)

            _ ->
              nil
          end

        if atom_key, do: Map.get(metrics, atom_key, ""), else: ""

      value ->
        value
    end
  end

  defp format_timestamp(nil), do: ""

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_timestamp(%NaiveDateTime{} = naive) do
    naive
    |> DateTime.from_naive!("Etc/UTC")
    |> format_timestamp()
  end

  defp csv_encode(rows) do
    Enum.map_join(rows, "\n", &csv_encode_row/1)
  end

  defp csv_encode_row(row) do
    Enum.map_join(row, ",", &csv_encode_field/1)
  end

  defp csv_encode_field(value) when is_binary(value) do
    if String.contains?(value, [",", "\"", "\n"]) do
      escaped = String.replace(value, "\"", "\"\"")
      "\"#{escaped}\""
    else
      value
    end
  end

  defp csv_encode_field(value) when is_number(value), do: to_string(value)
  defp csv_encode_field(nil), do: ""
  defp csv_encode_field(value), do: to_string(value)

  defp timestamp do
    DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y%m%d_%H%M%S")
  end
end
