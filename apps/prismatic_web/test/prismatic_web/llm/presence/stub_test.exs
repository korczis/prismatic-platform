defmodule PrismaticWeb.LLM.Presence.StubTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.Presence.Stub)
  end
end
