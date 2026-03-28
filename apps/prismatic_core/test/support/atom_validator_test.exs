defmodule Support.AtomValidatorTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "module" do
    test "module exists" do
      assert Code.ensure_loaded?(Support.AtomValidator)
    end
  end
end
