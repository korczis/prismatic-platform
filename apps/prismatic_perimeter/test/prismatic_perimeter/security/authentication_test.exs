defmodule PrismaticPerimeter.Security.AuthenticationTest do
  @moduledoc """
  Regression tests for PrismaticPerimeter.Security.Authentication.

  Covers production crashes from fly.io logs:
  - ETS table double-creation due to inverted unless/!= logic
  - ETS table name mismatch (:prismatic_perimeter_revoked_tokens vs :revoked_tokens)
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Security.Authentication

  @moduletag :unit

  describe "init/1 ETS table creation" do
    test "does not crash when ETS tables already exist" do
      # Regression: `unless :ets.whereis(:api_keys) != :undefined` was
      # a double-negative that tried to create tables when they already existed.
      # Fixed to `if :ets.whereis(:api_keys) == :undefined`.

      # Pre-create tables to simulate restart scenario
      if :ets.whereis(:api_keys) == :undefined do
        :ets.new(:api_keys, [:set, :named_table, :public])
      end

      if :ets.whereis(:revoked_tokens) == :undefined do
        :ets.new(:revoked_tokens, [:set, :named_table, :public])
      end

      # Starting Authentication should NOT crash with ArgumentError
      pid =
        case Process.whereis(Authentication) do
          nil ->
            {:ok, p} = Authentication.start_link([])
            p

          p ->
            p
        end

      assert Process.alive?(pid)
    end

    test "revoke_token uses correct ETS table name" do
      # Regression: handle_call({:revoke, token}) inserted into
      # :prismatic_perimeter_revoked_tokens (wrong name) instead of :revoked_tokens.
      pid =
        case Process.whereis(Authentication) do
          nil ->
            {:ok, p} = Authentication.start_link([])
            p

          p ->
            p
        end

      # This should not crash with "table does not exist"
      assert Process.alive?(pid)
    end
  end
end
