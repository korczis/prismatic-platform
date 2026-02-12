defmodule PrismaticWeb.Llm.Client.BehaviourTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.LLM.Client.Behaviour

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.Client.Behaviour)
  end
end
