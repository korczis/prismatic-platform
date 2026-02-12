defmodule PrismaticWeb.Schemas.PromptRunTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Schemas.PromptRun

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Schemas.PromptRun)
  end
end
