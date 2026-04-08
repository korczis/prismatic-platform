defmodule PrismaticWeb.DecisionInfrastructureLiveTest do
  @moduledoc """
  Tests for the Decision Infrastructure LiveView dashboard.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DecisionInfrastructureLive

  describe "module structure" do
    test "exports mount/3 callback" do
      assert function_exported?(DecisionInfrastructureLive, :mount, 3)
    end

    test "exports render/1 callback" do
      assert function_exported?(DecisionInfrastructureLive, :render, 1)
    end

    test "exports handle_info/2 callback" do
      assert function_exported?(DecisionInfrastructureLive, :handle_info, 2)
    end

    test "exports handle_event/3 callback" do
      assert function_exported?(DecisionInfrastructureLive, :handle_event, 3)
    end
  end
end
