defmodule Prismatic.Repo.TableGuardTest do
  @moduledoc """
  Regression tests for the guard that stops a migration from dropping a populated table.

  The `20260828120000_drop_ai_drift_schema` migration originally dropped eight tables
  unconditionally, on the strength of a row count measured once in one developer
  database. The same migration runs against staging and production, and the drop is
  irreversible — the schema was removed from the source tree in the same commit.

  Without `refuse_if_populated!/2` the populated case below silently proceeds to the
  drop and the rows are gone; with it the migration aborts and the data survives.
  """

  use Prismatic.DataCase, async: false

  @moduletag :unit

  alias Prismatic.Repo.TableGuard

  # Real tables, created and dropped inside the test's sandboxed transaction.
  # PostgreSQL runs DDL transactionally, so nothing survives the test.
  @populated "table_guard_populated_test"
  @empty "table_guard_empty_test"

  setup do
    Repo.query!("CREATE TABLE #{@populated} (id serial primary key, note text)")
    Repo.query!("CREATE TABLE #{@empty} (id serial primary key)")
    Repo.query!("INSERT INTO #{@populated} (note) VALUES ('must not be destroyed')")

    :ok
  end

  describe "refuse_if_populated!/2" do
    test "raises rather than allow a populated table to be dropped" do
      assert_raise Ecto.MigrationError, ~r/Refusing to drop #{@populated}/, fn ->
        TableGuard.refuse_if_populated!(Repo, @populated)
      end
    end

    test "reports the row count so the operator knows what is at stake" do
      Repo.query!("INSERT INTO #{@populated} (note) VALUES ('second row')")

      error =
        assert_raise Ecto.MigrationError, fn ->
          TableGuard.refuse_if_populated!(Repo, @populated)
        end

      assert error.message =~ "it holds 2 row(s)"
    end

    test "tells the operator what to do instead of just failing" do
      error =
        assert_raise Ecto.MigrationError, fn ->
          TableGuard.refuse_if_populated!(Repo, @populated)
        end

      assert error.message =~ "Export or archive #{@populated} first"
    end

    test "leaves the rows in place when it refuses" do
      assert_raise Ecto.MigrationError, fn ->
        TableGuard.refuse_if_populated!(Repo, @populated)
      end

      assert %{rows: [[1]]} = Repo.query!("SELECT COUNT(*) FROM #{@populated}")
    end

    test "allows an empty table through" do
      assert :ok = TableGuard.refuse_if_populated!(Repo, @empty)
    end

    test "allows a table that does not exist, the fresh-database case" do
      assert :ok = TableGuard.refuse_if_populated!(Repo, "table_guard_never_created")
    end

    test "accepts an atom name, as migrations pass it" do
      assert :ok = TableGuard.refuse_if_populated!(Repo, :table_guard_empty_test)

      assert_raise Ecto.MigrationError, fn ->
        TableGuard.refuse_if_populated!(Repo, :table_guard_populated_test)
      end
    end

    test "becomes permissive only once the rows are actually gone" do
      assert_raise Ecto.MigrationError, fn ->
        TableGuard.refuse_if_populated!(Repo, @populated)
      end

      Repo.query!("DELETE FROM #{@populated}")

      assert :ok = TableGuard.refuse_if_populated!(Repo, @populated)
    end
  end
end
