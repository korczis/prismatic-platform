defmodule PrismaticTelemetry.AutoResponseTest do
  @moduledoc """
  Regression tests for the auto-response error paths.

  Six failure branches built their message with `"...: \#{reason}"`, but `reason` on those
  branches is the error TUPLE `{:not_implemented, operation}` returned by
  `platform_operation/1`. Tuples do not implement `String.Chars`, so every one of those
  branches raised `Protocol.UndefinedError` instead of returning its `{:error, message}` --
  the failure handler itself failed, and only on the path that runs when something is
  already going wrong.

  These branches are reachable through the public `execute/2` by turning on the
  `:simulate_failures` switch that `platform_operation/1` reads.
  """

  use ExUnit.Case, async: false

  alias PrismaticTelemetry.AutoResponse

  @moduletag :unit

  setup do
    previous = Application.get_env(:prismatic_telemetry, :simulate_failures)
    Application.put_env(:prismatic_telemetry, :simulate_failures, true)

    on_exit(fn ->
      case previous do
        nil -> Application.delete_env(:prismatic_telemetry, :simulate_failures)
        value -> Application.put_env(:prismatic_telemetry, :simulate_failures, value)
      end
    end)

    alert = %{
      id: "alert_#{System.unique_integer([:positive])}",
      severity: :critical,
      metric: "cpu_usage",
      value: 99.0
    }

    %{alert: alert}
  end

  defp response(action, config) do
    %{
      id: "resp_#{System.unique_integer([:positive])}",
      action: action,
      config: config,
      max_executions: 10,
      cooldown_seconds: 0,
      safety_checks: []
    }
  end

  # Each of these drives one of the six branches that interpolated the tuple.
  # Each of these drives one of the six branches that interpolated the tuple. Action atoms
  # and config keys are taken from execute_action/3, not guessed -- a wrong atom lands in
  # the "Unknown action" branch and the test would pass without exercising anything.
  for {label, action, config} <- [
        {"restart_service", :restart_service, %{service: "prismatic_web"}},
        {"enable_circuit_breaker", :enable_circuit_breaker, %{circuit: "llm", duration: 30}},
        {"trigger_failover", :trigger_failover, %{primary: "web-a", backup: "web-b"}},
        {"update_configuration", :update_configuration, %{service: "prismatic_web", updates: %{pool_size: 20}}}
      ] do
    test "#{label} returns an error tuple instead of raising on a tuple reason", %{alert: alert} do
      result = AutoResponse.execute(alert, response(unquote(action), unquote(Macro.escape(config))))

      # The point of the regression: this call must RETURN, not raise. Before the fix the
      # interpolation blew up with Protocol.UndefinedError for String.Chars and tuple.
      assert {:error, _reason} = result
    end

    test "#{label} renders the tuple reason readably rather than crashing", %{alert: alert} do
      {:error, reason} =
        AutoResponse.execute(alert, response(unquote(action), unquote(Macro.escape(config))))

      message = if is_binary(reason), do: reason, else: inspect(reason)

      # inspect/1 on {:not_implemented, op} keeps the operation visible, which is the whole
      # reason the message exists.
      assert message =~ "not_implemented"
    end
  end

  test "scale_service returns an error tuple rather than raising", %{alert: alert} do
    # This one short-circuits on an earlier branch than the interpolation fixed here
    # ("Failed to get current scale"), so it is asserted on the property that matters --
    # the failure handler returns instead of blowing up -- rather than on a message it
    # never produces.
    result =
      AutoResponse.execute(
        alert,
        response(:scale_service, %{service: "prismatic_web", direction: :up, factor: 2})
      )

    assert {:error, reason} = result
    assert is_binary(reason)
  end

  describe "execute/2 on the success path" do
    setup do
      Application.put_env(:prismatic_telemetry, :simulate_failures, false)
      :ok
    end

    test "still returns :ok when the platform operation succeeds", %{alert: alert} do
      assert :ok = AutoResponse.execute(alert, response(:restart_service, %{service: "x"}))
    end
  end
end
