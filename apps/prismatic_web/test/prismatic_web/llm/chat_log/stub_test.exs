defmodule PrismaticWeb.LLM.ChatLog.StubTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.ChatLog.Stub)
  end
end
