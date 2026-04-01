defmodule PrismaticWeb.Labs.VisitorIntelligenceDetailLiveTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Labs.VisitorIntelligenceDetailLive)
  end
end
