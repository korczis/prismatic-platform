defmodule PrismaticWeb.Live.Helpers.VisibilityRefreshTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.Helpers.VisibilityRefresh)
    end
  end
end
