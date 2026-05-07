defmodule PrismaticWeb.DD.Cases.Helpers do
  @moduledoc """
  Pure helper modules extracted from `PrismaticWeb.DD.CasesLiveNew`.

  Sub-modules group functions by responsibility:

    * `Calculations` — digital footprint aggregation, progress percentage,
      analysis predicates, platform classification.
    * `Export` — case/entity serialization, JSON/CSV/Markdown formatting,
      graph payload for Vis.js, slug.
    * `EntityNormalization` — `normalize_entity/1`, type coercion, field
      defaulting, filter/search.
    * `Formatting` — date, identifier display key, OSINT source label,
      platform display name/url.

  No socket access. No assigns. No Phoenix.LiveView coupling. These are
  the lowest-risk extractions from the 4910-LOC monolith and are
  reasonable to depend on from any future component split.
  """

  defmodule Formatting do
    @moduledoc """
    Pure display/formatting helpers. No socket, no LiveView coupling.
    """

    @spec format_date(any()) :: String.t()
    def format_date(nil), do: "N/A"

    def format_date(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M")

    def format_date(date_string) when is_binary(date_string) do
      case DateTime.from_iso8601(date_string) do
        {:ok, dt, _offset} -> Calendar.strftime(dt, "%Y-%m-%d %H:%M")
        _ -> date_string
      end
    end

    def format_date(_other), do: "N/A"

    @spec slug(String.t()) :: String.t()
    def slug(name) do
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
    end

    @spec identifier_display_key(any()) :: String.t()
    def identifier_display_key(key) do
      key
      |> to_string()
      |> String.replace("_", " ")
      |> String.split(" ")
      |> Enum.map_join(" ", &String.capitalize/1)
    end

    @spec format_osint_source(any()) :: String.t()
    def format_osint_source(source) do
      source
      |> to_string()
      |> String.replace("_", " ")
      |> String.split(" ")
      |> Enum.map_join(" ", &String.capitalize/1)
    end

    @spec platform_display_name(any()) :: String.t()
    def platform_display_name(platform) when is_binary(platform) do
      platform
      |> String.replace("_", " ")
      |> String.split(" ")
      |> Enum.map_join(" ", &String.capitalize/1)
    end

    def platform_display_name(platform) when is_atom(platform), do: platform |> to_string() |> platform_display_name()

    def platform_display_name(_platform), do: "Unknown"

    @spec platform_url(any(), any()) :: String.t()
    def platform_url(platform, _entity) when is_binary(platform) do
      case String.downcase(platform) do
        "linkedin" -> "https://linkedin.com"
        "twitter" -> "https://twitter.com"
        "facebook" -> "https://facebook.com"
        "github" -> "https://github.com"
        "instagram" -> "https://instagram.com"
        _ -> "#"
      end
    end

    def platform_url(platform, entity) when is_atom(platform), do: platform |> to_string() |> platform_url(entity)

    def platform_url(_platform, _entity), do: "#"

    @spec relative_time(any()) :: String.t()
    def relative_time(nil), do: "N/A"

    def relative_time(%DateTime{} = dt) do
      diff_seconds = DateTime.diff(DateTime.utc_now(), dt)

      cond do
        diff_seconds < 60 -> "just now"
        diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
        diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
        diff_seconds < 604_800 -> "#{div(diff_seconds, 86_400)}d ago"
        diff_seconds < 2_592_000 -> "#{div(diff_seconds, 604_800)}w ago"
        true -> format_date(dt)
      end
    end

    @spec format_investigation_time(DateTime.t() | nil) :: String.t()
    def format_investigation_time(nil), do: "-"
    def format_investigation_time(dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M")

    @spec identifier_is_url?(any()) :: boolean()
    def identifier_is_url?(value) when is_binary(value) do
      String.starts_with?(value, "http://") or String.starts_with?(value, "https://")
    end

    def identifier_is_url?(_), do: false
  end

  defmodule EntityNormalization do
    @moduledoc """
    Entity normalization, type coercion, filtering, and search. Pure.
    """

    @known_entity_types ~w(person company domain asset unknown)a

    @spec normalize_entity(any()) :: map()
    def normalize_entity(entity) when is_map(entity) do
      entity
      |> Map.put_new(:id, Map.get(entity, "id", "unknown"))
      |> Map.put_new(:name, Map.get(entity, "name", "Unknown"))
      |> Map.put_new(:type, Map.get(entity, "type", :unknown))
      |> Map.put_new(:identifiers, Map.get(entity, "identifiers", %{}))
      |> Map.put_new(:documents, Map.get(entity, "documents", []))
      |> Map.put_new(:analysis, Map.get(entity, "analysis", %{}))
      |> Map.put_new(:attributes, Map.get(entity, "attributes", %{}))
      |> Map.put_new(:metadata, Map.get(entity, "metadata", %{}))
      |> Map.put_new(:created_at, Map.get(entity, "created_at"))
      |> Map.put_new(:updated_at, Map.get(entity, "updated_at"))
      |> normalize_entity_type()
      |> ensure_map_field(:identifiers)
      |> ensure_list_field(:documents)
      |> ensure_map_field(:analysis)
      |> ensure_map_field(:attributes)
      |> ensure_map_field(:metadata)
    end

    def normalize_entity(_other),
      do: %{
        id: "unknown",
        name: "Unknown",
        type: :unknown,
        identifiers: %{},
        documents: [],
        analysis: %{},
        attributes: %{},
        metadata: %{},
        created_at: nil,
        updated_at: nil
      }

    defp normalize_entity_type(entity) do
      type = Map.get(entity, :type, :unknown)

      normalized =
        case type do
          t when is_atom(t) -> t
          t when is_binary(t) -> safe_to_entity_atom(t)
          _ -> :unknown
        end

      Map.put(entity, :type, normalized)
    end

    defp safe_to_entity_atom(type_string) do
      atom = String.to_existing_atom(type_string)
      if atom in @known_entity_types, do: atom, else: :unknown
    rescue
      ArgumentError -> :unknown
    end

    defp ensure_map_field(entity, field) do
      case Map.get(entity, field) do
        val when is_map(val) -> entity
        _ -> Map.put(entity, field, %{})
      end
    end

    defp ensure_list_field(entity, field) do
      case Map.get(entity, field) do
        val when is_list(val) -> entity
        _ -> Map.put(entity, field, [])
      end
    end

    @spec filter_and_search_entities(list(), atom(), String.t()) :: list()
    def filter_and_search_entities(entities, filter, search_query) do
      entities
      |> filter_entities_by_type(filter)
      |> search_entities_by_name(search_query)
    end

    @spec filter_entities_by_type(list(), atom()) :: list()
    def filter_entities_by_type(entities, :all), do: entities

    def filter_entities_by_type(entities, filter_type) do
      Enum.filter(entities, &(Map.get(&1, :type) == filter_type))
    end

    @spec search_entities_by_name(list(), String.t()) :: list()
    def search_entities_by_name(entities, ""), do: entities

    def search_entities_by_name(entities, search_query) do
      search_lower = String.downcase(search_query)

      Enum.filter(entities, fn entity ->
        (Map.get(entity, :name, "") || "")
        |> to_string()
        |> String.downcase()
        |> String.contains?(search_lower)
      end)
    end
  end

  defmodule Calculations do
    @moduledoc """
    Pure calculation helpers: digital footprint aggregation, case
    progress, platform classification.
    """

    @spec calculate_digital_footprint_aggregate(list() | map()) :: map()
    def calculate_digital_footprint_aggregate(%{} = entity), do: calculate_digital_footprint_aggregate([entity])

    def calculate_digital_footprint_aggregate(entities) when is_list(entities) do
      contributing_entities =
        entities
        |> Enum.map(fn entity ->
          analysis = Map.get(entity, :analysis, %{})

          score =
            case get_in(analysis, ["digital_footprint", "results", "footprint_score"]) do
              score when is_number(score) ->
                score

              score_str when is_binary(score_str) ->
                case Integer.parse(score_str) do
                  {score, _} -> score
                  :error -> 0
                end

              _ ->
                0
            end

          platforms = extract_entity_platforms(entity)

          %{
            id: Map.get(entity, :id, "unknown"),
            name: Map.get(entity, :name, "Unknown"),
            type: Map.get(entity, :type, :unknown),
            footprint_score: score,
            platforms: platforms
          }
        end)
        |> Enum.filter(&(&1.footprint_score > 0))
        |> Enum.sort_by(& &1.footprint_score, :desc)

      total_score =
        if contributing_entities == [] do
          0
        else
          contributing_entities
          |> Enum.map(& &1.footprint_score)
          |> Enum.sum()
          |> div(length(contributing_entities))
          |> max(1)
          |> min(10)
        end

      platform_categories = build_platform_categories(contributing_entities)

      %{
        total_score: total_score,
        contributing_entities: contributing_entities,
        platform_categories: platform_categories
      }
    end

    @spec extract_entity_platforms(map()) :: list()
    def extract_entity_platforms(entity) do
      identifiers = Map.get(entity, :identifiers, %{})
      analysis = Map.get(entity, :analysis, %{})

      url_platforms =
        identifiers
        |> Enum.filter(fn {_k, v} ->
          is_binary(v) and (String.starts_with?(v, "http://") or String.starts_with?(v, "https://"))
        end)
        |> Enum.map(fn {k, _v} -> to_string(k) end)

      analysis_platforms =
        case get_in(analysis, ["digital_footprint", "results", "platforms_found"]) do
          platforms when is_list(platforms) -> platforms
          _ -> []
        end

      Enum.uniq(url_platforms ++ analysis_platforms)
    end

    @spec build_platform_categories(list()) :: map()
    def build_platform_categories(contributing_entities) do
      contributing_entities
      |> Enum.flat_map(&Map.get(&1, :platforms, []))
      |> Enum.map(&classify_platform/1)
      |> Enum.frequencies()
    end

    @spec classify_platform(any()) :: String.t()
    def classify_platform(platform) do
      case String.downcase(to_string(platform)) do
        p when p in ~w(github gitlab bitbucket npm) -> "code"
        p when p in ~w(linkedin xing) -> "professional"
        p when p in ~w(twitter facebook instagram tiktok) -> "social"
        p when p in ~w(medium substack blog wordpress) -> "content"
        p when p in ~w(keybase signal telegram whatsapp) -> "communication"
        _ -> "other"
      end
    end

    @spec classify_osint_source(any()) :: atom()
    def classify_osint_source(source) do
      s = String.downcase(to_string(source))

      cond do
        String.contains?(s, ["github", "gitlab", "npm", "kaggle", "bitbucket"]) -> :code
        String.contains?(s, ["twitter", "facebook", "instagram", "keybase"]) -> :social
        String.contains?(s, ["linkedin", "xing"]) -> :professional
        String.contains?(s, ["ico", "registry", "clay", "check"]) -> :registry
        String.contains?(s, ["web", "search", "medium", "blog"]) -> :web
        true -> :other
      end
    end

    @spec calculate_case_progress(map(), list(), list()) :: integer()
    def calculate_case_progress(case_data, entities, graph) do
      progress_factors = [
        {case_data.description != "", 5},
        {case_data.tags != [], 5},
        {case_data.notes != "", 5},
        {case_data.status != :draft, 5},
        {entities != [], 10},
        {length(entities) >= 3, 10},
        {graph != [], 10},
        {length(graph) >= 3, 10},
        {entities_have_analysis(entities), 15},
        {entities_have_digital_footprint(entities), 15},
        {case_data.status == :review or case_data.status == :closed, 5},
        {is_map(case_data.metadata) and map_size(case_data.metadata) > 0, 5}
      ]

      progress_factors
      |> Enum.filter(fn {condition, _} -> condition end)
      |> Enum.map(fn {_, score} -> score end)
      |> Enum.sum()
      |> min(100)
    end

    @spec entities_have_analysis(list()) :: boolean()
    def entities_have_analysis(entities) do
      analyzed_count =
        Enum.count(entities, fn e ->
          analysis = Map.get(e, :analysis, %{})
          is_map(analysis) and map_size(analysis) > 0
        end)

      analyzed_count >= div(length(entities), 2)
    end

    @spec entities_have_digital_footprint(list()) :: boolean()
    def entities_have_digital_footprint(entities) do
      footprint_count =
        Enum.count(entities, fn e ->
          analysis = Map.get(e, :analysis, %{})
          get_in(analysis, ["digital_footprint", "results", "footprint_score"]) != nil
        end)

      footprint_count >= div(length(entities), 2)
    end

    @spec calculate_footprint_progress(list(), map()) :: integer()
    def calculate_footprint_progress(entities, footprint_aggregate) do
      analyzed_count = length(footprint_aggregate.contributing_entities || [])
      total_count = length(entities)
      if total_count > 0, do: round(analyzed_count / total_count * 100), else: 0
    end

    @spec footprint_platform_count(map()) :: non_neg_integer()
    def footprint_platform_count(%{contributing_entities: entities}) do
      entities
      |> Enum.flat_map(&Map.get(&1, :platforms, []))
      |> Enum.uniq()
      |> length()
    end

    @spec avg_entity_score(list()) :: float()
    def avg_entity_score([]), do: 0.0

    def avg_entity_score(entities) do
      total_score = entities |> Enum.map(&(&1.footprint_score || 0)) |> Enum.sum()
      Float.round(total_score / length(entities), 1)
    end
  end

  defmodule Export do
    @moduledoc """
    Case/entity serialization + JSON/CSV/Markdown formatting + Vis.js
    graph payload. Pure.
    """

    alias PrismaticDd.Graph.Relationship
    alias PrismaticWeb.DD.Cases.Components.TabHeader
    alias PrismaticWeb.DD.Cases.Helpers.Formatting

    @doc """
    Builds tab-specific export payload + filename + mime triple for a
    given tab + format combination. Reads the LiveView assigns map.
    """
    @spec export_tab_data(atom(), atom(), map()) :: {String.t(), String.t(), String.t()}
    def export_tab_data(:overview, format, assigns) do
      data = %{
        case: serialize_case(assigns.case_data),
        entity_count: length(assigns.case_entities),
        relationship_count: length(assigns.case_graph),
        summary: TabHeader.tab_summary(:overview, assigns)
      }

      case_name = Formatting.slug(assigns.case_data.name)
      format_export(data, "#{case_name}-overview", format)
    end

    def export_tab_data(:entities, format, assigns) do
      data = Enum.map(assigns.case_entities, &serialize_entity/1)
      case_name = Formatting.slug(assigns.case_data.name)
      format_export(data, "#{case_name}-entities", format)
    end

    def export_tab_data(:graph, format, assigns) do
      data =
        Enum.map(assigns.case_graph, fn rel ->
          from = Enum.find(assigns.case_entities, &(&1.id == rel.from_id))
          to = Enum.find(assigns.case_entities, &(&1.id == rel.to_id))

          %{
            from_id: rel.from_id,
            from_name: (from && from.name) || rel.from_id,
            to_id: rel.to_id,
            to_name: (to && to.name) || rel.to_id,
            type: rel.type,
            label: Relationship.label(rel.type),
            attributes: rel.attributes
          }
        end)

      case_name = Formatting.slug(assigns.case_data.name)
      format_export(data, "#{case_name}-graph", format)
    end

    def export_tab_data(:readme, format, assigns) do
      case_name = Formatting.slug(assigns.case_data.name)

      case format do
        :markdown ->
          {assigns.readme, "#{case_name}-readme.md", "text/markdown"}

        :json ->
          content = Jason.encode!(%{title: "README.md", content: assigns.readme}, pretty: true)
          {content, "#{case_name}-readme.json", "application/json"}

        :csv ->
          {assigns.readme, "#{case_name}-readme.txt", "text/plain"}
      end
    end

    def export_tab_data(:timeline, format, assigns) do
      entries = Map.get(assigns, :timeline_entries, [])

      data =
        Enum.map(entries, fn entry ->
          %{
            timestamp: entry.timestamp,
            type: entry.type,
            description: entry.description
          }
        end)

      case_name = Formatting.slug(assigns.case_data.name)
      format_export(data, "#{case_name}-timeline", format)
    end

    def export_tab_data(:agents, format, assigns) do
      case_name = Formatting.slug(assigns.case_data.name)

      case format do
        :markdown ->
          {assigns.agents_md, "#{case_name}-agents.md", "text/markdown"}

        :json ->
          content = Jason.encode!(%{title: "AGENTS.md", content: assigns.agents_md}, pretty: true)
          {content, "#{case_name}-agents.json", "application/json"}

        :csv ->
          {assigns.agents_md, "#{case_name}-agents.txt", "text/plain"}
      end
    end

    @spec serialize_case(map()) :: map()
    def serialize_case(case_data) do
      %{
        id: case_data.id,
        name: case_data.name,
        description: case_data.description,
        status: case_data.status,
        risk_level: case_data.risk_level,
        tags: case_data.tags,
        notes: case_data.notes,
        entity_count: length(case_data.entity_ids),
        created_at: Formatting.format_date(case_data.created_at),
        updated_at: Formatting.format_date(case_data.updated_at)
      }
    end

    @spec serialize_entity(map()) :: map()
    def serialize_entity(entity) do
      %{
        id: entity.id,
        name: entity.name,
        type: entity.type,
        identifiers: Enum.map_join(entity.identifiers, "; ", fn {k, v} -> "#{k}=#{v}" end),
        created_at: Formatting.format_date(entity.created_at),
        updated_at: Formatting.format_date(entity.updated_at)
      }
    end

    @spec format_export(any(), String.t(), atom()) :: {String.t(), String.t(), String.t()}
    def format_export(data, basename, :json) do
      content = Jason.encode!(data, pretty: true)
      {content, "#{basename}.json", "application/json"}
    end

    def format_export(data, basename, :csv) when is_list(data) do
      content = to_csv(data)
      {content, "#{basename}.csv", "text/csv"}
    end

    def format_export(data, basename, :csv) when is_map(data) do
      content = to_csv([data])
      {content, "#{basename}.csv", "text/csv"}
    end

    def format_export(data, basename, :markdown) when is_list(data) do
      content = to_markdown_table(data)
      {content, "#{basename}.md", "text/markdown"}
    end

    def format_export(data, basename, :markdown) when is_map(data) do
      content = to_markdown_table([data])
      {content, "#{basename}.md", "text/markdown"}
    end

    @spec to_csv(list(map())) :: String.t()
    def to_csv([]), do: ""

    def to_csv([first | _] = rows) do
      headers = first |> Map.keys() |> Enum.sort()
      header_line = Enum.map_join(headers, ",", &csv_escape(to_string(&1)))

      data_lines =
        Enum.map_join(rows, "\n", fn row ->
          Enum.map_join(headers, ",", fn h ->
            row |> Map.get(h, "") |> to_string() |> csv_escape()
          end)
        end)

      "#{header_line}\n#{data_lines}"
    end

    defp csv_escape(value) do
      if String.contains?(value, [",", "\"", "\n"]) do
        "\"#{String.replace(value, "\"", "\"\"")}\""
      else
        value
      end
    end

    @spec to_markdown_table(list(map())) :: String.t()
    def to_markdown_table([]), do: "_No data_"

    def to_markdown_table([first | _] = rows) do
      headers = first |> Map.keys() |> Enum.sort()
      header_line = "| #{Enum.map_join(headers, " | ", &to_string/1)} |"
      separator = "| #{Enum.map_join(headers, " | ", fn _ -> "---" end)} |"

      data_lines =
        Enum.map_join(rows, "\n", fn row ->
          cells =
            Enum.map_join(headers, " | ", fn h ->
              row |> Map.get(h, "") |> to_string() |> String.replace("|", "\\|")
            end)

          "| #{cells} |"
        end)

      "#{header_line}\n#{separator}\n#{data_lines}"
    end

    @spec graph_payload(map()) :: map()
    def graph_payload(assigns) do
      entities = Map.get(assigns, :case_entities) || Map.get(assigns, :entities) || []
      graph = Map.get(assigns, :case_graph) || Map.get(assigns, :graph) || []

      nodes =
        Enum.map(entities, fn entity ->
          identifiers_str =
            Enum.map_join(entity.identifiers, ", ", fn {k, v} -> "#{k}: #{v}" end)

          %{
            id: entity.id,
            name: entity.name,
            type: to_string(entity.type),
            identifiers: identifiers_str,
            url: "/hub/dd/entities/#{entity.id}"
          }
        end)

      edges =
        Enum.map(graph, fn rel ->
          %{
            id: rel.id,
            source: rel.from_id,
            target: rel.to_id,
            type: to_string(rel.type),
            label: Relationship.label(rel.type)
          }
        end)

      %{nodes: nodes, edges: edges}
    end
  end
end
