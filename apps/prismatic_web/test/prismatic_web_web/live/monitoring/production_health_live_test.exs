defmodule PrismaticWeb.Monitoring.ProductionHealthLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Monitoring.ProductionHealthLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ProductionHealthLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(ProductionHealthLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(ProductionHealthLive, :render, 1)
    end
  end
end
