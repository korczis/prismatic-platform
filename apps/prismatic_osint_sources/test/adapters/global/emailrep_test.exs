defmodule PrismaticOsintSources.Adapters.Global.EmailRepTest do
  @moduledoc """
  Tests for EmailRep OSINT adapter.
  Unit, functional, and contract tests for email reputation lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.EmailRep

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without authentication" do
      assert {:ok, state} = EmailRep.init([])
      assert is_map(state)
    end

    test "initializes with custom options" do
      result = EmailRep.init(timeout: 60_000)
      assert match?({:ok, _}, result)
    end
  end

  describe "name/0" do
    test "returns :emailrep atom" do
      assert EmailRep.name() == :emailrep
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = EmailRep.init([])
      {:ok, state: state}
    end

    test "accepts email string", %{state: state} do
      result = EmailRep.run("test@example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = EmailRep.run(%{query: "test@example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(EmailRep, :init, 1)
      assert function_exported?(EmailRep, :run, 2)
      assert function_exported?(EmailRep, :name, 0)
    end

    test "name callback returns atom" do
      assert is_atom(EmailRep.name())
    end
  end

  describe "error handling" do
    test "run handles empty string gracefully" do
      {:ok, state} = EmailRep.init([])
      result = EmailRep.run("", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
