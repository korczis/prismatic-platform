defmodule PrismaticWeb.DD.GraphLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.DD.GraphLive.

  Covers module structure, public test helpers, and graph payload generation.
  LiveView integration tests require full application context.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.GraphLive

  describe "module structure" do
    test "module is properly defined" do
      Code.ensure_loaded!(GraphLive)
      assert function_exported?(GraphLive, :__info__, 1)
    end

    test "implements LiveView callbacks" do
      Code.ensure_loaded!(GraphLive)
      assert function_exported?(GraphLive, :mount, 3)
      assert function_exported?(GraphLive, :handle_params, 3)
      assert function_exported?(GraphLive, :handle_event, 3)
      assert function_exported?(GraphLive, :handle_info, 2)
      assert function_exported?(GraphLive, :render, 1)
    end
  end

  describe "filtered_entities_for_test/1" do
    test "returns all entities when no search query" do
      entities = [
        %{id: "e1", name: "Alice", type: :person},
        %{id: "e2", name: "ACME", type: :company}
      ]

      assigns = %{
        search_query: "",
        search_results: [],
        all_entities: entities,
        filter_entity_type: nil
      }

      result = GraphLive.filtered_entities_for_test(assigns)
      assert length(result) == 2
    end

    test "returns search results when search query is present" do
      all = [
        %{id: "e1", name: "Alice", type: :person},
        %{id: "e2", name: "Bob", type: :person}
      ]

      search_results = [%{id: "e1", name: "Alice", type: :person}]

      assigns = %{
        search_query: "Alice",
        search_results: search_results,
        all_entities: all,
        filter_entity_type: nil
      }

      result = GraphLive.filtered_entities_for_test(assigns)
      assert length(result) == 1
      assert hd(result).name == "Alice"
    end

    test "filters by entity type when filter is set" do
      entities = [
        %{id: "e1", name: "Alice", type: :person},
        %{id: "e2", name: "ACME", type: :company},
        %{id: "e3", name: "Bob", type: :person}
      ]

      assigns = %{
        search_query: "",
        search_results: [],
        all_entities: entities,
        filter_entity_type: "person"
      }

      result = GraphLive.filtered_entities_for_test(assigns)
      assert length(result) == 2
      assert Enum.all?(result, &(&1.type == :person))
    end

    test "returns empty list when no entities match filter" do
      entities = [
        %{id: "e1", name: "Alice", type: :person}
      ]

      assigns = %{
        search_query: "",
        search_results: [],
        all_entities: entities,
        filter_entity_type: "domain"
      }

      result = GraphLive.filtered_entities_for_test(assigns)
      assert result == []
    end

    test "handles empty entity list" do
      assigns = %{
        search_query: "",
        search_results: [],
        all_entities: [],
        filter_entity_type: nil
      }

      result = GraphLive.filtered_entities_for_test(assigns)
      assert result == []
    end
  end

  describe "overview_graph_payload_for_test/1" do
    test "generates payload with nodes from entities" do
      entities = [
        %{id: "e1", name: "Alice", type: :person, identifiers: %{"ic" => "12345"}},
        %{id: "e2", name: "ACME Corp", type: :company, identifiers: %{"ico" => "67890"}}
      ]

      result = GraphLive.overview_graph_payload_for_test(entities)

      assert is_map(result)
      assert is_list(result.nodes)
      assert is_list(result.edges)
      assert length(result.nodes) == 2

      node = Enum.find(result.nodes, &(&1.id == "e1"))
      assert node.name == "Alice"
      assert node.type == "person"
      assert node.url == "/hub/dd/graph?entity=e1"
    end

    test "limits to 50 entities maximum" do
      entities =
        for i <- 1..60 do
          %{id: "e#{i}", name: "Entity #{i}", type: :person, identifiers: %{}}
        end

      result = GraphLive.overview_graph_payload_for_test(entities)
      assert length(result.nodes) <= 50
    end

    test "handles entities with empty identifiers" do
      entities = [
        %{id: "e1", name: "No Ids", type: :domain, identifiers: %{}}
      ]

      result = GraphLive.overview_graph_payload_for_test(entities)
      assert length(result.nodes) == 1
      node = hd(result.nodes)
      assert node.identifiers == ""
    end

    test "handles empty entity list" do
      result = GraphLive.overview_graph_payload_for_test([])
      assert result.nodes == []
      assert result.edges == []
    end

    test "converts atom types to strings in payload" do
      entities = [
        %{id: "e1", name: "Test", type: :asset, identifiers: %{}}
      ]

      result = GraphLive.overview_graph_payload_for_test(entities)
      node = hd(result.nodes)
      assert is_binary(node.type)
      assert node.type == "asset"
    end
  end
end
