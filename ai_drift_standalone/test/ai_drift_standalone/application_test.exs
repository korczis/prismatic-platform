defmodule AiDriftStandalone.ApplicationTest do
  use ExUnit.Case

  describe "application" do
    test "application module is defined" do
      assert Code.ensure_loaded?(AiDriftStandalone.Application)
    end

    test "application implements start/2 callback" do
      assert function_exported?(AiDriftStandalone.Application, :start, 2)
    end

    test "application implements stop/1 callback" do
      assert function_exported?(AiDriftStandalone.Application, :stop, 1)
    end
  end

  describe "supervision tree modules" do
    test "AiDrift.Repo module is available" do
      assert Code.ensure_loaded?(AiDrift.Repo)
    end

    test "AiDriftStandalone.Endpoint module is available" do
      assert Code.ensure_loaded?(AiDriftStandalone.Endpoint)
    end

    test "AiDriftStandalone.Telemetry module is available" do
      assert Code.ensure_loaded?(AiDriftStandalone.Telemetry)
    end
  end
end
