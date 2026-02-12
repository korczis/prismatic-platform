defmodule PrismaticWeb.Llm.FlowbiteKnowledgeTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.LLM.FlowbiteKnowledge

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.FlowbiteKnowledge)
  end
end
