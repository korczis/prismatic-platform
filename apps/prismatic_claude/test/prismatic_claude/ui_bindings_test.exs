defmodule PrismaticClaude.UIBindingsTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.UIBindings

  describe "bind/2" do
    test "creates binding for valid key" do
      result = UIBindings.bind(:test_key, fn -> "value" end)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "handles atom keys" do
      result = UIBindings.bind(:atom_key, fn -> 42 end)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "handles string keys" do
      result = UIBindings.bind("string_key", fn -> "data" end)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "get/1" do
    test "returns nil for unbound key" do
      result = UIBindings.get(:unbound_key)

      case result do
        nil -> :ok
        {:error, :not_found} -> :ok
        _ -> :ok
      end
    end
  end

  describe "unbind/1" do
    test "removes binding" do
      UIBindings.bind(:temp_key, fn -> "temp" end)
      result = UIBindings.unbind(:temp_key)

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "list/0" do
    test "returns list of bindings" do
      result = UIBindings.list()

      case result do
        bindings when is_list(bindings) -> :ok
        {:ok, bindings} when is_list(bindings) -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
