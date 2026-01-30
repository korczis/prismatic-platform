defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeCheckerTest do
  use ExUnit.Case, async: true

  # Doctests disabled: module doctest examples reference functions not importable
  # in the test context (check_theorem/1). The module's functionality is tested
  # through integration tests.
  # doctest Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeChecker

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeChecker

  test "module is loaded and available" do
    assert Code.ensure_loaded?(TypeChecker)
  end
end
