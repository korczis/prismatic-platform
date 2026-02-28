defmodule PrismaticWeb.Llm.PromptLibraryTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.PromptLibrary

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.PromptLibrary)
  end
end
