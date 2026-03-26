defmodule PrismaticWeb.Live.Components.AgentExecutionMonitorTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.Components.AgentExecutionMonitor)
    end
  end
end
