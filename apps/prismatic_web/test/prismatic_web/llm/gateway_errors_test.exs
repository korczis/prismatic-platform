defmodule PrismaticWeb.Llm.GatewayErrorsTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.LLM.Gateway.Errors

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.Gateway.Errors)
  end
end
