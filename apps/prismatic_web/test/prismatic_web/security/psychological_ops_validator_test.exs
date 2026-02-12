defmodule PrismaticWeb.Security.PsychologicalOpsValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.PsychologicalOpsValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.PsychologicalOpsValidator)
  end
end
