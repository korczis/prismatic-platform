defmodule PrismaticWeb.IdeLive.InspectorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.IdeLive.Inspector

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Inspector)
    end

    test "has mount/3 callback" do
      assert function_exported?(Inspector, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(Inspector, :render, 1)
    end
  end
end
