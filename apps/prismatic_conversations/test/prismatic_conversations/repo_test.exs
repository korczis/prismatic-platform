defmodule PrismaticConversations.RepoTest do
  @moduledoc """
  Structural tests for `PrismaticConversations.Repo`.

  Mirrors `PrismaticDd.RepoTest`: this file satisfies TACH test-file
  existence and guards the public API surface against accidental
  removal/rename. Full DB-backed behavior is exercised indirectly by
  every schema/changeset test in this app, which run against real
  PostgreSQL via `Prismatic.Repo`.
  """

  use ExUnit.Case, async: true

  alias PrismaticConversations.Repo

  setup_all do
    Code.ensure_loaded!(Repo)
    :ok
  end

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Repo)
    end

    test "repo/0 returns configured or default Ecto repo" do
      mod = Repo.repo()
      assert is_atom(mod)
      assert mod != nil
    end

    test "repo/0 defaults to Prismatic.Repo when unconfigured" do
      assert Repo.repo() == Prismatic.Repo
    end
  end
end
