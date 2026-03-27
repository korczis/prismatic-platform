defmodule PrismaticWeb.OSINT.GraphLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.OSINT.GraphLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(GraphLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(GraphLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(GraphLive, :render, 1)
    end
  end
end
