defmodule PrismaticWeb.DD.Cases.HelpersTest do
  @moduledoc """
  Pure-function tests for the four `Helpers.*` sub-modules extracted
  from `PrismaticWeb.DD.CasesLiveNew`. No socket, no LiveView mount.
  Locks down the contract every helper is expected to honor so the
  next refactor wave (event handlers, render extraction) can lean on
  them without re-deriving behaviour.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Cases.Helpers.Calculations
  alias PrismaticWeb.DD.Cases.Helpers.EntityNormalization
  alias PrismaticWeb.DD.Cases.Helpers.Export
  alias PrismaticWeb.DD.Cases.Helpers.Formatting

  describe "Formatting.format_date/1" do
    test "nil → \"N/A\"" do
      assert Formatting.format_date(nil) == "N/A"
    end

    test "DateTime → ISO-ish string" do
      dt = ~U[2026-01-02 12:34:56Z]
      assert Formatting.format_date(dt) == "2026-01-02 12:34"
    end

    test "valid ISO-8601 string → reformatted" do
      assert Formatting.format_date("2026-01-02T12:34:56Z") == "2026-01-02 12:34"
    end

    test "garbage string → echoed back" do
      assert Formatting.format_date("not-a-date") == "not-a-date"
    end

    test "wrong type → \"N/A\"" do
      assert Formatting.format_date(42) == "N/A"
    end
  end

  describe "Formatting.slug/1" do
    test "lowercases, replaces non-alphanumerics, trims dashes" do
      assert Formatting.slug("Hello World!") == "hello-world"
      assert Formatting.slug("  a / b / c  ") == "a-b-c"
      assert Formatting.slug("UPPER") == "upper"
    end
  end

  describe "Formatting.identifier_display_key/1" do
    test "underscore → space + capitalize" do
      assert Formatting.identifier_display_key("first_name") == "First Name"
      assert Formatting.identifier_display_key(:phone_number) == "Phone Number"
    end
  end

  describe "Formatting.platform_url/2" do
    test "known platform → fixed URL" do
      assert Formatting.platform_url("linkedin", :ignored) == "https://linkedin.com"
      assert Formatting.platform_url(:github, :ignored) == "https://github.com"
    end

    test "unknown platform → \"#\"" do
      assert Formatting.platform_url("zzzz", nil) == "#"
      assert Formatting.platform_url(123, nil) == "#"
    end
  end

  describe "Formatting.identifier_is_url?/1" do
    test "http/https → true" do
      assert Formatting.identifier_is_url?("https://example.com")
      assert Formatting.identifier_is_url?("http://example.com")
    end

    test "non-URL → false" do
      refute Formatting.identifier_is_url?("example.com")
      refute Formatting.identifier_is_url?(42)
    end
  end

  describe "EntityNormalization.normalize_entity/1" do
    test "fills atom-keyed defaults from string-keyed source" do
      raw = %{"id" => "e1", "name" => "Acme", "type" => "company"}
      n = EntityNormalization.normalize_entity(raw)

      assert n.id == "e1"
      assert n.name == "Acme"
      assert n.type == :company
      assert n.identifiers == %{}
      assert n.documents == []
      assert n.analysis == %{}
    end

    test "non-map → safe defaults struct" do
      n = EntityNormalization.normalize_entity(:garbage)

      assert n.id == "unknown"
      assert n.name == "Unknown"
      assert n.type == :unknown
    end

    test "unknown type string → :unknown" do
      n = EntityNormalization.normalize_entity(%{"type" => "alien"})
      assert n.type == :unknown
    end
  end

  describe "EntityNormalization.filter_and_search_entities/3" do
    setup do
      entities = [
        %{id: "1", name: "Alice", type: :person},
        %{id: "2", name: "Acme Corp", type: :company},
        %{id: "3", name: "Bob", type: :person}
      ]

      %{entities: entities}
    end

    test ":all + empty query → identity", %{entities: entities} do
      assert EntityNormalization.filter_and_search_entities(entities, :all, "") == entities
    end

    test "filters by type", %{entities: entities} do
      result = EntityNormalization.filter_and_search_entities(entities, :person, "")
      assert length(result) == 2
      assert Enum.all?(result, &(&1.type == :person))
    end

    test "searches by substring (case-insensitive)", %{entities: entities} do
      result = EntityNormalization.filter_and_search_entities(entities, :all, "ac")
      assert Enum.map(result, & &1.name) == ["Acme Corp"]
    end

    test "filter + search together", %{entities: entities} do
      result = EntityNormalization.filter_and_search_entities(entities, :person, "alic")
      assert Enum.map(result, & &1.name) == ["Alice"]
    end
  end

  describe "Calculations.calculate_digital_footprint_aggregate/1" do
    test "single entity wrapped to list" do
      entity = %{
        id: "e1",
        name: "John",
        type: :person,
        identifiers: %{},
        analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => 8}}}
      }

      result = Calculations.calculate_digital_footprint_aggregate(entity)
      assert result.total_score == 8
      assert length(result.contributing_entities) == 1
    end

    test "list aggregates and averages" do
      entities = [
        %{
          id: "1",
          name: "A",
          type: :person,
          identifiers: %{},
          analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => 8}}}
        },
        %{
          id: "2",
          name: "B",
          type: :person,
          identifiers: %{},
          analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => 6}}}
        }
      ]

      result = Calculations.calculate_digital_footprint_aggregate(entities)
      assert result.total_score == 7
      assert length(result.contributing_entities) == 2
    end

    test "empty list → zero aggregate" do
      result = Calculations.calculate_digital_footprint_aggregate([])
      assert result.total_score == 0
      assert result.contributing_entities == []
    end

    test "score string parses to integer" do
      entity = %{
        id: "e1",
        name: "S",
        type: :person,
        identifiers: %{},
        analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => "5"}}}
      }

      result = Calculations.calculate_digital_footprint_aggregate(entity)
      assert result.total_score == 5
    end
  end

  describe "Calculations.calculate_case_progress/3" do
    test "empty case + empty entities — only the vacuous-truth analysis predicates fire" do
      # entities_have_analysis/digital_footprint return true for [] because
      # `0 >= div(0, 2)` is `0 >= 0` is true. Both are worth 15 points each.
      case_data = %{description: "", tags: [], notes: "", status: :draft, metadata: %{}}
      assert Calculations.calculate_case_progress(case_data, [], []) == 30
    end

    test "fully populated case → 100" do
      case_data = %{
        description: "ok",
        tags: ["a"],
        notes: "n",
        status: :review,
        metadata: %{a: 1}
      }

      entities =
        for i <- 1..5,
            do: %{
              id: "e#{i}",
              analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => 7}}}
            }

      graph = for i <- 1..5, do: %{id: "g#{i}"}

      assert Calculations.calculate_case_progress(case_data, entities, graph) == 100
    end

    test "result clamped to <= 100" do
      case_data = %{description: "ok", tags: ["a"], notes: "n", status: :closed, metadata: %{x: 1}}

      entities =
        for i <- 1..50,
            do: %{id: "e#{i}", analysis: %{"digital_footprint" => %{"results" => %{"footprint_score" => 9}}}}

      graph = for i <- 1..50, do: %{id: "g#{i}"}

      assert Calculations.calculate_case_progress(case_data, entities, graph) <= 100
    end
  end

  describe "Calculations.classify_osint_source/1" do
    test "github / gitlab / npm / bitbucket → :code" do
      for src <- ["github", "gitlab.com", "npm-package", "kaggle"] do
        assert Calculations.classify_osint_source(src) == :code
      end
    end

    test "linkedin → :professional" do
      assert Calculations.classify_osint_source("linkedin-search") == :professional
    end

    test "unknown → :other" do
      assert Calculations.classify_osint_source("zzzz") == :other
    end
  end

  describe "Export.serialize_case/1" do
    test "shape and field selection" do
      case_data = %{
        id: "c1",
        name: "Case",
        description: "d",
        status: :draft,
        risk_level: :low,
        tags: ["t"],
        notes: "n",
        entity_ids: ["e1", "e2"],
        created_at: ~U[2026-01-01 00:00:00Z],
        updated_at: ~U[2026-01-02 00:00:00Z]
      }

      result = Export.serialize_case(case_data)
      assert result.id == "c1"
      assert result.entity_count == 2
      assert result.created_at == "2026-01-01 00:00"
    end
  end

  describe "Export.format_export/3" do
    test "json wraps payload" do
      {content, name, mime} = Export.format_export(%{a: 1}, "x", :json)
      assert mime == "application/json"
      assert name == "x.json"
      assert content =~ "\"a\""
    end

    test "csv list of maps" do
      {content, _, mime} = Export.format_export([%{a: 1, b: 2}], "x", :csv)
      assert mime == "text/csv"
      assert content =~ "a,b"
      assert content =~ "1,2"
    end

    test "markdown list of maps" do
      {content, _, mime} = Export.format_export([%{a: 1}], "x", :markdown)
      assert mime == "text/markdown"
      assert content =~ "| a |"
      assert content =~ "| 1 |"
    end
  end

  describe "Export.to_csv/1" do
    test "empty list → empty string" do
      assert Export.to_csv([]) == ""
    end

    test "headers come from first row, sorted" do
      csv = Export.to_csv([%{b: 2, a: 1}])
      [header, row] = String.split(csv, "\n")
      assert header == "a,b"
      assert row == "1,2"
    end

    test "csv-escapes commas + quotes + newlines" do
      csv = Export.to_csv([%{a: "x,y", b: "say \"hi\"", c: "line\n2"}])
      assert csv =~ ~s("x,y")
      assert csv =~ ~s("say ""hi""")
      assert csv =~ ~s("line\n2")
    end
  end

  describe "Export.to_markdown_table/1" do
    test "empty list → \"_No data_\"" do
      assert Export.to_markdown_table([]) == "_No data_"
    end

    test "table with header + separator + body" do
      out = Export.to_markdown_table([%{a: 1, b: 2}])
      lines = String.split(out, "\n")
      assert Enum.at(lines, 0) =~ "| a | b |"
      assert Enum.at(lines, 1) =~ "| --- | --- |"
      assert Enum.at(lines, 2) =~ "| 1 | 2 |"
    end

    test "escapes pipe in cell" do
      out = Export.to_markdown_table([%{a: "x|y"}])
      assert out =~ "x\\|y"
    end
  end

  describe "Export.graph_payload/1" do
    test "builds nodes + edges from assigns" do
      assigns = %{
        case_entities: [
          %{id: "e1", name: "Alice", type: :person, identifiers: %{"email" => "a@x"}},
          %{id: "e2", name: "Acme", type: :company, identifiers: %{}}
        ],
        case_graph: [%{id: "r1", from_id: "e1", to_id: "e2", type: :employee_of}]
      }

      payload = Export.graph_payload(assigns)
      assert length(payload.nodes) == 2
      assert length(payload.edges) == 1
      assert hd(payload.edges).source == "e1"
      assert hd(payload.edges).target == "e2"
    end

    test "tolerates missing assigns" do
      payload = Export.graph_payload(%{})
      assert payload == %{nodes: [], edges: []}
    end
  end
end
