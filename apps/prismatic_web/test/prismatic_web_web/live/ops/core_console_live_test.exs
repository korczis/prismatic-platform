defmodule PrismaticWeb.Ops.CoreConsoleLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Ops.CoreConsoleLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CoreConsoleLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(CoreConsoleLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(CoreConsoleLive, :render, 1)
    end
  end
end
