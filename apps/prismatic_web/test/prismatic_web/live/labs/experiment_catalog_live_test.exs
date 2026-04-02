defmodule PrismaticWeb.Labs.ExperimentCatalogLiveTest do
  use ExUnit.Case, async: true

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Labs.ExperimentCatalogLive)
  end
end
