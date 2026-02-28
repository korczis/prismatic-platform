defmodule PrismaticWeb.Security.KernelLlmValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.KernelLlmValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.KernelLlmValidator)
  end
end
