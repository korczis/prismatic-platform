defmodule PrismaticWeb.LLM.SocietyDirectory.StubTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.SocietyDirectory.Stub)
  end
end
