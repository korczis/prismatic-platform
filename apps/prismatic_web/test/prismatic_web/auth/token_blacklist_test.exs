defmodule PrismaticWeb.Auth.TokenBlacklistTest do
  @moduledoc """
  Revocation, lookup, counting and clearing of the application's token
  blacklist (the supervised singleton; this module is synchronous).
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Auth.TokenBlacklist

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Auth.TokenBlacklist

  defp token, do: "test-token-#{System.unique_integer([:positive])}"
  defp in_one_hour, do: DateTime.add(DateTime.utc_now(), 3_600, :second)

  describe "a running blacklist" do
    setup do
      case Process.whereis(TokenBlacklist) do
        nil -> start_supervised!(TokenBlacklist)
        _running -> :ok
      end

      :ok
    end

    test "revoke_token/2 makes blacklisted?/1 true for that token only" do
      revoked = token()

      assert :ok = TokenBlacklist.revoke_token(revoked, in_one_hour())

      assert TokenBlacklist.blacklisted?(revoked)
      refute TokenBlacklist.blacklisted?(token())
    end

    test "count/0 is an integer that grows with revocations" do
      before = TokenBlacklist.count()
      assert is_integer(before)

      :ok = TokenBlacklist.revoke_token(token(), in_one_hour())

      assert TokenBlacklist.count() >= before + 1
    end

    test "clear_all/0 forgets every revocation" do
      revoked = token()
      :ok = TokenBlacklist.revoke_token(revoked, in_one_hour())

      assert :ok = TokenBlacklist.clear_all()

      refute TokenBlacklist.blacklisted?(revoked)
      assert TokenBlacklist.count() == 0
    end
  end

  describe "a stopped blacklist" do
    setup do
      # REGRESSION (#2110): count/0 was `:ets.info(@table_name, :size) || 0`; with
      # the blacklist down its table is gone, :ets.info/2 answers :undefined and
      # `||` keeps it. The application supervises the blacklist; take it down
      # with terminate_child/2 (no restart) and bring it back afterwards.
      if supervised_blacklist_running?() do
        :ok = Supervisor.terminate_child(PrismaticWeb.Supervisor, TokenBlacklist)

        on_exit(fn ->
          case Supervisor.restart_child(PrismaticWeb.Supervisor, TokenBlacklist) do
            {:ok, _pid} -> :ok
            {:ok, _pid, _info} -> :ok
            {:error, :running} -> :ok
            other -> flunk("could not restart TokenBlacklist: #{inspect(other)}")
          end
        end)
      end

      assert Process.whereis(TokenBlacklist) == nil
      assert :ets.whereis(:token_blacklist) == :undefined
      :ok
    end

    test "count/0 is nil, never :undefined" do
      assert TokenBlacklist.count() == nil
    end
  end

  defp supervised_blacklist_running? do
    case Process.whereis(PrismaticWeb.Supervisor) do
      nil ->
        false

      sup ->
        Enum.any?(Supervisor.which_children(sup), fn {id, pid, _type, _modules} ->
          id == TokenBlacklist and is_pid(pid)
        end)
    end
  end
end
