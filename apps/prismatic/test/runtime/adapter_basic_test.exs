defmodule Prismatic.Runtime.AdapterBasicTest do
  @moduledoc """
  Basic test to verify Runtime.Adapter module loads and compiles correctly.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Runtime.Adapter

  describe "Runtime.Adapter module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Prismatic.Runtime.Adapter)
    end

    test "has required functions defined" do
      # Check function exports
      exports = Prismatic.Runtime.Adapter.__info__(:functions)

      assert Keyword.has_key?(exports, :step_enqueued)
      assert Keyword.has_key?(exports, :step_started)
      assert Keyword.has_key?(exports, :step_finished)
      assert Keyword.has_key?(exports, :step_failed)
      assert Keyword.has_key?(exports, :run_started)
      assert Keyword.has_key?(exports, :run_finished)
    end
  end
end
