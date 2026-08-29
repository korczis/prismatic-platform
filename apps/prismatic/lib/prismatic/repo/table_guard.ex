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
  # A missing table surfaces as Postgrex error 42P01 (:undefined_table). That is the
  # expected fresh-database case, not a failure, so it is matched explicitly — any
  # other Postgrex error is re-raised rather than swallowed, because a count we could
  # not take is not evidence that the table is empty.
  defp count_rows(repo, table) do
    {:ok, repo.aggregate(table, :count)}
  rescue
    error in Postgrex.Error ->
      case error do
        %Postgrex.Error{postgres: %{code: :undefined_table}} -> :table_absent
        _ -> reraise(error, __STACKTRACE__)
      end
  end
end
