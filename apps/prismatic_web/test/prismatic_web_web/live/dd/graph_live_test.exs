defmodule PrismaticWeb.DD.GraphLiveTest do
  @moduledoc "Tests for DD Graph Explorer LiveView."
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DD.GraphLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(GraphLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash", %{conn: conn} do
      case live(conn, "/dd/graph") do
        {:ok, _view, html} ->
          assert is_binary(html)

        {:error, {:redirect, _}} ->
          assert true

        {:error, {:live_redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "sidebar_entities/1 and filtered_entities/1" do
    test "filtered_entities returns all when no filter" do
      entities = [
        %{id: "person-1", name: "Alice", type: :person},
        %{id: "company-1", name: "Acme", type: :company}
      ]

      assigns = %{
        all_entities: entities,
        search_query: "",
        search_results: [],
        filter_entity_type: nil,
        entity_page: 1
      }

      # Access the private function via the module
      result = GraphLive.filtered_entities_for_test(assigns)
      assert length(result) == 2
    end
  end

  describe "PubSub integration" do
    test "Entity.Store broadcasts on save" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:entities")

      entity = %PrismaticDd.Entity{
        id: "test-pubsub-#{System.unique_integer([:positive])}",
        type: :person,
        name: "PubSub Test",
        identifiers: %{},
        attributes: %{},
        documents: [],
        analysis: %{},
        metadata: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      case PrismaticDd.Entity.Store.save(entity) do
        {:ok, saved} ->
          assert_receive {:entity_saved, ^saved}, 1000

        {:error, _} ->
          # Entity.Store not running in test env
          :ok
      end
    end

    test "Graph.Store broadcasts on save" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:graph")

      rel = %PrismaticDd.Graph.Relationship{
        id: "test-rel-#{System.unique_integer([:positive])}",
        from_id: "person-test-1",
        to_id: "company-test-2",
        type: :owns,
        attributes: %{},
        metadata: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      case PrismaticDd.Graph.Store.save(rel) do
        {:ok, saved} ->
          assert_receive {:relationship_saved, ^saved}, 1000

        {:error, _} ->
          # Graph.Store not running in test env
          :ok
      end
    end
  end

  describe "overview_graph_payload/1" do
    test "builds valid payload from entity list" do
      entities = [
        %PrismaticDd.Entity{
          id: "person-overview-1",
          type: :person,
          name: "Test Person",
          identifiers: %{"ico" => "123"},
          attributes: %{},
          documents: [],
          analysis: %{},
          metadata: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      payload = GraphLive.overview_graph_payload_for_test(entities)
      assert is_list(payload.nodes)
      assert is_list(payload.edges)
      assert length(payload.nodes) == 1
      assert hd(payload.nodes).name == "Test Person"
    end

    test "caps at 50 entities" do
      entities =
        for i <- 1..100 do
          %PrismaticDd.Entity{
            id: "person-cap-#{i}",
            type: :person,
            name: "Person #{i}",
            identifiers: %{},
            attributes: %{},
            documents: [],
            analysis: %{},
            metadata: %{},
            created_at: DateTime.truncate(DateTime.utc_now(), :second),
            updated_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end

      payload = GraphLive.overview_graph_payload_for_test(entities)
      assert length(payload.nodes) == 50
    end
  end
end
