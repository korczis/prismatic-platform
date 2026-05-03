defmodule Mix.Tasks.Promo.ValidateTest do
  @moduledoc """
  Smoke test for the promo.validate orchestrator. The orchestrator
  itself shells out to bash + invokes other Mix tasks, so this test
  focuses on what we own: code-path existence + module surface.
  Integration validation lives in the bash-script ratchet self-tests
  and in `just promo-validate` runs.
  """

  use ExUnit.Case, async: true

  test "task module is exposed under the expected name" do
    # The Mix task discovery layer maps `mix promo.validate` to this
    # module. If someone renames the module, the discovery breaks
    # silently (justfile target + CI references stop working).
    assert Code.ensure_loaded?(Mix.Tasks.Promo.Validate)
    assert function_exported?(Mix.Tasks.Promo.Validate, :run, 1)
  end

  test "module declares short and long doc" do
    {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(Mix.Tasks.Promo.Validate)
    assert String.contains?(moduledoc, "promo.validate")
    assert String.contains?(moduledoc, "fail-fast")
    assert String.contains?(moduledoc, "zola-build")
  end
end
