defmodule PrismaticWeb.LLM.ChatSessionTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.ChatSession)
  end
end
