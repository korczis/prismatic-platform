defmodule PrismaticApi.Plugs.TelemetryPlugTest do
  @moduledoc """
  Tests for the TelemetryPlug which emits telemetry events around API dispatch operations.
  """

  use ExUnit.Case, async: true
  use Plug.Test

  alias PrismaticApi.Plugs.TelemetryPlug

  setup do
    # Set up telemetry handler to capture events
    test_pid = self()

    :telemetry.attach_many(
      "test-handler-#{inspect(test_pid)}",
      [
        [:prismatic_api, :dispatch, :start],
        [:prismatic_api, :dispatch, :stop],
        [:prismatic_api, :dispatch, :error]
      ],
      fn event, measurements, metadata, _config ->
        send(test_pid, {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach("test-handler-#{inspect(test_pid)}")
    end)

    :ok
  end

  describe "init/1" do
    test "returns options unchanged" do
      opts = [some: :option]
      assert TelemetryPlug.init(opts) == opts
    end

    test "handles empty options" do
      assert TelemetryPlug.init([]) == []
    end
  end

  describe "call/2" do
    test "emits start event with request metadata" do
      conn =
        conn(:get, "/api/v1/test_app/test_action")
        |> Map.put(:path_params, %{"app" => "test_app", "action" => "test_action"})

      _conn = TelemetryPlug.call(conn, [])

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :start], measurements,
                      metadata}

      assert is_map(measurements)
      assert Map.has_key?(measurements, :system_time)
      assert metadata.app_name == "test_app"
      assert metadata.action_name == "test_action"
      assert metadata.method == "GET"
      assert metadata.path == "/api/v1/test_app/test_action"
    end

    test "registers before_send callback" do
      conn =
        conn(:post, "/api/v1/my_app/create")
        |> Map.put(:path_params, %{"app" => "my_app", "action" => "create"})

      result_conn = TelemetryPlug.call(conn, [])

      # Check that before_send callbacks were registered in private
      assert length(result_conn.private.before_send) > 0
    end

    test "emits stop event with duration when response is sent" do
      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> TelemetryPlug.call([])
        |> put_status(200)
        |> send_resp(200, "ok")

      # Start event
      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :start], _, _}

      # Stop event with duration
      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :stop], measurements,
                      metadata}

      assert is_integer(measurements.duration)
      assert measurements.duration >= 0
      assert metadata.status_code == 200
      assert metadata.app_name == "app"
      assert metadata.action_name == "action"
    end

    test "emits error event for 4xx status codes" do
      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> TelemetryPlug.call([])
        |> put_status(404)
        |> send_resp(404, "not found")

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :error], measurements,
                      metadata}

      assert is_integer(measurements.duration)
      assert metadata.status_code == 404
    end

    test "emits error event for 5xx status codes" do
      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> TelemetryPlug.call([])
        |> put_status(500)
        |> send_resp(500, "internal error")

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :error], measurements,
                      metadata}

      assert is_integer(measurements.duration)
      assert metadata.status_code == 500
    end

    test "handles requests without path params" do
      conn = conn(:get, "/api/v1/health")

      result_conn = TelemetryPlug.call(conn, [])

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :start], _, metadata}
      assert metadata.app_name == nil
      assert metadata.action_name == nil
      refute result_conn.halted
    end

    test "includes endpoint_def in metadata when assigned" do
      endpoint_def = %{
        module: TestModule,
        function: :test_function,
        arity: 2
      }

      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> Plug.Conn.assign(:endpoint_def, endpoint_def)
        |> TelemetryPlug.call([])
        |> put_status(200)
        |> send_resp(200, "ok")

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :stop], _, metadata}
      assert metadata.module == TestModule
      assert metadata.function == :test_function
      assert metadata.arity == 2
    end

    test "includes api_error in metadata when assigned" do
      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> Plug.Conn.assign(:api_error, :not_found)
        |> TelemetryPlug.call([])
        |> put_status(404)
        |> send_resp(404, "not found")

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :error], _, metadata}
      assert metadata.error == "not_found"
    end

    test "includes user_id in metadata when authenticated" do
      user = %{id: 123}

      conn =
        conn(:get, "/api/v1/app/action")
        |> Map.put(:path_params, %{"app" => "app", "action" => "action"})
        |> Plug.Conn.assign(:current_user, user)
        |> TelemetryPlug.call([])
        |> put_status(200)
        |> send_resp(200, "ok")

      assert_receive {:telemetry_event, [:prismatic_api, :dispatch, :stop], _, metadata}
      assert metadata.user_id == 123
    end
  end
end
