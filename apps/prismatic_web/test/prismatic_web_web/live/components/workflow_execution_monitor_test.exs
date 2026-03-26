defmodule PrismaticWeb.Live.Components.WorkflowExecutionMonitorTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.Components.WorkflowExecutionMonitor)
    end
  end
end
