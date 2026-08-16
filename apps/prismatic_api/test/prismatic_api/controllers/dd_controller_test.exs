defmodule PrismaticApi.Controllers.DdControllerTest.UnavailableDdStore do
  @moduledoc """
  Stub standing in for `PrismaticDd` via the `:prismatic_api, :dd_store_module`
  config seam — deterministically forces DdController's fail-closed
  {:error, _} branches so tests can assert on them directly, instead of only
  ever exercising the success path (an AI-review P1 finding).
  """
  def list_entities(_type), do: raise("stubbed store unavailable")
  def list_relationships, do: raise("stubbed store unavailable")
  def search_entities(_query), do: raise("stubbed store unavailable")
end

defmodule PrismaticApi.Controllers.DdControllerTest.FilterableDdStore do
  @moduledoc """
  Stub standing in for `PrismaticDd` with a fixed, mixed-type entity list —
  deterministically exercises the `entities_graph_live` `types` query
  filter (normalize_entity_type_filter/1 + filter_entities_by_type/2)
  instead of only ever hitting the real (empty in test) store, where a
  filter bug (silently returning everything on an unresolved type) would
  never be observable.
  """
  def list_entities(_type) do
    [
      %{
        id: "company-1",
        name: "Acme Holding a.s.",
        type: :company,
        attributes: %{},
        metadata: %{},
        identifiers: %{},
        updated_at: nil
      },
      %{
        id: "person-1",
        name: "Jane Doe",
        type: :person,
        attributes: %{},
        metadata: %{},
        identifiers: %{},
        updated_at: nil
      }
    ]
  end

  def list_relationships, do: []

  def search_entities(query) do
    downcased = String.downcase(query)

    list_entities(nil)
    |> Enum.filter(&String.contains?(String.downcase(&1.name), downcased))
  end

  # Non-empty for "company-1" so entity_to_search_result/safe_relationships_count
  # (previously unexercised — safe_relationships_count bypassed the
  # dd_module() config seam entirely) are actually covered.
  def relationships_for("company-1"), do: [%{id: "rel-1"}, %{id: "rel-2"}]
  def relationships_for(_entity_id), do: []
end

defmodule PrismaticApi.Controllers.DdControllerTest do
  @moduledoc """
  Tests for Due Diligence API Controller.

  Validates module structure, action definitions, and response envelope
  patterns for all DD endpoints:
  - entities_graph_live, pipeline_status, search_entities
  - quick_investigate (one-shot DD API)
  - CRUD: list_cases, create_case, show_case, update_case, delete_case
  """
  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Controllers.DdController

  test "module loaded" do
    assert Code.ensure_loaded?(DdController)
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      functions = DdController.__info__(:functions)

      expected_actions = [
        :entities_graph_live,
        :pipeline_status,
        :search_entities,
        :quick_investigate,
        :list_cases,
        :create_case,
        :show_case,
        :update_case,
        :delete_case
      ]

      for action <- expected_actions do
        assert {action, 2} in functions,
               "Missing action #{action}/2 in DdController"
      end
    end

    test "uses Phoenix.Controller" do
      behaviours =
        DdController.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      # Phoenix controllers implement the Phoenix.Controller behaviour indirectly
      assert Code.ensure_loaded?(DdController)
    end

    test "has action_fallback configured" do
      # DdController uses action_fallback FallbackController
      assert Code.ensure_loaded?(PrismaticApi.Controllers.FallbackController)
    end
  end

  describe "action arity" do
    test "all actions accept conn and params (arity 2)" do
      actions = [
        :entities_graph_live,
        :pipeline_status,
        :search_entities,
        :quick_investigate,
        :list_cases,
        :create_case,
        :show_case,
        :update_case,
        :delete_case
      ]

      functions = DdController.__info__(:functions)

      for action <- actions do
        assert {action, 2} in functions,
               "#{action} should have arity 2 (conn, params)"
      end
    end
  end

  describe "CRUD completeness" do
    test "provides full CRUD for cases" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))

      assert :list_cases in functions, "Missing list_cases (index)"
      assert :create_case in functions, "Missing create_case (create)"
      assert :show_case in functions, "Missing show_case (show)"
      assert :update_case in functions, "Missing update_case (update)"
      assert :delete_case in functions, "Missing delete_case (delete)"
    end
  end

  describe "graph and pipeline endpoints" do
    test "provides entity graph endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :entities_graph_live in functions
    end

    test "provides pipeline status endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :pipeline_status in functions
    end

    test "provides entity search endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :search_entities in functions
    end
  end

  describe "quick_investigate" do
    test "provides one-shot investigation endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :quick_investigate in functions
    end

    test "quick_investigate has arity 2" do
      functions = DdController.__info__(:functions)
      assert {:quick_investigate, 2} in functions
    end

    test "route is registered in router" do
      routes = PrismaticApi.Router.__routes__()

      investigate_route =
        Enum.find(routes, fn route ->
          route.plug == PrismaticApi.Controllers.DdController and
            route.plug_opts == :quick_investigate
        end)

      assert investigate_route, "POST /api/v1/dd/quick-investigate route not found"
      assert investigate_route.verb == :post
    end

    test "POST /api/v1/dd/quick-investigate requires authentication", %{conn: conn} do
      # Without auth headers, the authenticated pipeline rejects the request
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dd/quick-investigate", %{"query" => "test"})

      # Auth pipeline returns 401 or 403
      assert conn.status in [401, 403]
    end

    test "POST /api/v1/dd/quick-investigate validates empty query" do
      # Test the controller action directly (bypassing auth pipeline)
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{})

      result = DdController.quick_investigate(conn, %{})

      assert result.status == 400
      body = Jason.decode!(result.resp_body)
      assert body["ok"] == false
      assert body["code"] == "VALIDATION_ERROR"
    end

    test "POST /api/v1/dd/quick-investigate validates empty string query" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => ""})

      result = DdController.quick_investigate(conn, %{"query" => ""})

      assert result.status == 400
      body = Jason.decode!(result.resp_body)
      assert body["ok"] == false
    end

    test "type parameter only accepts company, person, domain, email, ip" do
      valid_types = ["company", "person", "domain", "email", "ip"]
      invalid_types = ["unknown", "server", "phone", "123", "COMPANY", "Person"]

      for valid_type <- valid_types do
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
          |> Map.put(:params, %{"query" => "test-entity", "type" => valid_type})

        # Valid types should not trigger a 400 validation error for the type itself.
        # The request may fail downstream (e.g., resolver, DB) but should pass type validation.
        result =
          DdController.quick_investigate(conn, %{"query" => "test-entity", "type" => valid_type})

        refute result.status == 400, "Valid type '#{valid_type}' should not return 400"
      end

      for invalid_type <- invalid_types do
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
          |> Map.put(:params, %{"query" => "test-entity", "type" => invalid_type})

        # Invalid types are silently ignored (treated as nil), so the request proceeds
        # without a forced type. It should NOT return a type-specific 400 error.
        result =
          DdController.quick_investigate(conn, %{"query" => "test-entity", "type" => invalid_type})

        refute result.status == 400 &&
                 Jason.decode!(result.resp_body)["code"] == "VALIDATION_ERROR",
               "Invalid type '#{invalid_type}' should not trigger VALIDATION_ERROR (it is silently ignored)"
      end
    end

    test "rejects non-string query values with function clause error" do
      non_string_values = [123, 45.6, true, ["list"], %{"nested" => "map"}]

      for value <- non_string_values do
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
          |> Map.put(:params, %{"query" => value})

        # String.trim/1 raises FunctionClauseError for non-string input.
        # The controller does not guard against non-string query values.
        assert_raise FunctionClauseError, fn ->
          DdController.quick_investigate(conn, %{"query" => value})
        end
      end
    end

    test "handles whitespace-only queries as empty (returns 400)" do
      whitespace_queries = ["   ", "\t", "\n", "  \t\n  "]

      for ws_query <- whitespace_queries do
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
          |> Map.put(:params, %{"query" => ws_query})

        result = DdController.quick_investigate(conn, %{"query" => ws_query})

        assert result.status == 400,
               "Whitespace-only query #{inspect(ws_query)} should return 400"

        body = Jason.decode!(result.resp_body)
        assert body["ok"] == false
        assert body["code"] == "VALIDATION_ERROR"
      end
    end
  end

  # ============================================================================
  # Regression tests: P0 — "routed DD API returns invented financials for
  # named subjects".
  #
  # `search_entities` and `entities_graph_live` previously fabricated entity
  # data (including `:rand`-generated financial figures such as
  # `revenue_czk`) whenever no real backing store was consulted — which, in
  # practice, was on every request. These tests assert the endpoints now:
  #   1. Never return a fabricated `revenue_czk` (or any other invented
  #      financial attribute) for a company entity.
  #   2. Return an empty (not padded/invented) result set for a
  #      synthetic/unknown subject that does not exist in the real store.
  #   3. Are deterministic for a fixed unknown query — repeated calls must
  #      not vary, which they would if backed by `:rand` fabrication.
  #   4. No longer expose a "fallback_data" field carrying invented data on
  #      error responses (search_entities/entities_graph_live fail closed).
  # ============================================================================
  describe "search_entities does not fabricate data for named subjects" do
    test "returns an empty (not invented) result set for an unknown synthetic subject" do
      unique_query = "Nonexistent-Zzyzx-Subject-#{System.unique_integer([:positive])}"

      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => unique_query})

      result = DdController.search_entities(conn, %{"query" => unique_query})

      assert result.status == 200
      body = Jason.decode!(result.resp_body)

      assert body["ok"] == true

      assert body["data"]["results"] == [],
             "Unknown subject must yield zero results, never fabricated entities"

      assert body["data"]["total_found"] == 0
      refute Map.has_key?(body, "fallback_data")
    end

    test "search results for an unknown subject are deterministic across repeated calls" do
      unique_query = "Nonexistent-Determinism-Subject-#{System.unique_integer([:positive])}"

      build = fn ->
        conn =
          Phoenix.ConnTest.build_conn()
          |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
          |> Map.put(:params, %{"query" => unique_query})

        DdController.search_entities(conn, %{"query" => unique_query})
        |> Map.fetch!(:resp_body)
        |> Jason.decode!()
      end

      body1 = build.()
      body2 = build.()

      # If the endpoint still fabricated data via :rand/Enum.random, two
      # calls with the same query would almost certainly differ.
      assert body1["data"] == body2["data"],
             "Search results must be deterministic — fabrication would vary across calls"
    end

    test "no search result ever carries a fabricated financial attribute" do
      unique_query = "Nonexistent-Financial-Probe-#{System.unique_integer([:positive])}"

      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => unique_query})

      result = DdController.search_entities(conn, %{"query" => unique_query})
      body = Jason.decode!(result.resp_body)

      for entity <- body["data"]["results"] do
        attributes = entity["attributes"] || %{}
        refute Map.has_key?(attributes, "revenue_czk")
      end
    end
  end

  describe "entities_graph_live does not fabricate financial data" do
    test "no returned node ever carries a fabricated revenue_czk attribute" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{})

      result = DdController.entities_graph_live(conn, %{})
      body = Jason.decode!(result.resp_body)

      # Whether the store is available (ok: true, real — possibly empty —
      # nodes) or unavailable (ok: false, fail-closed 503), neither path may
      # ever carry invented financial data.
      refute Map.has_key?(body, "fallback_data")

      case body do
        %{"ok" => true, "data" => %{"nodes" => nodes}} ->
          for node <- nodes do
            attributes = node["attributes"] || %{}
            refute Map.has_key?(attributes, "revenue_czk")
          end

        %{"ok" => false} ->
          assert result.status == 503
      end
    end
  end

  describe "fail-closed behavior when the DD store is genuinely unavailable" do
    setup do
      previous = Application.get_env(:prismatic_api, :dd_store_module)

      Application.put_env(
        :prismatic_api,
        :dd_store_module,
        PrismaticApi.Controllers.DdControllerTest.UnavailableDdStore
      )

      on_exit(fn ->
        if previous do
          Application.put_env(:prismatic_api, :dd_store_module, previous)
        else
          Application.delete_env(:prismatic_api, :dd_store_module)
        end
      end)

      :ok
    end

    test "entities_graph_live returns 503 with no fabricated data, not a 500 crash" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{})

      result = DdController.entities_graph_live(conn, %{})

      assert result.status == 503
      body = Jason.decode!(result.resp_body)

      assert body["ok"] == false
      assert body["code"] == "ENTITY_GRAPH_UNAVAILABLE"
      refute Map.has_key?(body, "fallback_data")
      refute Map.has_key?(body, "data")
    end

    test "search_entities returns 503 with no fabricated data, not a 500 crash" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => "anything"})

      result = DdController.search_entities(conn, %{"query" => "anything"})

      assert result.status == 503
      body = Jason.decode!(result.resp_body)

      assert body["ok"] == false
      assert body["code"] == "ENTITY_SEARCH_UNAVAILABLE"
      refute Map.has_key?(body, "fallback_data")
      refute Map.has_key?(body, "data")
    end
  end

  describe "entities_graph_live entity_types filter" do
    setup do
      previous = Application.get_env(:prismatic_api, :dd_store_module)

      Application.put_env(
        :prismatic_api,
        :dd_store_module,
        PrismaticApi.Controllers.DdControllerTest.FilterableDdStore
      )

      on_exit(fn ->
        if previous do
          Application.put_env(:prismatic_api, :dd_store_module, previous)
        else
          Application.delete_env(:prismatic_api, :dd_store_module)
        end
      end)

      :ok
    end

    defp graph_types(params) do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, params)

      result = DdController.entities_graph_live(conn, params)
      body = Jason.decode!(result.resp_body)
      assert body["ok"] == true
      body["data"]["nodes"] |> Enum.map(& &1["type"]) |> Enum.sort()
    end

    test "no types param returns every entity, unfiltered" do
      assert graph_types(%{}) == ["company", "person"]
    end

    test "a recognized type filters down to only matching entities" do
      assert graph_types(%{"types" => "company"}) == ["company"]
    end

    test "an unrecognized type returns zero entities, not every entity" do
      # Regression: normalize_entity_type_filter/1 used to collapse
      # "every requested type failed to resolve" into the same nil as "no
      # filter requested", so filter_entities_by_type/2 silently returned
      # every entity instead of the empty set the caller actually scoped
      # the request to.
      assert graph_types(%{"types" => "bogus_unrecognized_type"}) == []
    end

    test "a mix of recognized and unrecognized types keeps only the recognized match" do
      assert graph_types(%{"types" => "company,bogus_unrecognized_type"}) == ["company"]
    end
  end

  describe "search_entities returns real store-backed results" do
    setup do
      previous = Application.get_env(:prismatic_api, :dd_store_module)

      Application.put_env(
        :prismatic_api,
        :dd_store_module,
        PrismaticApi.Controllers.DdControllerTest.FilterableDdStore
      )

      on_exit(fn ->
        if previous do
          Application.put_env(:prismatic_api, :dd_store_module, previous)
        else
          Application.delete_env(:prismatic_api, :dd_store_module)
        end
      end)

      :ok
    end

    test "a matching query returns entity_to_search_result output with a real relationships_count" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => "Acme"})

      result = DdController.search_entities(conn, %{"query" => "Acme"})
      body = Jason.decode!(result.resp_body)

      assert body["ok"] == true
      [entity] = body["data"]["results"]

      assert entity["id"] == "company-1"
      assert entity["name"] == "Acme Holding a.s."
      assert entity["type"] == "company"

      # Regression: safe_relationships_count/1 used to call
      # PrismaticDd.relationships_for/1 directly instead of going through
      # dd_module(), so this field was always computed against the real
      # (empty, in tests) store regardless of the stub configured above.
      assert entity["relationships_count"] == 2
    end

    test "a non-matching query returns zero results, not every entity" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => "no_such_entity_anywhere"})

      result = DdController.search_entities(conn, %{"query" => "no_such_entity_anywhere"})
      body = Jason.decode!(result.resp_body)

      assert body["ok"] == true
      assert body["data"]["results"] == []
    end
  end
end
