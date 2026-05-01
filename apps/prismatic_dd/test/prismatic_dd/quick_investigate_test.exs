defmodule PrismaticDd.QuickInvestigateTest do
  @moduledoc """
  TACH structural mirror — QuickInvestigate is exercised end-to-end via
  the persist_REDACTED_case Mix task and the CFO demo LiveView pipeline.
  """

  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(PrismaticDd.QuickInvestigate)
  end
end
