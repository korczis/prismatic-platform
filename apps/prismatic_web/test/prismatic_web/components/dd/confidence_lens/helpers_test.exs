defmodule PrismaticWeb.Components.DD.ConfidenceLens.HelpersTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Helpers`. Full coverage
  lives in `confidence_lens_test.exs`; this file verifies module load
  + public function exports.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Helpers

  test "module is loaded" do
    assert Code.ensure_loaded?(Helpers)
  end

  test "public helpers are exported" do
    for {fun, arity} <- [
          {:score_severity, 1},
          {:score_text_class, 1},
          {:score_stroke_class, 1},
          {:severity_text_class, 1},
          {:severity_stroke_class, 1},
          {:severity_pill_class, 1},
          {:accent_text_class, 1},
          {:accent_stroke_class, 1},
          {:accent_ring_class, 1},
          {:sparkline_path, 3},
          {:circumference, 1},
          {:dashoffset, 2},
          {:clamp_score, 1}
        ] do
      assert function_exported?(Helpers, fun, arity),
             "Helpers does not export #{fun}/#{arity}"
    end
  end
end
