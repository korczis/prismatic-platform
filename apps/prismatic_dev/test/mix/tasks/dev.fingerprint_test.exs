defmodule Mix.Tasks.Dev.FingerprintTest do
  use ExUnit.Case, async: false

  # The combined env/fingerprint task coverage lives in dev.env_test.exs
  # (both tasks share one fixture). This file pins the task's public shape.
  test "task exists, is documented and accepts --format json" do
    assert Code.ensure_loaded?(Mix.Tasks.Dev.Fingerprint)
    assert function_exported?(Mix.Tasks.Dev.Fingerprint, :run, 1)
    assert Mix.Task.shortdoc(Mix.Tasks.Dev.Fingerprint) =~ ~r/fingerprint/i
    assert Mix.Task.moduledoc(Mix.Tasks.Dev.Fingerprint) =~ "--format"
  end
end
