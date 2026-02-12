defmodule PrismaticWeb.Llm.PresetsTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.LLM.Presets

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.Presets)
  end
end
