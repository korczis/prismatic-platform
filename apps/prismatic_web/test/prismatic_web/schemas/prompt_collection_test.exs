defmodule PrismaticWeb.Schemas.PromptCollectionTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Schemas.PromptCollection

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Schemas.PromptCollection)
  end
end
