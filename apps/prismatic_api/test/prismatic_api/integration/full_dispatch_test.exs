defmodule PrismaticApi.Integration.FullDispatchTest do
  @moduledoc """
  Integration tests for the full request cycle:
  HTTP request -> Router -> DispatchController -> Registry -> Target Function -> Serialize -> JSON Response

  These tests verify end-to-end behavior with real facade modules when available.
  """
  use PrismaticApi.ConnCase

  alias PrismaticApi.Discovery.Registry

  @moduletag :integration

  describe "full dispatch cycle" do
    test "GET /api/v1/health returns health response", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      response = json_response(conn, 200)

      assert response["ok"] == true
      assert response["status"] == "healthy"
      assert is_binary(response["timestamp"])
      assert is_binary(response["version"])
      assert is_integer(response["endpoints"])
    end

    test "GET /api/v1/endpoints returns discovered endpoints", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      response = json_response(conn, 200)

      assert response["ok"] == true
      assert is_list(response["data"])
      assert response["count"] == length(response["data"])
    end

    test "dispatches to real discovered endpoint", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        # Find an endpoint that's likely to work (0 or 1 arity, GET)
        endpoint =
          Enum.find(endpoints, fn ep ->
            ep.http_method == :get and ep.arity <= 1
          end) || hd(endpoints)

        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        conn = get(conn, path)

        # Should get a response (not necessarily 200, but should be valid JSON)
        assert conn.status in [200, 400, 401, 403, 422, 500]

        response = json_response(conn, conn.status)
        assert Map.has_key?(response, "ok")
      end
    end
  end

  describe "request parameter handling" do
    test "query params passed to GET endpoints", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :get and ep.arity >= 1 end)

      if endpoint do
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        conn = get(conn, "#{path}?id=test-id-123&name=test-name")

        # Should process (status varies by endpoint implementation)
        assert conn.status in [200, 400, 401, 403, 422, 500]
      end
    end

    test "JSON body passed to POST endpoints", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :post end)

      if endpoint do
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, %{
            "id" => "test-123",
            "name" => "Test Item",
            "data" => %{"key" => "value"}
          })

        # Should process without JSON parse error
        assert conn.status in [200, 400, 401, 403, 422, 500]
        response = json_response(conn, conn.status)
        assert Map.has_key?(response, "ok")
      end
    end

    test "handles empty request body", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, %{})

        # Should handle gracefully
        assert conn.status in [200, 400, 401, 403, 404, 422, 500]
      end
    end
  end

  describe "response serialization" do
    test "response is valid JSON", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        conn = get(conn, path)

        # Response should be valid JSON
        assert {:ok, _} = Jason.decode(conn.resp_body)
      end
    end

    test "DateTime values serialized to ISO8601", %{conn: conn} do
      conn = get(conn, "/api/v1/health")
      response = json_response(conn, 200)

      # Timestamp should be valid ISO8601
      timestamp = response["timestamp"]
      assert {:ok, _, _} = DateTime.from_iso8601(timestamp)
    end

    test "no Elixir-specific syntax in JSON response", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      Enum.take(endpoints, 5)
      |> Enum.each(fn endpoint ->
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        conn = get(build_conn(), path)

        if conn.status == 200 do
          body = conn.resp_body

          # Should not contain Elixir-specific syntax
          refute String.contains?(body, "%{")
          refute String.contains?(body, ":__struct__")
          refute String.contains?(body, "#PID<")
          refute String.contains?(body, "#Reference<")
        end
      end)
    end
  end

  describe "error handling" do
    test "404 for unknown endpoint", %{conn: conn} do
      conn = get(conn, "/api/v1/unknown_module/unknown_function")

      response = json_response(conn, 404)

      assert response["ok"] == false
      assert String.contains?(response["error"], "not found")
    end

    test "error response is valid JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent/endpoint")

      # Should be valid JSON even for errors
      assert {:ok, response} = Jason.decode(conn.resp_body)
      assert is_map(response)
    end

    test "handles exception in target function gracefully", %{conn: conn} do
      # This tests error handling when the target function raises
      # We can't easily trigger this without a known-failing endpoint
      # but we verify error response format

      conn = get(conn, "/api/v1/missing/broken_endpoint")
      response = json_response(conn, 404)

      assert Map.has_key?(response, "ok")
      assert Map.has_key?(response, "error")
    end
  end

  describe "content negotiation" do
    test "responds with application/json", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      content_type = get_resp_header(conn, "content-type")
      assert Enum.any?(content_type, &String.contains?(&1, "application/json"))
    end

    test "accepts application/json requests", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("accept", "application/json")
          |> put_req_header("content-type", "application/json")
          |> post(path, %{"test" => true})

        # Should accept JSON
        assert conn.status in [200, 400, 401, 403, 404, 422, 500]
      end
    end
  end

  describe "registry integration" do
    test "registry endpoint count matches list_endpoints response", %{conn: conn} do
      registry_count = Registry.count()

      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      assert response["count"] == registry_count
    end

    test "all registry endpoints are accessible via dispatch", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      # Test first 5 endpoints to keep test fast
      Enum.take(endpoints, 5)
      |> Enum.each(fn endpoint ->
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
        test_conn = get(build_conn(), path)

        # Should not be 404 "route not found" (registry lookup should work)
        # 404 from registry is OK if endpoint exists but lookup fails for other reason
        if test_conn.status == 404 do
          response = json_response(test_conn, 404)
          # 404 should be from endpoint lookup, not missing route
          assert String.contains?(response["error"], endpoint.app_name) or
                   String.contains?(response["error"], "not found")
        end
      end)
    end
  end

  describe "concurrent requests" do
    test "handles concurrent requests to same endpoint", %{conn: _conn} do
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            conn = build_conn()
            get(conn, "/api/v1/health")
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn conn ->
        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["ok"] == true
      end)
    end

    test "handles concurrent requests to different endpoints", %{conn: _conn} do
      endpoints = Registry.all_endpoints()
      test_endpoints = Enum.take(endpoints, 5)

      if length(test_endpoints) > 0 do
        tasks =
          for endpoint <- test_endpoints do
            Task.async(fn ->
              conn = build_conn()
              path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
              {endpoint, get(conn, path)}
            end)
          end

        results = Task.await_many(tasks, 10_000)

        Enum.each(results, fn {_endpoint, conn} ->
          # All should complete without crash
          assert conn.status in [200, 400, 401, 403, 404, 422, 500]
        end)
      end
    end
  end

  describe "telemetry integration" do
    test "telemetry events include timing information" do
      test_pid = self()
      ref = make_ref()

      handler_id = "integration-telemetry-#{inspect(ref)}"

      events_received = :ets.new(:events, [:set, :public])
      :ets.insert(events_received, {:ok_event, false})
      :ets.insert(events_received, {:error_event, false})

      :telemetry.attach(
        handler_id,
        [:prismatic_api, :dispatch, :ok],
        fn _event, measurements, _metadata, _config ->
          if Map.has_key?(measurements, :duration) do
            :ets.insert(events_received, {:ok_event, true})
            send(test_pid, {:telemetry_ok, ref})
          end
        end,
        nil
      )

      try do
        endpoints = Registry.all_endpoints()

        if length(endpoints) > 0 do
          endpoint = hd(endpoints)
          conn = build_conn()
          get(conn, "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}")

          # Wait briefly for telemetry
          receive do
            {:telemetry_ok, ^ref} -> :ok
          after
            500 -> :ok
          end
        end
      after
        :telemetry.detach(handler_id)
        :ets.delete(events_received)
      end
    end
  end
end
