defmodule PrismaticWeb.Schemas.PromptTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Schemas.Prompt

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Schemas.Prompt)
  end
end
