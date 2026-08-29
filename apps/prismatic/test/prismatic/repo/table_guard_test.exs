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

    # REGRESSION: guarding several absent tables in one transaction used to die on
    # the second one.
    #
    # The absent-table branch was reached by letting `SELECT count(*)` fail with
    # 42P01 and rescuing it. That rescue returned :table_absent correctly, but the
    # failed statement had already aborted the surrounding transaction, so the next
    # count raised 25P02 (in_failed_sql_transaction) — not :undefined_table, hence
    # re-raised. Migrations run in a transaction and
    # 20260828120000_drop_ai_drift_schema guards eight tables in a row, so on any
    # fresh database (every test database included) it failed at
    # `SELECT count(*) FROM "ai_drift_decisions"` and took the whole migration run
    # with it. A single-absent-table test could not see this.
    test "allows several absent tables in a row within one transaction" do
      for name <- ~w[
            table_guard_absent_one
            table_guard_absent_two
            table_guard_absent_three
          ] do
        assert :ok = TableGuard.refuse_if_populated!(Repo, name)
      end

      # The transaction must still be usable afterwards — that is the property the
      # migration depends on and the one that was actually broken.
      assert %{rows: [[1]]} = Repo.query!("SELECT 1")
    end

    # The same sequence the retired-schema migration performs: absent tables first,
    # then a real query. Uses the migration's own table list.
    test "survives the full ai_drift table list on a database that never had it" do
      for name <- [
            :ai_drift_audit_logs,
            :ai_drift_decisions,
            :ai_drift_calibrations,
            :ai_drift_monitoring,
            :ai_drift_deployments,
            :ai_drift_golden_cases,
            :ai_drift_policy_versions,
            :ai_drift_policies
          ] do
        assert :ok = TableGuard.refuse_if_populated!(Repo, name)
      end

      assert :ok = TableGuard.refuse_if_populated!(Repo, @empty)
    end

    # REGRESSION, and the reason this test exists rather than an argument in a
    # comment: to_regclass/1 parses its argument as SQL parses an identifier, so an
    # unquoted-looking string is case-folded. to_regclass('MixedCaseProbe') is NULL
    # even when "MixedCaseProbe" exists, while repo.aggregate/2 goes through Ecto,
    # which quotes the source and stays case-sensitive. The two disagreed: a
    # mixed-case table read as ABSENT, so refuse_if_populated!/2 returned :ok for a
    # table holding rows and the migration would have dropped it. quote_ident/1 in
    # the existence query is what makes the two agree.
    test "existence check and row count agree on a mixed-case table name" do
      Repo.query!(~s|CREATE TABLE "TableGuardMixedCase" (id serial primary key)|)

      assert :ok = TableGuard.refuse_if_populated!(Repo, "TableGuardMixedCase")

      Repo.query!(~s|INSERT INTO "TableGuardMixedCase" DEFAULT VALUES|)

      assert_raise Ecto.MigrationError, ~r/TableGuardMixedCase/, fn ->
        TableGuard.refuse_if_populated!(Repo, "TableGuardMixedCase")
      end

      # The lowercase spelling is a different relation and must read as absent,
      # not silently resolve to the mixed-case one.
      assert :ok = TableGuard.refuse_if_populated!(Repo, "tableguardmixedcase")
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
