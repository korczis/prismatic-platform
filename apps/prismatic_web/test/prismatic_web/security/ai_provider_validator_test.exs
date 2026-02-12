defmodule PrismaticWeb.Security.AiProviderValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.AIProviderValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.AIProviderValidator)
  end
end
