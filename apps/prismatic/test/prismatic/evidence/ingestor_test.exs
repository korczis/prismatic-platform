defmodule Prismatic.Evidence.IngestorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{Graph, Ingestor, Node, Relation}
  alias Prismatic.Evidence.Ingestors.AresIngestor

  @tenant_id "test_tenant_123"
  @investigation_id "inv_abc123"

  describe "source confidence" do
    test "returns correct confidence for known sources" do
      assert Ingestor.get_source_confidence(:ares) == 0.95
      assert Ingestor.get_source_confidence(:isir) == 0.90
      assert Ingestor.get_source_confidence(:whois) == 0.80
      assert Ingestor.get_source_confidence(:llm) == 0.50
    end

    test "returns default confidence for unknown sources" do
      assert Ingestor.get_source_confidence(:unknown_source) == 0.50
    end
  end

  describe "validate_nodes/1" do
    test "validates correctly formed nodes" do
      nodes = [
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Test Co"},
          confidence: 0.95
        }),
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Test Person"},
          confidence: 0.85
        })
      ]

      assert {:ok, ^nodes} = Ingestor.validate_nodes(nodes)
    end

    test "detects invalid nodes" do
      # Create a manually constructed invalid node (missing required fields)
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      invalid_node = %Node{
        id: "test",
        tenant_id: nil,
        type: :company,
        source: :ares,
        attributes: %{},
        relations: [],
        confidence: 0.95,
        status: :active,
        version: 1,
        inserted_at: now,
        updated_at: now,
        metadata: %{}
      }

      assert {:error, {:validation_failed, _errors}} = Ingestor.validate_nodes([invalid_node])
    end
  end

  describe "AresIngestor" do
    test "get_source_type returns :ares" do
      assert AresIngestor.get_source_type() == :ares
    end

    test "get_entity_types returns expected types" do
      assert AresIngestor.get_entity_types() == [:company, :person, :address]
    end

    test "transforms basic company data to evidence nodes" do
      raw_data = %{
        "ico" => "21893641",
        "nazev" => "Navigara AI s.r.o.",
        "pravniForma" => "112",
        "datumVzniku" => "2020-01-15"
      }

      metadata = %{tenant_id: @tenant_id, investigation_id: @investigation_id}

      assert {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # Should have at least one company node
      assert !Enum.empty?(nodes)
      company_node = Enum.find(nodes, &(&1.type == :company))

      assert company_node != nil
      assert company_node.tenant_id == @tenant_id
      assert company_node.source == :ares
      assert company_node.attributes.ico == "21893641"
      assert company_node.attributes.name == "Navigara AI s.r.o."
      assert company_node.confidence == 0.95
    end

    test "transforms company with address" do
      raw_data = %{
        "ico" => "12345678",
        "nazev" => "Test Company",
        "sidlo" => %{
          "ulice" => "Václavské náměstí",
          "cisloDomovni" => "1",
          "obec" => "Praha",
          "psc" => "11000"
        }
      }

      metadata = %{tenant_id: @tenant_id}

      assert {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # Should have company and address nodes
      company_node = Enum.find(nodes, &(&1.type == :company))
      address_node = Enum.find(nodes, &(&1.type == :address))

      assert company_node != nil
      assert address_node != nil

      assert address_node.attributes.city == "Praha"
      assert address_node.attributes.country == "CZ"

      # Should have located_at relation
      located_at = Enum.find(relations, &(&1.edge_type == :located_at))
      assert located_at != nil
      assert located_at.source_node_id == company_node.id
      assert located_at.target_node_id == address_node.id
    end

    test "transforms company with statutory organs" do
      raw_data = %{
        "ico" => "87654321",
        "nazev" => "Test Corp",
        "statutarniOrgany" => [
          %{"jmeno" => "Jan", "prijmeni" => "Novák", "funkce" => "jednatel"},
          %{"jmeno" => "Marie", "prijmeni" => "Svobodová", "funkce" => "jednatel"}
        ]
      }

      metadata = %{tenant_id: @tenant_id, investigation_id: @investigation_id}

      assert {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # Should have company and person nodes
      company_node = Enum.find(nodes, &(&1.type == :company))
      person_nodes = Enum.filter(nodes, &(&1.type == :person))

      assert company_node != nil
      assert length(person_nodes) == 2

      # Check person attributes
      jan_node = Enum.find(person_nodes, &(&1.attributes.first_name == "Jan"))
      assert jan_node.attributes.name == "Jan Novák"
      assert jan_node.attributes.role == "jednatel"

      # Should have represents relations
      represents_relations = Enum.filter(relations, &(&1.edge_type == :represents))
      assert length(represents_relations) == 2

      # All represents relations should target the company
      assert Enum.all?(represents_relations, &(&1.target_node_id == company_node.id))
    end

    test "handles complete ARES data structure" do
      raw_data = %{
        "ico" => "12345678",
        "nazev" => "Complete Test s.r.o.",
        "pravniForma" => "112",
        "datumVzniku" => "2015-06-01",
        "dic" => "CZ12345678",
        "sidlo" => %{
          "ulice" => "Na Příkopě",
          "cisloDomovni" => "25",
          "obec" => "Praha 1",
          "psc" => "11000"
        },
        "statutarniOrgany" => [
          %{
            "jmeno" => "Petr",
            "prijmeni" => "Dvořák",
            "funkce" => "jednatel",
            "datumVzniku" => "2015-06-01"
          }
        ]
      }

      metadata = %{tenant_id: @tenant_id, investigation_id: @investigation_id}

      assert {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # Should have 3 nodes: company, address, person
      assert length(nodes) == 3

      # Should have 2 relations: located_at, represents
      assert length(relations) == 2

      company_node = Enum.find(nodes, &(&1.type == :company))
      assert company_node.attributes.vat_id == "CZ12345678"
      assert company_node.attributes.status == "active"
    end

    test "handles missing optional fields gracefully" do
      raw_data = %{
        "ico" => "99999999",
        "nazev" => "Minimal Company"
      }

      metadata = %{tenant_id: @tenant_id}

      assert {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # Should still create company node
      assert length(nodes) == 1
      company_node = hd(nodes)
      assert company_node.type == :company
      assert company_node.attributes.ico == "99999999"
    end

    test "all nodes have investigation_id when provided" do
      raw_data = %{
        "ico" => "11111111",
        "nazev" => "Investigation Test",
        "sidlo" => %{"obec" => "Brno"},
        "statutarniOrgany" => [%{"jmeno" => "Test", "prijmeni" => "User"}]
      }

      metadata = %{tenant_id: @tenant_id, investigation_id: @investigation_id}

      assert {:ok, nodes, _relations} = AresIngestor.to_evidence_nodes(raw_data, metadata)

      # All nodes should have investigation_id
      assert Enum.all?(nodes, &(&1.investigation_id == @investigation_id))
    end
  end

  describe "ingest/4" do
    test "ingests data into graph" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      raw_data = %{
        "ico" => "55555555",
        "nazev" => "Ingest Test Company"
      }

      assert {:ok, result} =
               Ingestor.ingest(AresIngestor, raw_data, graph,
                 tenant_id: @tenant_id,
                 investigation_id: @investigation_id
               )

      assert result.graph != nil
      assert length(result.nodes) == 1
      assert Enum.empty?(result.relations)

      # Node should be in graph
      company_node = hd(result.nodes)
      assert {:ok, _} = Graph.get_node(result.graph, company_node.id)
    end

    test "validates nodes during ingest" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      # This should work with valid data
      raw_data = %{
        "ico" => "66666666",
        "nazev" => "Valid Company"
      }

      assert {:ok, _result} =
               Ingestor.ingest(AresIngestor, raw_data, graph,
                 tenant_id: @tenant_id,
                 validate: true
               )
    end

    test "skips validation when disabled" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      raw_data = %{
        "ico" => "77777777",
        "nazev" => "No Validation Company"
      }

      assert {:ok, _result} =
               Ingestor.ingest(AresIngestor, raw_data, graph,
                 tenant_id: @tenant_id,
                 validate: false
               )
    end
  end

  describe "batch_ingest/3" do
    test "ingests multiple sources" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      sources = [
        {AresIngestor, %{"ico" => "11111111", "nazev" => "Company A"}},
        {AresIngestor, %{"ico" => "22222222", "nazev" => "Company B"}},
        {AresIngestor, %{"ico" => "33333333", "nazev" => "Company C"}}
      ]

      assert {:ok, result} = Ingestor.batch_ingest(sources, graph, tenant_id: @tenant_id)

      assert result.summary.sources_processed == 3
      assert result.summary.nodes_added == 3
      assert result.summary.tenant_id == @tenant_id
    end

    test "continues on partial failure" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      sources = [
        {AresIngestor, %{"ico" => "44444444", "nazev" => "Valid Company"}},
        # This will still succeed since ARES handles missing data gracefully
        {AresIngestor, %{"nazev" => "Company Without ICO"}},
        {AresIngestor, %{"ico" => "55555555", "nazev" => "Another Valid"}}
      ]

      assert {:ok, result} = Ingestor.batch_ingest(sources, graph, tenant_id: @tenant_id)

      assert result.summary.sources_processed == 3
      assert result.summary.nodes_added >= 2
    end
  end

  describe "deduplicate_nodes/2" do
    test "detects duplicate company by ICO" do
      existing_node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{ico: "12345678", name: "Existing Company"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      graph =
        then(graph, fn g ->
          {:ok, updated} = Graph.append_node(g, existing_node)
          updated
        end)

      new_node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :isir,
          attributes: %{ico: "12345678", name: "Same Company From ISIR"},
          confidence: 0.90
        })

      {:ok, deduped_nodes} = Ingestor.deduplicate_nodes([new_node], graph)

      # Should have derived_from relation added
      deduped_node = hd(deduped_nodes)
      derived_relation = Enum.find(deduped_node.relations, &(&1.edge_type == :derived_from))
      assert derived_relation != nil
      assert derived_relation.target_node_id == existing_node.id
    end

    test "allows unique nodes through" do
      {:ok, graph} = Graph.new(@tenant_id, "test_graph")

      unique_node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{ico: "99999999", name: "Unique Company"},
          confidence: 0.95
        })

      {:ok, deduped_nodes} = Ingestor.deduplicate_nodes([unique_node], graph)

      # Should not have derived_from relation
      deduped_node = hd(deduped_nodes)
      derived_relation = Enum.find(deduped_node.relations, &(&1.edge_type == :derived_from))
      assert derived_relation == nil
    end
  end
end
