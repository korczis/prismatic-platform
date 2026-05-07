defmodule Prismatic.LinkAnalysisTest do
  @moduledoc """
  Comprehensive test suite for Visual Link Analysis system.

  Tests core functionality including types, transforms, case management,
  and import/export capabilities.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LinkAnalysis.{Types, Transform, ImportExport}
  alias Prismatic.LinkAnalysis.Source.DevImpl
  alias Prismatic.LinkAnalysis.CaseStore.DevImpl, as: CaseDevImpl

  describe "Types module" do
    test "creates valid nodes" do
      node = Types.new_node("user@example.com", "John Doe", :email)

      assert node.id == "user@example.com"
      assert node.label == "John Doe"
      assert node.type == :email
      assert is_map(node.metrics)
      assert %DateTime{} = node.created_at
    end

    test "creates valid edges" do
      edge = Types.new_edge("user@example.com", "acme.com", :works_for)

      assert edge.source == "user@example.com"
      assert edge.target == "acme.com"
      assert edge.kind == :works_for
      assert is_binary(edge.id)
      assert %DateTime{} = edge.observed_at
    end

    test "validates entity IDs" do
      assert {:ok, "test@example.com"} = Types.normalize_entity_id("test@example.com", :email)
      assert {:ok, "EXAMPLE.COM"} = Types.normalize_entity_id("example.com", :domain)
      assert {:error, :invalid_entity_id} = Types.normalize_entity_id("", :email)
    end

    test "calculates confidence scores" do
      attrs = %{verified: true, sources: 5, recency: 0.9}
      confidence = Types.calculate_confidence(attrs)

      assert is_float(confidence)
      assert confidence >= 0.0
      assert confidence <= 1.0
    end
  end

  describe "DevImpl source" do
    test "searches for entities" do
      {:ok, result} = DevImpl.search("john", %{})

      assert %{hits: hits, total: total} = result
      assert is_list(hits)
      assert is_integer(total)
      assert total >= 0
    end

    test "finds neighbors" do
      {:ok, result} = DevImpl.neighbors("user@example.com", %{degree_limit: 10})

      assert %{nodes: nodes, edges: edges} = result
      assert is_list(nodes)
      assert is_list(edges)
    end

    test "finds neighbors by type" do
      {:ok, result} = DevImpl.neighbors_by_type("jane-smith", :person, %{degree_limit: 5})

      assert %{nodes: nodes, edges: edges} = result
      assert is_list(nodes)
      assert Enum.all?(nodes, &(&1.type == :person))
    end

    test "finds paths between entities" do
      {:ok, paths} = DevImpl.find_paths("user@example.com", "acme-corp.com", %{max_length: 3})

      assert is_list(paths)
      # Should find at least one path through jane-smith
      assert not Enum.empty?(paths)
    end

    test "enriches entity data" do
      {:ok, enrichment} = DevImpl.enrich("user@example.com", "osint", %{})

      assert %{metrics: metrics, attrs: attrs} = enrichment
      assert is_map(metrics)
      assert is_map(attrs)
    end

    test "gets entity by ID" do
      {:ok, entity} = DevImpl.get_entity("user@example.com")

      assert entity.id == "user@example.com"
      assert entity.type == :email
    end

    test "applies filters to graph" do
      graph = %{
        nodes: [
          Types.new_node("test1", "Test 1", :email),
          Types.new_node("test2", "Test 2", :domain)
        ],
        edges: []
      }

      filter = %{entity_types: [:email]}

      {:ok, result} = DevImpl.apply_filter(graph, filter)

      # Should only return email nodes
      remaining_nodes = graph.nodes |> Enum.filter(&(&1.type == :email))
      assert length(result.remove.nodes) == 1  # One domain node removed
    end
  end

  describe "Transform module" do
    test "expands entity" do
      {:ok, result} = Transform.expand("user@example.com", %{source: :dev_impl})

      assert %{nodes: nodes, edges: edges, metadata: metadata} = result
      assert is_list(nodes)
      assert is_list(edges)
      assert metadata.operation == "expand"
      assert metadata.entity_id == "user@example.com"
    end

    test "expands entity by type" do
      {:ok, result} = Transform.expand_slice("jane-smith", :person, %{source: :dev_impl})

      assert %{nodes: nodes, metadata: metadata} = result
      assert metadata.operation == "expand_slice"
      assert metadata.entity_type == :person
    end

    test "finds paths between entities" do
      {:ok, result} = Transform.find_paths(
        "user@example.com",
        "acme-corp.com",
        %{source: :dev_impl, depth_limit: 4}
      )

      assert %{paths: paths, metadata: metadata} = result
      assert is_list(paths)
      assert metadata.operation == "find_paths"
    end

    test "enriches entity" do
      {:ok, result} = Transform.enrich("user@example.com", "osint", %{source: :dev_impl})

      assert %{nodes: nodes, metadata: metadata} = result
      assert length(nodes) == 1
      assert metadata.operation == "enrich"
    end

    test "searches entities" do
      {:ok, result} = Transform.search("john", %{source: :dev_impl})

      assert %{nodes: nodes, metadata: metadata} = result
      assert is_list(nodes)
      assert metadata.operation == "search"
    end

    test "batch transform with parallel execution" do
      entity_ids = ["user@example.com", "jane-smith", "alice-johnson"]

      {:ok, results} = Transform.batch_transform(
        entity_ids,
        :expand,
        %{source: :dev_impl, parallel: true}
      )

      assert is_list(results)
      assert length(results) <= length(entity_ids)  # Some may fail
    end
  end

  describe "CaseStore DevImpl" do
    setup do
      {:ok, pid} = CaseDevImpl.start_link()
      %{case_store: pid}
    end

    test "creates and retrieves cases", %{case_store: _pid} do
      attrs = %{
        name: "Test Investigation",
        description: "Testing case creation",
        created_by: "test_user"
      }

      {:ok, case_info} = CaseDevImpl.create_case(attrs)

      assert case_info.name == "Test Investigation"
      assert case_info.created_by == "test_user"
      assert case_info.status == :active

      {:ok, retrieved_case} = CaseDevImpl.get_case(case_info.id)
      assert retrieved_case.id == case_info.id
    end

    test "saves and loads snapshots", %{case_store: _pid} do
      # Create case first
      {:ok, case_info} = CaseDevImpl.create_case(%{name: "Test Case", created_by: "user"})

      graph = %{
        nodes: [Types.new_node("test", "Test Node", :email)],
        edges: []
      }

      view_state = %{zoom: 1.0, center: {0, 0}}

      {:ok, snapshot} = CaseDevImpl.save_snapshot(
        case_info.id,
        "Initial State",
        graph,
        view_state,
        "user"
      )

      assert snapshot.name == "Initial State"
      assert snapshot.case_id == case_info.id

      {:ok, loaded_snapshot} = CaseDevImpl.load_snapshot(snapshot.id)
      assert loaded_snapshot.graph == graph
    end

    test "adds and retrieves notes", %{case_store: _pid} do
      {:ok, case_info} = CaseDevImpl.create_case(%{name: "Test Case", created_by: "user"})

      {:ok, note} = CaseDevImpl.add_note(
        case_info.id,
        "user@example.com",
        :entity,
        "Suspicious activity detected",
        "analyst",
        ["suspicious", "review"]
      )

      assert note.content == "Suspicious activity detected"
      assert note.tags == ["suspicious", "review"]

      {:ok, notes} = CaseDevImpl.get_notes(case_info.id, "user@example.com", :entity)
      assert length(notes) == 1
      assert List.first(notes).id == note.id
    end

    test "adds and retrieves bookmarks", %{case_store: _pid} do
      {:ok, case_info} = CaseDevImpl.create_case(%{name: "Test Case", created_by: "user"})

      entity_ids = ["user@example.com", "acme-corp.com"]
      view_state = %{zoom: 1.5, center: {100, 200}}

      {:ok, bookmark} = CaseDevImpl.add_bookmark(
        case_info.id,
        "Suspicious Network",
        entity_ids,
        view_state,
        "analyst"
      )

      assert bookmark.name == "Suspicious Network"
      assert bookmark.entity_ids == entity_ids

      {:ok, bookmarks} = CaseDevImpl.get_bookmarks(case_info.id)
      assert length(bookmarks) == 1
    end

    test "logs actions and retrieves audit trail", %{case_store: _pid} do
      {:ok, case_info} = CaseDevImpl.create_case(%{name: "Test Case", created_by: "user"})

      {:ok, log_entry} = CaseDevImpl.log_action(
        case_info.id,
        "entity_expanded",
        "analyst",
        "user@example.com",
        %{operation: "expand", nodes_found: 5}
      )

      assert log_entry.action == "entity_expanded"

      {:ok, audit_log} = CaseDevImpl.get_audit_log(case_info.id, %{limit: 10})
      assert length(audit_log) >= 2  # Case creation + our action
    end
  end

  describe "ImportExport module" do
    setup do
      graph = %{
        nodes: [
          Types.new_node("user@example.com", "John Doe", :email),
          Types.new_node("acme.com", "ACME Corp", :domain)
        ],
        edges: [
          Types.new_edge("user@example.com", "acme.com", :works_for)
        ]
      }

      %{graph: graph}
    end

    test "exports to JSON format", %{graph: graph} do
      {:ok, json_data} = ImportExport.export_graph(graph, :json)

      assert is_binary(json_data)
      parsed = Jason.decode!(json_data)
      assert parsed["nodes"]
      assert parsed["edges"]
      assert parsed["metadata"]
    end

    test "exports to CSV format", %{graph: graph} do
      {:ok, csv_data} = ImportExport.export_graph(graph, :csv, %{include_relationships: false})

      assert is_binary(csv_data)
      assert String.contains?(csv_data, "id,label,type")
      assert String.contains?(csv_data, "user@example.com")
    end

    test "exports to STIX format", %{graph: graph} do
      {:ok, stix_data} = ImportExport.export_graph(graph, :stix)

      assert is_binary(stix_data)
      parsed = Jason.decode!(stix_data)
      assert parsed["type"] == "bundle"
      assert parsed["objects"]
    end

    test "exports to GraphML format", %{graph: graph} do
      {:ok, graphml_data} = ImportExport.export_graph(graph, :graphml)

      assert is_binary(graphml_data)
      assert String.contains?(graphml_data, "<graphml")
      assert String.contains?(graphml_data, "<node")
      assert String.contains?(graphml_data, "<edge")
    end

    test "imports from JSON format", %{graph: original_graph} do
      {:ok, json_data} = ImportExport.export_graph(original_graph, :json)
      {:ok, imported_graph} = ImportExport.import_graph(json_data, :json)

      assert length(imported_graph.nodes) == length(original_graph.nodes)
      assert length(imported_graph.edges) == length(original_graph.edges)
    end

    test "provides format information" do
      json_info = ImportExport.format_info(:json)
      assert json_info.name == "JSON"
      assert json_info.supports_export == true
      assert json_info.supports_import == true

      csv_info = ImportExport.format_info(:csv)
      assert csv_info.name == "CSV"
      assert csv_info.preserves_metadata == false
    end

    test "lists supported formats" do
      export_formats = ImportExport.supported_export_formats()
      import_formats = ImportExport.supported_import_formats()

      assert :json in export_formats
      assert :csv in export_formats
      assert :stix in export_formats

      assert :json in import_formats
      assert :csv in import_formats
    end

    test "handles unsupported formats" do
      assert {:error, {:unsupported_format, :xyz}} = ImportExport.export_graph(%{nodes: [], edges: []}, :xyz)
      assert {:error, {:unsupported_format, :xyz}} = ImportExport.import_graph("", :xyz)
    end
  end

  describe "Integration tests" do
    test "full workflow: search -> expand -> annotate -> export" do
      # 1. Search for entities
      {:ok, search_result} = Transform.search("john", %{source: :dev_impl})
      assert not Enum.empty?(search_result.nodes)

      # 2. Expand first found entity
      first_node = List.first(search_result.nodes)
      {:ok, expand_result} = Transform.expand(first_node.id, %{source: :dev_impl})
      assert not Enum.empty?(expand_result.nodes)

      # 3. Create case and add notes
      {:ok, _pid} = CaseDevImpl.start_link()
      {:ok, case_info} = CaseDevImpl.create_case(%{name: "Integration Test", created_by: "tester"})

      {:ok, _note} = CaseDevImpl.add_note(
        case_info.id,
        first_node.id,
        :entity,
        "Found through search",
        "tester",
        ["search", "integration"]
      )

      # 4. Export combined graph
      combined_graph = %{
        nodes: search_result.nodes ++ expand_result.nodes,
        edges: expand_result.edges
      }

      {:ok, json_export} = ImportExport.export_graph(combined_graph, :json)
      assert is_binary(json_export)

      # 5. Re-import and verify
      {:ok, imported_graph} = ImportExport.import_graph(json_export, :json)
      assert not Enum.empty?(imported_graph.nodes)
    end

    test "error handling and recovery" do
      # Test invalid entity ID
      {:error, _reason} = Transform.expand("invalid-entity-id", %{source: :dev_impl})

      # Test invalid case operations
      assert {:error, :not_found} = CaseDevImpl.get_case("nonexistent-case-id")

      # Test invalid import data
      assert {:error, :import_failed} = ImportExport.import_graph("invalid json", :json)
    end

    test "performance with larger datasets" do
      # Create multiple entities for batch processing
      entity_ids = for i <- 1..10, do: "test-entity-#{i}"

      start_time = System.monotonic_time(:millisecond)

      {:ok, results} = Transform.batch_transform(
        entity_ids,
        :expand,
        %{source: :dev_impl, parallel: true, timeout: 5000}
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within reasonable time
      assert duration < 10_000  # 10 seconds max
      assert is_list(results)
    end
  end
end
