defmodule Sparkline.Analysis.InterpretationBridgeTest do
  @moduledoc """
  Smoke tests for the Sparkline analysis interpretation bridge.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests for the
  interpretation generation and metrics logging.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.InterpretationBridge

  test "module is loaded" do
    assert Code.ensure_loaded?(InterpretationBridge)
  end

  test "exports public functions" do
    functions = InterpretationBridge.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
