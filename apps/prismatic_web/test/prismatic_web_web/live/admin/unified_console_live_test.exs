defmodule PrismaticWeb.Admin.UnifiedConsoleLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.UnifiedConsoleLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(UnifiedConsoleLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(UnifiedConsoleLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(UnifiedConsoleLive, :render, 1)
    end
  end
end
