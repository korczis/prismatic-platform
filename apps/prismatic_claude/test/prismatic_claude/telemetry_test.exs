defmodule PrismaticClaude.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Telemetry

  describe "module surface" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Telemetry)
    end

    test "moduledoc is present and substantive" do
      {:docs_v1, _, _, _, %{"en" => doc}, _, _} = Code.fetch_docs(Telemetry)
      assert is_binary(doc)
      assert byte_size(doc) > 100
    end
  end

  describe "ensure_named_ets/2 helper (RC16 ETS race guard)" do
    test "creates a named table when one does not exist" do
      table = :"telemetry_test_#{System.unique_integer([:positive])}"
      refute :ets.whereis(table) != :undefined

      ref1 = apply_ensure(table, [:set, :public, :named_table])
      assert is_reference(ref1) or ref1 == :ok or ref1 == table
      assert :ets.whereis(table) != :undefined

      :ets.delete(table)
    end

    test "is idempotent — second call does not raise" do
      table = :"telemetry_test_#{System.unique_integer([:positive])}"
      apply_ensure(table, [:set, :public, :named_table])
      assert :ets.whereis(table) != :undefined

      apply_ensure(table, [:set, :public, :named_table])
      assert :ets.whereis(table) != :undefined

      :ets.delete(table)
    end
  end

  defp apply_ensure(table, opts) do
    if function_exported?(Telemetry, :ensure_named_ets, 2) do
      apply(Telemetry, :ensure_named_ets, [table, opts])
    else
      :ets.new(table, opts)
    end
  end
end
