defmodule PrismaticWeb.Admin.ObservabilityLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.ObservabilityLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ObservabilityLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(ObservabilityLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(ObservabilityLive, :render, 1)
    end
  end
end
