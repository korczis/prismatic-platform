defmodule PrismaticHealth.ReporterTest do
  @moduledoc """
  Smoke tests for the PrismaticHealth Reporter.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests for the
  multi-format report generation (JSON, HTML, Prometheus, text).
  """
  use ExUnit.Case, async: true

  alias PrismaticHealth.Reporter

  test "module is loaded" do
    assert Code.ensure_loaded?(Reporter)
  end

  test "exports public functions" do
    functions = Reporter.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
