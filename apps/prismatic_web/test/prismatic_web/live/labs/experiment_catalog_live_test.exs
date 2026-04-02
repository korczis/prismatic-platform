defmodule PrismaticWeb.Labs.ExperimentCatalogLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Labs.ExperimentCatalogLive)
    end
  end
end
