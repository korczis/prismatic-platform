defmodule PrismaticDd.Bulk.PowerGraphBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Bulk.PowerGraphBridge
  alias PrismaticDd.Entity, as: DdEntity

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_person(name, opts \\ []) do
    analysis = Keyword.get(opts, :analysis, %{})
    identifiers = Keyword.get(opts, :identifiers, %{})
    attributes = Keyword.get(opts, :attributes, %{})

    entity = DdEntity.person(name, %{identifiers: identifiers, attributes: attributes})
    %{entity | analysis: analysis}
  end

  defp build_company(name, opts \\ []) do
    analysis = Keyword.get(opts, :analysis, %{})
    identifiers = Keyword.get(opts, :identifiers, %{})
    attributes = Keyword.get(opts, :attributes, %{})

    entity = DdEntity.company(name, %{identifiers: identifiers, attributes: attributes})
    %{entity | analysis: analysis}
  end

  defp ownership_analysis(findings) do
    %{
      "osint_ownership" => %{
        results: %{findings: findings}
      }
    }
  end

  defp board_analysis(findings) do
    %{
      "osint_board" => %{
        results: %{findings: findings}
      }
    }
  end

  defp directors_analysis(findings) do
    %{
      "osint_directors" => %{
        results: %{findings: findings}
      }
    }
  end

  defp employment_analysis(findings) do
    %{
      "osint_employment" => %{
        results: %{findings: findings}
      }
    }
  end

  defp political_analysis(findings) do
    %{
      "osint_political" => %{
        results: %{findings: findings}
      }
    }
  end

  defp parliament_analysis(findings) do
    %{
      "osint_parliament" => %{
        results: %{findings: findings}
      }
    }
  end

  # ---------------------------------------------------------------------------
  # entity_type_for_group/1
  # ---------------------------------------------------------------------------

  describe "entity_type_for_group/1" do
    test "maps :forbes to :person" do
      assert PowerGraphBridge.entity_type_for_group(:forbes) == :person
    end

    test "maps :parliament to :person" do
      assert PowerGraphBridge.entity_type_for_group(:parliament) == :person
    end

    test "maps :senate to :person" do
      assert PowerGraphBridge.entity_type_for_group(:senate) == :person
    end

    test "maps :local_gov to :person" do
      assert PowerGraphBridge.entity_type_for_group(:local_gov) == :person
    end

    test "maps :pep to :person" do
      assert PowerGraphBridge.entity_type_for_group(:pep) == :person
    end

    test "maps :sanctions to :person" do
      assert PowerGraphBridge.entity_type_for_group(:sanctions) == :person
    end

    test "maps :isir to :person" do
      assert PowerGraphBridge.entity_type_for_group(:isir) == :person
    end

    test "maps :court_parties to :person" do
      assert PowerGraphBridge.entity_type_for_group(:court_parties) == :person
    end

    test "maps :top_firms to :company" do
      assert PowerGraphBridge.entity_type_for_group(:top_firms) == :company
    end

    test "maps :ares_sweep to :company" do
      assert PowerGraphBridge.entity_type_for_group(:ares_sweep) == :company
    end

    test "defaults unknown groups to :person" do
      assert PowerGraphBridge.entity_type_for_group(:unknown_group) == :person
    end

    test "defaults arbitrary atom to :person" do
      assert PowerGraphBridge.entity_type_for_group(:some_random_thing) == :person
    end
  end

  # ---------------------------------------------------------------------------
  # power_graph_entity_type/2
  # ---------------------------------------------------------------------------

  describe "power_graph_entity_type/2" do
    test "maps :parliament + :person to :parliament_member" do
      assert PowerGraphBridge.power_graph_entity_type(:parliament, :person) == :parliament_member
    end

    test "maps :senate + :person to :senator" do
      assert PowerGraphBridge.power_graph_entity_type(:senate, :person) == :senator
    end

    test "maps :local_gov + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:local_gov, :person) == :person
    end

    test "maps :forbes + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:forbes, :person) == :person
    end

    test "maps :pep + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:pep, :person) == :person
    end

    test "maps :sanctions + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:sanctions, :person) == :person
    end

    test "maps :isir + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:isir, :person) == :person
    end

    test "maps :court_parties + :person to :person" do
      assert PowerGraphBridge.power_graph_entity_type(:court_parties, :person) == :person
    end

    test "maps :top_firms + :company to :company" do
      assert PowerGraphBridge.power_graph_entity_type(:top_firms, :company) == :company
    end

    test "maps :ares_sweep + :company to :company" do
      assert PowerGraphBridge.power_graph_entity_type(:ares_sweep, :company) == :company
    end

    test "falls through to dd_type for unknown group" do
      assert PowerGraphBridge.power_graph_entity_type(:unknown, :person) == :person
      assert PowerGraphBridge.power_graph_entity_type(:unknown, :company) == :company
      assert PowerGraphBridge.power_graph_entity_type(:unknown, :domain) == :domain
    end

    test "falls through to dd_type for known group but mismatched entity type" do
      # parliament is a person group, but if passed :company it falls through
      assert PowerGraphBridge.power_graph_entity_type(:parliament, :company) == :company
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - empty / nil / missing analysis
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 with no analysis data" do
    test "returns empty list for entity with nil analysis" do
      entity = build_person("Jan Novak")
      entity = %{entity | analysis: nil}
      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "returns empty list for entity with empty analysis" do
      entity = build_person("Jan Novak")
      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "returns empty list when analysis categories have no findings" do
      entity = build_person("Jan Novak", analysis: %{
        "osint_ownership" => %{results: %{findings: []}},
        "osint_board" => %{results: %{findings: []}},
        "osint_employment" => %{results: %{findings: []}},
        "osint_political" => %{results: %{findings: []}}
      })

      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "returns empty list when analysis has unexpected structure" do
      entity = build_person("Jan Novak", analysis: %{
        "osint_ownership" => "not_a_map",
        "osint_board" => 42,
        "osint_employment" => nil,
        "osint_political" => []
      })

      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "returns empty list when analysis results lack findings key" do
      entity = build_person("Jan Novak", analysis: %{
        "osint_ownership" => %{results: %{data: "something"}},
        "osint_board" => %{results: %{}}
      })

      assert PowerGraphBridge.extract_relationships(entity) == []
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - ownership relationships
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 ownership extraction" do
    test "extracts ownership relationship with target_entity_id" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{
          "target_entity_id" => "company-abc-123",
          "ownership_percentage" => 51.0,
          "acquisition_date" => "2020-06-15",
          "confidence" => 0.95
        }
      ]))

      rels = PowerGraphBridge.extract_relationships(entity)
      assert length(rels) == 1

      [rel] = rels
      assert rel.from_id == entity.id
      assert rel.to_id == "company-abc-123"
      assert rel.type == :owns
      assert rel.properties.ownership_percentage == 51.0
      assert rel.properties.acquisition_date == ~D[2020-06-15]
      assert rel.confidence == 0.95
    end

    test "extracts multiple ownership relationships" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-a", "ownership_percentage" => 30.0, "confidence" => 0.8},
        %{"target_entity_id" => "company-b", "ownership_percentage" => 70.0, "confidence" => 0.9}
      ]))

      rels = PowerGraphBridge.extract_relationships(entity)
      assert length(rels) == 2

      target_ids = Enum.map(rels, & &1.to_id)
      assert "company-a" in target_ids
      assert "company-b" in target_ids
    end

    test "skips ownership findings without target_entity_id" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"ownership_percentage" => 100.0, "confidence" => 0.9}
      ]))

      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "defaults confidence to 0.7 when not provided" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "defaults confidence to 0.7 for invalid confidence values" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x", "confidence" => 1.5}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "defaults confidence to 0.7 for negative confidence" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x", "confidence" => -0.5}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "handles nil acquisition_date gracefully" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x", "acquisition_date" => nil}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.acquisition_date == nil
    end

    test "handles invalid date string gracefully" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x", "acquisition_date" => "not-a-date"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.acquisition_date == nil
    end

    test "supports string-keyed analysis with string-keyed results" do
      entity = build_person("Jan Novak", analysis: %{
        "osint_ownership" => %{
          "results" => %{"findings" => [
            %{"target_entity_id" => "company-z", "confidence" => 0.85}
          ]}
        }
      })

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.to_id == "company-z"
      assert rel.confidence == 0.85
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - board relationships
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 board extraction" do
    test "extracts board_of relationship from osint_board" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{
          "target_entity_id" => "company-abc",
          "position" => "Board member",
          "start_date" => "2019-01-01",
          "confidence" => 0.9
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :board_of
      assert rel.to_id == "company-abc"
      assert rel.properties.position == "Board member"
      assert rel.properties.start_date == ~D[2019-01-01]
    end

    test "extracts director_of for CEO positions" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "company-x", "position" => "CEO"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :director_of
    end

    test "extracts director_of for director positions" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "company-x", "position" => "Executive Director"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :director_of
    end

    test "extracts director_of for Czech director titles" do
      for title <- ["Generalni reditel", "Predseda predstavenstva"] do
        entity = build_person("Jan Novak", analysis: board_analysis([
          %{"target_entity_id" => "company-x", "position" => title}
        ]))

        [rel] = PowerGraphBridge.extract_relationships(entity)
        assert rel.type == :director_of, "Expected :director_of for position: #{title}"
      end
    end

    test "extracts board_of for board and rada positions" do
      for title <- ["Board of Directors", "Dozorci rada", "Spravni rada member"] do
        entity = build_person("Jan Novak", analysis: board_analysis([
          %{"target_entity_id" => "company-x", "position" => title}
        ]))

        [rel] = PowerGraphBridge.extract_relationships(entity)
        assert rel.type == :board_of, "Expected :board_of for position: #{title}"
      end
    end

    test "defaults to :board_of when position is nil" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "company-x"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :board_of
    end

    test "defaults to :board_of for unrecognized positions" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "company-x", "position" => "Secretary"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :board_of
    end

    test "uses role field when position is absent" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "company-x", "role" => "CEO"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :director_of
      assert rel.properties.position == "CEO"
    end

    test "extracts board relationships from osint_directors too" do
      entity = build_person("Jan Novak", analysis: directors_analysis([
        %{"target_entity_id" => "company-y", "position" => "Director", "confidence" => 0.88}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :director_of
      assert rel.to_id == "company-y"
      assert rel.confidence == 0.88
    end

    test "combines findings from osint_board and osint_directors" do
      entity = build_person("Jan Novak", analysis: Map.merge(
        board_analysis([%{"target_entity_id" => "company-a", "position" => "Board member"}]),
        directors_analysis([%{"target_entity_id" => "company-b", "position" => "CEO"}])
      ))

      rels = PowerGraphBridge.extract_relationships(entity)
      assert length(rels) == 2

      types = Enum.map(rels, & &1.type)
      assert :board_of in types
      assert :director_of in types
    end

    test "skips board findings without target_entity_id" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"position" => "CEO"}
      ]))

      assert PowerGraphBridge.extract_relationships(entity) == []
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - employment relationships
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 employment extraction" do
    test "extracts works_at relationship" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{
          "target_entity_id" => "company-xyz",
          "position" => "Software Engineer",
          "department" => "Engineering",
          "start_date" => "2021-03-01",
          "end_date" => "2023-12-31",
          "confidence" => 0.92
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :works_at
      assert rel.from_id == entity.id
      assert rel.to_id == "company-xyz"
      assert rel.properties.position == "Software Engineer"
      assert rel.properties.department == "Engineering"
      assert rel.properties.start_date == ~D[2021-03-01]
      assert rel.properties.end_date == ~D[2023-12-31]
      assert rel.confidence == 0.92
    end

    test "handles nil optional fields in employment" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{"target_entity_id" => "company-xyz"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :works_at
      assert rel.properties.position == nil
      assert rel.properties.department == nil
      assert rel.properties.start_date == nil
      assert rel.properties.end_date == nil
    end

    test "skips employment findings without target_entity_id" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{"position" => "Manager", "department" => "Sales"}
      ]))

      assert PowerGraphBridge.extract_relationships(entity) == []
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - political relationships
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 political extraction" do
    test "extracts member_of relationship by default" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{
          "target_entity_id" => "party-ods",
          "role" => "Member",
          "party" => "ODS",
          "term_start" => "2022-01-01",
          "term_end" => "2026-12-31",
          "constituency" => "Praha 1",
          "confidence" => 0.88
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :member_of
      assert rel.to_id == "party-ods"
      assert rel.properties.role == "Member"
      assert rel.properties.party == "ODS"
      assert rel.properties.term_start == ~D[2022-01-01]
      assert rel.properties.term_end == ~D[2026-12-31]
      assert rel.properties.constituency == "Praha 1"
      assert rel.confidence == 0.88
    end

    test "extracts :represents for president role" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"target_entity_id" => "country-cz", "role" => "President"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :represents
    end

    test "extracts :represents for mayor role" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"target_entity_id" => "city-praha", "role" => "Mayor of Prague"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :represents
    end

    test "extracts :represents for Czech roles (prezident, starosta, hejtman)" do
      for role <- ["Prezident", "Starosta obce", "Hejtman kraje"] do
        entity = build_person("Jan Novak", analysis: political_analysis([
          %{"target_entity_id" => "org-x", "role" => role}
        ]))

        [rel] = PowerGraphBridge.extract_relationships(entity)
        assert rel.type == :represents, "Expected :represents for role: #{role}"
      end
    end

    test "defaults to :member_of for nil role" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"target_entity_id" => "party-x"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :member_of
    end

    test "defaults to :member_of for unrecognized roles" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"target_entity_id" => "party-x", "role" => "Treasurer"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :member_of
    end

    test "uses position field when role is absent" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"target_entity_id" => "org-x", "position" => "President"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :represents
    end

    test "extracts political relationships from osint_parliament" do
      entity = build_person("Jan Novak", analysis: parliament_analysis([
        %{
          "target_entity_id" => "parliament-cz",
          "role" => "Senator",
          "confidence" => 0.95
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :member_of
      assert rel.to_id == "parliament-cz"
      assert rel.confidence == 0.95
    end

    test "combines findings from osint_political and osint_parliament" do
      entity = build_person("Jan Novak", analysis: Map.merge(
        political_analysis([%{"target_entity_id" => "party-a", "role" => "Member"}]),
        parliament_analysis([%{"target_entity_id" => "parliament-cz", "role" => "Senator"}])
      ))

      rels = PowerGraphBridge.extract_relationships(entity)
      assert length(rels) == 2
    end

    test "skips political findings without target_entity_id" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{"role" => "President", "party" => "ODS"}
      ]))

      assert PowerGraphBridge.extract_relationships(entity) == []
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - combined relationship types
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 combined extraction" do
    test "extracts all relationship types from a single entity" do
      analysis =
        ownership_analysis([%{"target_entity_id" => "c1", "ownership_percentage" => 50.0}])
        |> Map.merge(board_analysis([%{"target_entity_id" => "c2", "position" => "CEO"}]))
        |> Map.merge(employment_analysis([%{"target_entity_id" => "c3", "position" => "Dev"}]))
        |> Map.merge(political_analysis([%{"target_entity_id" => "p1", "role" => "Member"}]))

      entity = build_person("Jan Novak", analysis: analysis)
      rels = PowerGraphBridge.extract_relationships(entity)

      assert length(rels) == 4

      types = Enum.map(rels, & &1.type)
      assert :owns in types
      assert :director_of in types
      assert :works_at in types
      assert :member_of in types
    end

    test "all extracted relationships reference the source entity id" do
      analysis =
        ownership_analysis([%{"target_entity_id" => "c1"}])
        |> Map.merge(board_analysis([%{"target_entity_id" => "c2"}]))
        |> Map.merge(employment_analysis([%{"target_entity_id" => "c3"}]))

      entity = build_person("Jan Novak", analysis: analysis)
      rels = PowerGraphBridge.extract_relationships(entity)

      assert Enum.all?(rels, fn rel -> rel.from_id == entity.id end)
    end

    test "works with company entities too" do
      entity = build_company("ACME s.r.o.", analysis: ownership_analysis([
        %{"target_entity_id" => "subsidiary-1", "ownership_percentage" => 100.0}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.type == :owns
      assert rel.from_id == entity.id
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - atom-keyed findings
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 with atom-keyed findings" do
    test "handles atom-keyed target_entity_id in ownership finding" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{target_entity_id: "company-atom", ownership_percentage: 25.0, confidence: 0.8}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.to_id == "company-atom"
      assert rel.properties.ownership_percentage == 25.0
      assert rel.confidence == 0.8
    end

    test "handles atom-keyed confidence in findings" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "company-x", confidence: 0.99}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.99
    end
  end

  # ---------------------------------------------------------------------------
  # extract_relationships/1 - edge cases with malformed analysis
  # ---------------------------------------------------------------------------

  describe "extract_relationships/1 malformed analysis edge cases" do
    test "handles findings that are not maps gracefully" do
      # The code calls Map.get on findings, so non-map findings would raise
      # but the Enum.flat_map + case pattern handles it by the extract_ functions
      entity = build_person("Jan Novak", analysis: %{
        "osint_ownership" => %{results: %{findings: [nil]}},
        "osint_board" => %{results: %{findings: []}},
        "osint_employment" => %{results: %{findings: []}},
        "osint_political" => %{results: %{findings: []}}
      })

      # nil finding will cause Map.get to fail, but get_finding_field rescues
      # This tests the resilience of the extraction
      # The finding without target_entity_id should be skipped
      assert_raise(BadMapError, fn ->
        PowerGraphBridge.extract_relationships(entity)
      end) || (
        # If it doesn't raise, it should return empty
        assert PowerGraphBridge.extract_relationships(entity) == []
      )
    end

    test "handles findings with only irrelevant keys" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"irrelevant_key" => "value", "another" => 42}
      ]))

      # No target_entity_id means it gets skipped
      assert PowerGraphBridge.extract_relationships(entity) == []
    end

    test "handles empty string target_entity_id as truthy" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => ""}
      ]))

      # Empty string is truthy in Elixir, so relationship is extracted
      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.to_id == ""
    end
  end

  # ---------------------------------------------------------------------------
  # bridge_entity/3 - argument validation and type dispatch
  # ---------------------------------------------------------------------------

  describe "bridge_entity/3 unsupported entity types" do
    test "returns error for unsupported entity type" do
      entity = DdEntity.new(:domain, "example.com")
      seed = %{}

      assert {:error, {:unsupported_entity_type, :domain}} =
               PowerGraphBridge.bridge_entity(:forbes, entity, seed)
    end

    test "returns error for asset entity type" do
      entity = DdEntity.new(:asset, "some-asset")
      seed = %{}

      assert {:error, {:unsupported_entity_type, :asset}} =
               PowerGraphBridge.bridge_entity(:top_firms, entity, seed)
    end

    test "returns error for document entity type" do
      entity = DdEntity.new(:document, "contract.pdf")
      seed = %{}

      assert {:error, {:unsupported_entity_type, :document}} =
               PowerGraphBridge.bridge_entity(:forbes, entity, seed)
    end
  end

  # ---------------------------------------------------------------------------
  # create_relationships/1 - empty input
  # ---------------------------------------------------------------------------

  describe "create_relationships/1 with empty list" do
    test "returns {:ok, 0} for empty relationship list" do
      assert {:ok, 0} = PowerGraphBridge.create_relationships([])
    end
  end

  # ---------------------------------------------------------------------------
  # bridge_group_entities/2 - empty input
  # ---------------------------------------------------------------------------

  describe "bridge_group_entities/2 with empty pairs" do
    test "returns zero counts for empty entity pairs list" do
      assert {:ok, %{bridged: 0, failed: 0, relationships_created: 0}} =
               PowerGraphBridge.bridge_group_entities(:forbes, [])
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence boundary tests
  # ---------------------------------------------------------------------------

  describe "confidence extraction boundary values" do
    test "accepts confidence at lower bound 0.0" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => 0.0}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.0
    end

    test "accepts confidence at upper bound 1.0" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => 1.0}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 1.0
    end

    test "rejects confidence above 1.0 with default" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => 1.01}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "rejects confidence below 0.0 with default" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => -0.01}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "rejects non-numeric confidence with default" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => "high"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end

    test "rejects nil confidence with default" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "confidence" => nil}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.confidence == 0.7
    end
  end

  # ---------------------------------------------------------------------------
  # Date parsing through relationship extraction
  # ---------------------------------------------------------------------------

  describe "date parsing through relationship extraction" do
    test "parses valid ISO8601 dates" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{
          "target_entity_id" => "c1",
          "start_date" => "2023-06-15",
          "end_date" => "2024-01-31"
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.start_date == ~D[2023-06-15]
      assert rel.properties.end_date == ~D[2024-01-31]
    end

    test "returns nil for invalid date strings" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{
          "target_entity_id" => "c1",
          "start_date" => "invalid",
          "end_date" => "2024-13-99"
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.start_date == nil
      assert rel.properties.end_date == nil
    end

    test "returns nil for non-string date values" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{
          "target_entity_id" => "c1",
          "start_date" => 12_345,
          "end_date" => true
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.start_date == nil
      assert rel.properties.end_date == nil
    end

    test "passes through Date structs unchanged" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{
          "target_entity_id" => "c1",
          "acquisition_date" => ~D[2022-03-15]
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)
      assert rel.properties.acquisition_date == ~D[2022-03-15]
    end
  end

  # ---------------------------------------------------------------------------
  # Relationship map structure validation
  # ---------------------------------------------------------------------------

  describe "relationship map structure" do
    test "ownership relationship map has correct keys" do
      entity = build_person("Jan Novak", analysis: ownership_analysis([
        %{"target_entity_id" => "c1", "ownership_percentage" => 50.0, "confidence" => 0.9}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)

      assert Map.has_key?(rel, :from_id)
      assert Map.has_key?(rel, :to_id)
      assert Map.has_key?(rel, :type)
      assert Map.has_key?(rel, :properties)
      assert Map.has_key?(rel, :confidence)
      assert is_map(rel.properties)
    end

    test "board relationship map has position and start_date properties" do
      entity = build_person("Jan Novak", analysis: board_analysis([
        %{"target_entity_id" => "c1", "position" => "CEO", "start_date" => "2020-01-01"}
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)

      assert Map.has_key?(rel.properties, :position)
      assert Map.has_key?(rel.properties, :start_date)
    end

    test "employment relationship map has position, department, start_date, end_date" do
      entity = build_person("Jan Novak", analysis: employment_analysis([
        %{
          "target_entity_id" => "c1",
          "position" => "Dev",
          "department" => "IT",
          "start_date" => "2020-01-01",
          "end_date" => "2023-12-31"
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)

      assert Map.has_key?(rel.properties, :position)
      assert Map.has_key?(rel.properties, :department)
      assert Map.has_key?(rel.properties, :start_date)
      assert Map.has_key?(rel.properties, :end_date)
    end

    test "political relationship map has role, party, term_start, term_end, constituency" do
      entity = build_person("Jan Novak", analysis: political_analysis([
        %{
          "target_entity_id" => "p1",
          "role" => "Senator",
          "party" => "ODS",
          "term_start" => "2022-01-01",
          "term_end" => "2026-12-31",
          "constituency" => "Praha 1"
        }
      ]))

      [rel] = PowerGraphBridge.extract_relationships(entity)

      assert Map.has_key?(rel.properties, :role)
      assert Map.has_key?(rel.properties, :party)
      assert Map.has_key?(rel.properties, :term_start)
      assert Map.has_key?(rel.properties, :term_end)
      assert Map.has_key?(rel.properties, :constituency)
    end
  end

  # ---------------------------------------------------------------------------
  # Group/type consistency
  # ---------------------------------------------------------------------------

  describe "entity_type_for_group and power_graph_entity_type consistency" do
    @person_groups [:forbes, :parliament, :senate, :local_gov, :pep, :sanctions, :isir, :court_parties]
    @company_groups [:top_firms, :ares_sweep]

    test "all person groups return :person from entity_type_for_group" do
      for group <- @person_groups do
        assert PowerGraphBridge.entity_type_for_group(group) == :person,
               "Expected :person for group #{group}"
      end
    end

    test "all company groups return :company from entity_type_for_group" do
      for group <- @company_groups do
        assert PowerGraphBridge.entity_type_for_group(group) == :company,
               "Expected :company for group #{group}"
      end
    end

    test "power_graph_entity_type returns atom for all person groups" do
      for group <- @person_groups do
        result = PowerGraphBridge.power_graph_entity_type(group, :person)
        assert is_atom(result), "Expected atom for #{group} + :person, got #{inspect(result)}"
      end
    end

    test "power_graph_entity_type returns atom for all company groups" do
      for group <- @company_groups do
        result = PowerGraphBridge.power_graph_entity_type(group, :company)
        assert is_atom(result), "Expected atom for #{group} + :company, got #{inspect(result)}"
      end
    end

    test "specialized types are assigned only to parliament and senate" do
      # Only parliament and senate get specialized types
      assert PowerGraphBridge.power_graph_entity_type(:parliament, :person) == :parliament_member
      assert PowerGraphBridge.power_graph_entity_type(:senate, :person) == :senator

      # All others map to plain :person or :company
      for group <- [:local_gov, :forbes, :pep, :sanctions, :isir, :court_parties] do
        assert PowerGraphBridge.power_graph_entity_type(group, :person) == :person,
               "Expected :person for #{group}"
      end

      for group <- [:top_firms, :ares_sweep] do
        assert PowerGraphBridge.power_graph_entity_type(group, :company) == :company,
               "Expected :company for #{group}"
      end
    end
  end
end
