defmodule PrismaticDd.Sources.Isds do
  @moduledoc """
  DD Source for Czech ISDS (Informační Systém Datových Schránek).

  Self-registering source that searches Czech Data Boxes (Datové Schránky)
  and normalizes them into DD entities. Supports OVM (government), PO (legal entities),
  PFO (business persons), and FO (natural persons) box types.

  Uses the PrismaticIsds SOAP client for data retrieval via the /DS/df search endpoint.
  """

  use PrismaticDd.Source

  register_source(%{
    slug: "isds",
    name: "Czech Data Box Registry (ISDS)",
    description: "Czech government Data Box system - official electronic communication registry",
    group: :isds,
    entity_type: :mixed,
    estimated_count: 5_000,
    refresh_interval_hours: 168,
    has_static_fallback: false,
    tags: ["czech", "government", "data-box", "datova-schranka", "isds", "official"]
  })

  @box_type_labels %{
    OVM: "government",
    PO: "company",
    PFO: "business_person",
    FO: "person"
  }

  @impl PrismaticDd.Source
  def fetch(opts) do
    query = Keyword.get(opts, :query)
    criteria = Keyword.get(opts, :criteria, [])
    limit = Keyword.get(opts, :limit)

    result =
      cond do
        query != nil ->
          PrismaticIsds.Operations.Search.isds_search(query, opts)

        criteria != [] ->
          PrismaticIsds.Operations.Search.find_data_box(criteria)

        true ->
          {:error, :no_search_criteria}
      end

    case result do
      {:ok, boxes} ->
        raw_maps = Enum.map(boxes, &data_box_to_map/1)
        limited = if limit, do: Enum.take(raw_maps, limit), else: raw_maps
        {:ok, limited}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl PrismaticDd.Source
  def normalize(raw_data) do
    box_id = Map.get(raw_data, "id", "unknown")
    box_type = Map.get(raw_data, "type")
    name = Map.get(raw_data, "name", "Unknown")

    entity_type = Map.get(@box_type_labels, box_type, "mixed")

    %{
      name: name,
      type: entity_type,
      source_id: "isds-#{box_id}",
      identifiers: build_identifiers(raw_data),
      attributes: %{
        "data_box_id" => box_id,
        "data_box_type" => to_string(box_type),
        "data_box_type_label" => entity_type,
        "ico" => Map.get(raw_data, "ico"),
        "email" => Map.get(raw_data, "email"),
        "address_street" => Map.get(raw_data, "address_street"),
        "address_city" => Map.get(raw_data, "address_city"),
        "address_zip" => Map.get(raw_data, "address_zip"),
        "address_state" => Map.get(raw_data, "address_state"),
        "nationality" => Map.get(raw_data, "nationality"),
        "active" => Map.get(raw_data, "active"),
        "open_addressing" => Map.get(raw_data, "open_addressing"),
        "source" => "Czech ISDS (Datové Schránky)"
      }
    }
  end

  @impl PrismaticDd.Source
  def extract_relationships(raw_data, entity_id) do
    ico = Map.get(raw_data, "ico")

    if ico && ico != "" do
      [
        %{
          from_source_id: entity_id,
          to_source_id: "ares-#{ico}",
          type: "registered_as",
          attributes: %{
            "source" => "isds",
            "confidence" => 0.95,
            "ico" => ico,
            "link_type" => "isds_to_ares"
          }
        }
      ]
    else
      []
    end
  end

  defp data_box_to_map(%PrismaticIsds.Types.DataBox{} = box) do
    %{
      "id" => box.id,
      "type" => box.type,
      "name" => box.name,
      "ico" => box.ico,
      "birth_date" => box.birth_date,
      "address_street" => box.address_street,
      "address_city" => box.address_city,
      "address_zip" => box.address_zip,
      "address_state" => box.address_state,
      "nationality" => box.nationality,
      "email" => box.email,
      "phone" => box.phone,
      "active" => box.active,
      "open_addressing" => box.open_addressing
    }
  end

  defp build_identifiers(raw_data) do
    %{}
    |> maybe_put("data_box_id", Map.get(raw_data, "id"))
    |> maybe_put("ico", Map.get(raw_data, "ico"))
    |> maybe_put("email", Map.get(raw_data, "email"))
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
