defmodule PrismaticWeb.CzechEntitiesController do
  @moduledoc """
  Controller for Czech entity exports (CSV, JSON).
  """

  use PrismaticWeb, :controller

  import Ecto.Query

  alias Prismatic.Catch.Evidence
  alias Prismatic.Repo

  @doc """
  Export Czech entities to CSV format.

  Query parameters:
  - q: Search query (optional)
  - type: Entity type filter (legal, corporate, financial, real_estate, all)
  - limit: Maximum rows to export (default: 10000)
  """
  @spec export_csv(term(), term()) :: term()
  def export_csv(conn, params) do
    query_string = params["q"] || ""
    type = String.to_existing_atom(params["type"] || "all")
    limit = min(String.to_integer(params["limit"] || "10000"), 50_000)

    entities = fetch_entities_for_export(query_string, type, limit)

    csv_content = generate_csv(entities)

    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(:basic)
    filename = "czech_entities_#{type}_#{timestamp}.csv"

    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
    |> send_resp(200, csv_content)
  end

  @doc """
  Export Czech entities to JSON format.
  """
  @spec export_json(term(), term()) :: term()
  def export_json(conn, params) do
    query_string = params["q"] || ""
    type = String.to_existing_atom(params["type"] || "all")
    limit = min(String.to_integer(params["limit"] || "10000"), 50_000)

    entities = fetch_entities_for_export(query_string, type, limit)

    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(:basic)
    filename = "czech_entities_#{type}_#{timestamp}.json"

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
    |> json(%{
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      total_count: length(entities),
      filters: %{query: query_string, type: type},
      entities: Enum.map(entities, &serialize_entity/1)
    })
  end

  # Private functions

  defp fetch_entities_for_export(query_string, type, limit) do
    base_query =
      from(e in Evidence,
        where: fragment("? -> 'crawler_source' IS NOT NULL", e.meta),
        order_by: [desc: e.inserted_at]
      )

    query_with_type =
      if type == :all do
        base_query
      else
        from(e in base_query,
          where: fragment("? ->> 'data_classification' = ?", e.meta, ^to_string(type))
        )
      end

    query_with_search =
      if query_string == "" do
        query_with_type
      else
        search_pattern = "%#{query_string}%"

        from(e in query_with_type,
          where:
            ilike(e.extracted_text, ^search_pattern) or
              ilike(fragment("? ->> 'source_url'", e.meta), ^search_pattern)
        )
      end

    query_with_search
    |> limit(^limit)
    |> Repo.all()
  end

  defp generate_csv(entities) do
    headers = [
      "ID",
      "Type",
      "Data Classification",
      "Source URL",
      "Extracted Text (First 500 chars)",
      "IČO",
      "Crawler Source",
      "Created At",
      "Updated At"
    ]

    rows =
      Enum.map(entities, fn entity ->
        [
          entity.id,
          entity.type || "",
          get_in(entity.meta, ["data_classification"]) || "",
          get_in(entity.meta, ["source_url"]) || entity.source_url || "",
          truncate_text(entity.extracted_text, 500),
          get_in(entity.meta, ["ico"]) || "",
          get_in(entity.meta, ["crawler_source"]) || "",
          DateTime.to_iso8601(entity.inserted_at),
          DateTime.to_iso8601(entity.updated_at)
        ]
      end)

    Enum.map_join([headers | rows], "\n", &csv_row/1)
  end

  defp csv_row(fields) do
    Enum.map_join(fields, ",", &escape_csv_field/1)
  end

  defp escape_csv_field(nil), do: ""

  defp escape_csv_field(field) when is_binary(field) do
    # Escape quotes and wrap field in quotes if it contains special characters
    escaped = String.replace(field, "\"", "\"\"")

    if String.contains?(field, [",", "\"", "\n", "\r"]) do
      "\"#{escaped}\""
    else
      escaped
    end
  end

  defp escape_csv_field(field), do: to_string(field)

  defp truncate_text(nil, _max_length), do: ""
  defp truncate_text(text, max_length) when byte_size(text) <= max_length, do: text

  defp truncate_text(text, max_length) do
    String.slice(text, 0, max_length) <> "..."
  end

  defp serialize_entity(entity) do
    %{
      id: entity.id,
      type: entity.type,
      source_url: entity.source_url,
      extracted_text: entity.extracted_text,
      meta: entity.meta,
      inserted_at: entity.inserted_at,
      updated_at: entity.updated_at
    }
  end
end
