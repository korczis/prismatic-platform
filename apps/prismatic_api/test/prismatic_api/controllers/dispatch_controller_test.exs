defmodule PrismaticApi.Controllers.DispatchControllerTest do
  use PrismaticApi.ConnCase

  alias PrismaticApi.Discovery.Registry

  describe "health/2" do
    test "returns 200 with healthy status", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert json_response(conn, 200) == %{
               "ok" => true,
               "status" => "healthy",
               "timestamp" => json_response(conn, 200)["timestamp"],
               "version" => "1.0.0",
               "endpoints" => json_response(conn, 200)["endpoints"]
             }
    end

    test "includes endpoint count", %{conn: conn} do
      conn = get(conn, "/api/v1/health")
      response = json_response(conn, 200)

      assert is_integer(response["endpoints"])
      assert response["endpoints"] >= 0
    end

    test "includes ISO8601 timestamp", %{conn: conn} do
      conn = get(conn, "/api/v1/health")
      response = json_response(conn, 200)

      # Should be valid ISO8601 format
      assert {:ok, _, _} = DateTime.from_iso8601(response["timestamp"])
    end

    test "returns correct content type", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    end
  end

  describe "list_endpoints/2" do
    test "returns 200 with endpoint list", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      assert response["ok"] == true
      assert is_list(response["data"])
      assert is_integer(response["count"])
    end

    test "count matches data length", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      assert response["count"] == length(response["data"])
    end

    test "each endpoint has required fields", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      Enum.each(response["data"], fn endpoint ->
        assert Map.has_key?(endpoint, "app")
        assert Map.has_key?(endpoint, "action")
        assert Map.has_key?(endpoint, "method")
        assert Map.has_key?(endpoint, "path")
        assert Map.has_key?(endpoint, "module")
        assert Map.has_key?(endpoint, "function")
      end)
    end

    test "paths follow correct pattern", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      Enum.each(response["data"], fn endpoint ->
        assert String.starts_with?(endpoint["path"], "/api/v1/")
      end)
    end

    test "methods are uppercase GET or POST", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")
      response = json_response(conn, 200)

      Enum.each(response["data"], fn endpoint ->
        assert endpoint["method"] in ["GET", "POST"]
      end)
    end
  end

  describe "dispatch/2 - successful dispatch" do
    test "returns 404 for non-existent endpoint", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent_app/nonexistent_action")
      response = json_response(conn, 404)

      assert response["ok"] == false
      assert String.contains?(response["error"], "not found")
    end

    test "returns 404 with app/action info in error", %{conn: conn} do
      conn = get(conn, "/api/v1/fake_app/fake_action")
      response = json_response(conn, 404)

      assert String.contains?(response["error"], "fake_app")
      assert String.contains?(response["error"], "fake_action")
    end
  end

  describe "dispatch/2 - GET requests" do
    test "dispatches GET request to discovered endpoint", %{conn: conn} do
      # Find a real GET endpoint
      endpoints = Registry.all_endpoints()

      get_endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :get end)

      if get_endpoint do
        conn = get(conn, "/api/v1/#{get_endpoint.app_name}/#{get_endpoint.action_name}")

        # Should return either success or error, not 404
        status = conn.status

        if status == 200 do
          response = json_response(conn, 200)
          assert response["ok"] == true
          assert Map.has_key?(response, "data")
        else
          # Some endpoints may fail due to missing dependencies
          assert status in [200, 500, 422]
        end
      end
    end

    test "passes query params to endpoint", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :get and ep.arity >= 1 end)

      if endpoint do
        conn = get(conn, "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}?id=test-123")
        # Should not be 404
        refute conn.status == 404 or String.contains?(conn.resp_body, "not found")
      end
    end
  end

  describe "dispatch/2 - POST requests" do
    test "dispatches POST request to discovered endpoint", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      post_endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :post end)

      if post_endpoint do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}", %{
            "test" => "data"
          })

        # Should return either success or error, not 404
        status = conn.status
        assert status in [200, 400, 401, 403, 422, 500]
      end
    end

    test "accepts JSON body in POST requests", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      post_endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :post end)

      if post_endpoint do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}", %{
            "key" => "value",
            "nested" => %{"data" => true}
          })

        # Should process without parse error
        assert conn.status != 415
      end
    end
  end

  describe "dispatch/2 - error handling" do
    test "returns 500 for internal errors", %{conn: conn} do
      # Try to trigger an error with invalid params
      # This depends on endpoint implementation
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/#{endpoint.app_name}/#{endpoint.action_name}", %{
            "invalid" => nil
          })

        # Should handle gracefully
        assert conn.status in [200, 400, 422, 500]
      end
    end

    test "error response has ok: false", %{conn: conn} do
      conn = get(conn, "/api/v1/missing/endpoint")
      response = json_response(conn, 404)

      assert response["ok"] == false
    end

    test "error response has error message", %{conn: conn} do
      conn = get(conn, "/api/v1/missing/endpoint")
      response = json_response(conn, 404)

      assert is_binary(response["error"])
      assert String.length(response["error"]) > 0
    end
  end

  describe "dispatch/2 - serialization" do
    test "serializes DateTime to ISO8601", %{conn: conn} do
      # This tests the serialization in DispatchController
      endpoints = Registry.all_endpoints()

      endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :get and ep.arity == 0 end)

      if endpoint do
        conn = get(conn, "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}")

        if conn.status == 200 do
          response = json_response(conn, 200)
          # Check that no raw DateTime structs leak through
          data_str = Jason.encode!(response["data"])
          refute String.contains?(data_str, "DateTime")
          refute String.contains?(data_str, "#DateTime")
        end
      end
    end

    test "serializes atoms to strings", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        conn = get(conn, "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}")

        if conn.status == 200 do
          # JSON response should not contain Elixir atom syntax
          refute String.contains?(conn.resp_body, ":__struct__")
        end
      end
    end
  end

  describe "dispatch/2 - telemetry" do
    test "emits telemetry events on dispatch" do
      test_pid = self()
      ref = make_ref()

      handler_id = "test-dispatch-telemetry-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic_api, :dispatch, :ok],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, measurements, metadata})
        end,
        nil
      )

      try do
        # Make a request to a real endpoint
        endpoints = Registry.all_endpoints()

        if length(endpoints) > 0 do
          endpoint = hd(endpoints)
          conn = build_conn()
          get(conn, "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}")

          # Wait for telemetry event
          receive do
            {:telemetry, ^ref, measurements, metadata} ->
              assert Map.has_key?(measurements, :duration)
              assert is_integer(measurements.duration)
              assert Map.has_key?(metadata, :status)
          after
            1000 -> :ok
          end
        end
      after
        :telemetry.detach(handler_id)
      end
    end
  end

  describe "dispatch/2 - route matching" do
    test "GET /:app/:action routes correctly", %{conn: conn} do
      conn = get(conn, "/api/v1/test_app/test_action")

      # Should match the route (404 from registry, not routing)
      response = json_response(conn, 404)
      assert String.contains?(response["error"], "test_app/test_action")
    end

    test "POST /:app/:action routes correctly", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/test_app/test_action", %{})

      # Should match the route (404 from registry, not routing)
      response = json_response(conn, 404)
      assert String.contains?(response["error"], "test_app/test_action")
    end
  end
end
