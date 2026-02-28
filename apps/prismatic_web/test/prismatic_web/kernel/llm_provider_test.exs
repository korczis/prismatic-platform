defmodule PrismaticWeb.Kernel.LLMProviderTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Kernel.LLMProvider

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Kernel.LLMProvider)
  end
end
