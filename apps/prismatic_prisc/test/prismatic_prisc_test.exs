defmodule PrismaticPriscTest do
  @moduledoc """
  Basic module tests for PrismaticPrisc.
  """

  use ExUnit.Case
  # Doctests disabled - examples in module are illustrative, not runnable
  # doctest PrismaticPrisc

  describe "module existence" do
    test "main module loads" do
      assert Code.ensure_loaded?(PrismaticPrisc)
    end

    test "state machine module loads" do
      assert Code.ensure_loaded?(PrismaticPrisc.StateMachine)
    end

    test "event store module loads" do
      assert Code.ensure_loaded?(PrismaticPrisc.Audit.EventStore)
    end

    test "guardian council module loads" do
      assert Code.ensure_loaded?(PrismaticPrisc.Guardian.Council)
    end

    test "vault modules load" do
      assert Code.ensure_loaded?(PrismaticPrisc.Vault)
      assert Code.ensure_loaded?(PrismaticPrisc.Vault.SecretStorage)
      assert Code.ensure_loaded?(PrismaticPrisc.Vault.ReleaseController)
    end
  end
end
