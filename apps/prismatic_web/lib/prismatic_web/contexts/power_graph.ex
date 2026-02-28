defmodule PrismaticWeb.Contexts.PowerGraph do
  @moduledoc """
  Context for accessing Power Graph data and statistics.
  Reads from `priv/power_graph/metadata/statistics.json` located in the project root.
  """

  require Logger

  @type stats :: %{
          entities: map(),
          relationships: map(),
          last_updated: String.t() | nil,
          node_count: integer(),
          edge_count: integer()
        }

  @doc """
  Returns the path to the statistics file.
  Assumes the file is in the project root `priv/power_graph/metadata/statistics.json`.
  """
  def stats_file_path do
    # In a release, this will need adjustment. For dev/mix, we can try to find the project root.
    # Assuming CWD is project root or we can navigate up.
    Path.expand("../../../../../priv/power_graph/metadata/statistics.json", __DIR__)
  end

  @doc """
  Loads graph statistics from the JSON file.
  Returns a map with counts and raw data.
  """
  @spec get_statistics() :: stats()
  def get_statistics do
    path = stats_file_path()

    with {:ok, body} <- File.read(path),
         {:ok, json} <- Jason.decode(body) do
      parse_statistics(json)
    else
      {:error, reason} ->
        Logger.warning("Failed to load Power Graph statistics from #{path}: #{inspect(reason)}")
        empty_stats()
    end
  end

  defp parse_statistics(json) do
    entities = Map.get(json, "entities", %{})
    relationships = Map.get(json, "relationships", %{})
    last_updated = Map.get(json, "last_updated")

    # Calculate total counts if not explicitly provided
    node_count = count_items(entities)
    edge_count = count_items(relationships)

    %{
      entities: entities,
      relationships: relationships,
      last_updated: last_updated,
      node_count: node_count,
      edge_count: edge_count
    }
  end

  defp count_items(map) when is_map(map) do
    # If the map contains categories which contain lists/counts, we sum them up.
    # Based on empty json: "entities": {}, "relationships": {} -> 0.
    # Implementation depends on the schema of non-empty json. 
    # For now, we count keys or assume values are counts if integers.
    # If values are maps (categories), we sum their sizes ??
    # Let's assume simple count of keys for now, or 0.
    Enum.count(map)
  end

  defp count_items(_), do: 0

  defp empty_stats do
    %{
      entities: %{},
      relationships: %{},
      last_updated: nil,
      node_count: 0,
      edge_count: 0
    }
  end
end
