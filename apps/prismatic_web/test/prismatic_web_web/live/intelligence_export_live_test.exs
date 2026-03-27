defmodule PrismaticWeb.Admin.IntelligenceExportLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.IntelligenceExportLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IntelligenceExportLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(IntelligenceExportLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(IntelligenceExportLive, :render, 1)
    end
  end
end
