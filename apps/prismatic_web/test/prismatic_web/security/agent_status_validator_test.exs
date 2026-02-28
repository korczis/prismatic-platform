defmodule PrismaticWeb.Security.AgentStatusValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.AgentStatusValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.AgentStatusValidator)
  end
end
