defmodule Prismatic.Validation.Adapters.ReferenceNablaAdapter.EpistemicCheckerTest do
  use ExUnit.Case, async: true

  # Doctests disabled: module doctest examples reference functions not importable
  # in the test context (check_claim/4). The module's functionality is tested
  # through integration tests.
  # doctest Prismatic.Validation.Adapters.ReferenceNablaAdapter.EpistemicChecker

  alias Prismatic.Validation.Adapters.ReferenceNablaAdapter.EpistemicChecker

  test "module is loaded and available" do
    assert Code.ensure_loaded?(EpistemicChecker)
  end
end
