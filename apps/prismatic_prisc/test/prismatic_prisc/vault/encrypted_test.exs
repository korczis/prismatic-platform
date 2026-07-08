defmodule PrismaticPrisc.Vault.EncryptedTest do
  @moduledoc """
  Smoke tests for the encrypted Ecto types under PrismaticPrisc.Vault.Encrypted.

  Validates that the three nested types (`Binary`, `Map`, `String`) are
  defined as modules and expose the Ecto.Type behaviour callbacks injected
  by `Cloak.Ecto.{Binary,Map}`.
  """

  use ExUnit.Case, async: true

  alias PrismaticPrisc.Vault.Encrypted

  describe "type modules" do
    test "Binary, Map, and String are defined" do
      assert Code.ensure_loaded?(Encrypted.Binary)
      assert Code.ensure_loaded?(Encrypted.Map)
      assert Code.ensure_loaded?(Encrypted.String)
    end

    test "each type exposes Ecto.Type callbacks injected by Cloak" do
      for mod <- [Encrypted.Binary, Encrypted.Map, Encrypted.String] do
        assert function_exported?(mod, :type, 0), "#{inspect(mod)}.type/0 missing"
        assert function_exported?(mod, :cast, 1), "#{inspect(mod)}.cast/1 missing"
        assert function_exported?(mod, :dump, 1), "#{inspect(mod)}.dump/1 missing"
        assert function_exported?(mod, :load, 1), "#{inspect(mod)}.load/1 missing"
      end
    end
  end
end
