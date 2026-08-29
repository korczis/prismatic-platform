defmodule Prismatic.Repo.TableGuard do
  @moduledoc """
  Refuses to destroy a table that still holds data.

  Dropping a table in a migration is irreversible, and a migration that was written
  against one developer database also runs against staging and production, where the
  same table may not be empty. A row count taken once, by hand, before the migration
  was written is not evidence about the database the migration will actually run in.

  `refuse_if_populated!/2` re-checks at run time, in whatever database is being
  migrated, and raises before anything is dropped. A loud failure is recoverable; a
  silent drop is not.

      def up do
        Enum.each(@tables, &Prismatic.Repo.TableGuard.refuse_if_populated!(repo(), &1))
        Enum.each(@tables, &drop_if_exists(table(&1)))
      end

  A table that does not exist passes: that is the fresh-database case
  `drop_if_exists/1` already covers.

  The count goes through `Ecto.Query`, not `Repo.query/2` with an interpolated table
  name. Interpolating into raw SQL is banned in this repository (see
  `.claude/rules/storage-data.md`) and Ecto quotes the source identifier for us.
  """

  @doc """
  Raises `Ecto.MigrationError` if `name` holds any rows.

  Returns `:ok` when the table is empty, and also when it does not exist.
  """
  @spec refuse_if_populated!(Ecto.Repo.t(), atom() | String.t()) :: :ok
  def refuse_if_populated!(repo, name) do
    table = to_string(name)

    case count_rows(repo, table) do
      {:ok, 0} ->
        :ok

      :table_absent ->
        # Never created here, or already dropped.
        :ok

      {:ok, count} ->
        raise Ecto.MigrationError,
          message: """
          Refusing to drop #{table}: it holds #{count} row(s).

          This migration expected the table to be empty. This database is not in
          that state, so dropping it would destroy data that may not be
          recreatable — the schema may no longer exist in the source tree.

          Export or archive #{table} first, then re-run the migration.
          """
    end
  end

  # Returns {:ok, count}, or :table_absent when the relation does not exist.
  #
  # Existence is settled with `to_regclass/1` BEFORE any count is attempted, and this
  # ordering is load-bearing rather than stylistic. Migrations run inside a
  # transaction, and letting `SELECT count(*)` fail on a missing table with 42P01
  # aborts that transaction: the rescue would still return :table_absent, but every
  # subsequent statement in the same migration then fails with 25P02
  # (in_failed_sql_transaction), which is not :undefined_table and so was re-raised.
  # A migration guarding several absent tables in a row therefore died on the SECOND
  # one — on exactly the fresh databases the absent-table branch exists to support.
  # `to_regclass/1` returns NULL instead of raising, so nothing is poisoned.
  #
  # quote_ident/1 is not decoration. to_regclass/1 parses its argument the way SQL
  # parses an identifier, so an unquoted-looking string is case-folded to lowercase:
  # to_regclass('MixedCaseProbe') is NULL even when "MixedCaseProbe" exists, while
  # repo.aggregate/2 goes through Ecto, which quotes the source and so remains
  # case-sensitive. Without quote_ident the two disagreed, a mixed-case table read
  # as absent, and refuse_if_populated!/2 would have waved through a drop of a table
  # that still held rows — the exact outcome this guard exists to prevent.
  #
  # The table name is passed as a query parameter, never interpolated into SQL
  # (see `.claude/rules/storage-data.md`).
  defp count_rows(repo, table) do
    case repo.query("SELECT to_regclass(quote_ident($1))", [table]) do
      {:ok, %{rows: [[nil]]}} -> :table_absent
      {:ok, _} -> {:ok, repo.aggregate(table, :count)}
      {:error, error} -> raise error
    end
  end
end
