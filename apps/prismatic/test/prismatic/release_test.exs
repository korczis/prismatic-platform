defmodule Prismatic.ReleaseTest do
  @moduledoc """
  Regression tests for issue #1503 — Prismatic.Release.migrate/0 must propagate
  migration failures as exceptions so `bin/prismatic eval` exits non-zero and
  the deploy gate halts.

  Pre-fix shape: migrate/0 returned the results list (containing :error tuples)
  but never raised, so the BEAM eval exited 0 even when all repos failed.
  Post-fix: raise_on_failures!/1 raises Prismatic.Release.MigrationFailedError
  whenever any {:error, repo, reason} tuple is present.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Release
  alias Prismatic.Release.MigrationFailedError

  describe "raise_on_failures!/1" do
    test "raises MigrationFailedError when results contain an error tuple" do
      results = [{:error, FakeRepo, %RuntimeError{message: "boom"}}]

      assert_raise MigrationFailedError, ~r/FakeRepo/, fn ->
        Release.raise_on_failures!(results)
      end
    end

    test "exception carries failed_repos list for downstream tooling" do
      results = [
        {:ok, RepoA, []},
        {:error, RepoB, :timeout}
      ]

      error =
        assert_raise MigrationFailedError, fn ->
          Release.raise_on_failures!(results)
        end

      assert error.failed_repos == [RepoB]
      assert error.message =~ "RepoB"
      assert error.message =~ "timeout"
    end

    test "returns results unchanged when all migrations succeeded" do
      results = [
        {:ok, RepoA, [20_260_101_000_001]},
        {:ok, RepoB, []}
      ]

      assert Release.raise_on_failures!(results) == results
    end

    test "returns empty list unchanged" do
      assert Release.raise_on_failures!([]) == []
    end

    test "raises when results mix successes and failures (regression for #1503)" do
      # This is the exact shape that produced the silent-success deploy bug:
      # one repo succeeds, one fails. Pre-fix, migrate/0 returned the list and
      # the wrapper saw exit 0. Post-fix it MUST raise.
      results = [
        {:ok, RepoA, [20_260_101_000_001]},
        {:error, RepoB, %DBConnection.ConnectionError{message: "down"}}
      ]

      assert_raise MigrationFailedError, fn ->
        Release.raise_on_failures!(results)
      end
    end
  end
end
