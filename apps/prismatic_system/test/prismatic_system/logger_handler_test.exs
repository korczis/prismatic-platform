defmodule PrismaticSystem.LoggerHandlerTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Regression test for LoggerHandler Erlang :logger handler compatibility.

  Bug: LoggerHandler implemented :gen_event behaviour but was installed via
  :logger.add_handler/3 which requires log/2 callback.

  Fix: Replaced :gen_event callbacks with Erlang :logger handler API
  (log/2, adding_handler/1, removing_handler/1).
  """

  alias PrismaticSystem.LoggerHandler

  describe "Erlang :logger handler API" do
    test "exports log/2" do
      assert function_exported?(LoggerHandler, :log, 2)
    end

    test "exports adding_handler/1" do
      assert function_exported?(LoggerHandler, :adding_handler, 1)
    end

    test "exports removing_handler/1" do
      assert function_exported?(LoggerHandler, :removing_handler, 1)
    end

    test "log/2 handles string messages" do
      log_event = %{
        level: :info,
        msg: {:string, "test message"},
        meta: %{pid: self(), time: System.system_time(:microsecond)}
      }

      assert :ok = LoggerHandler.log(log_event, %{})
    end

    test "log/2 handles report messages" do
      log_event = %{
        level: :warning,
        msg: {:report, %{key: "value"}},
        meta: %{pid: self(), time: System.system_time(:microsecond)}
      }

      assert :ok = LoggerHandler.log(log_event, %{})
    end

    test "log/2 handles binary messages" do
      log_event = %{
        level: :error,
        msg: "raw binary message",
        meta: %{pid: self(), time: System.system_time(:microsecond)}
      }

      assert :ok = LoggerHandler.log(log_event, %{})
    end

    test "log/2 does not crash on malformed input" do
      log_event = %{
        level: :debug,
        msg: {:unknown_format, :something},
        meta: %{}
      }

      assert :ok = LoggerHandler.log(log_event, %{})
    end

    test "adding_handler/1 returns ok tuple" do
      config = %{id: :test_handler, level: :debug}
      assert {:ok, ^config} = LoggerHandler.adding_handler(config)
    end

    test "removing_handler/1 returns ok" do
      assert :ok = LoggerHandler.removing_handler(%{})
    end
  end

  describe "does not implement :gen_event" do
    test "does not export init/1 (gen_event callback)" do
      refute function_exported?(LoggerHandler, :init, 1)
    end

    test "does not export handle_event/2 (gen_event callback)" do
      refute function_exported?(LoggerHandler, :handle_event, 2)
    end
  end
end
