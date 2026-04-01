defmodule PrismaticWeb.Hub.ObservabilityLiveTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Hub.ObservabilityLive)
  end
end
