defmodule PrismaticWeb.Live.Helpers.RBACTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.Helpers.RBAC)
    end
  end
end
