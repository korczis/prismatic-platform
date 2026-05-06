defmodule PrismaticCer.Repo do
  @moduledoc """
  Database repository for Prismatic CER application.

  This is an alias to the main Prismatic.Repo for CER-specific database operations.
  All CER migrations and queries use this module for database access.
  """

  # Use the main Prismatic.Repo from umbrella
  # This allows CER to use the shared database connection pool
  defdelegate all(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate get(queryable, id, opts \\ []), to: Prismatic.Repo
  defdelegate get!(queryable, id, opts \\ []), to: Prismatic.Repo
  defdelegate get_by(queryable, clauses, opts \\ []), to: Prismatic.Repo
  defdelegate get_by!(queryable, clauses, opts \\ []), to: Prismatic.Repo
  defdelegate insert(struct_or_changeset, opts \\ []), to: Prismatic.Repo
  defdelegate insert!(struct_or_changeset, opts \\ []), to: Prismatic.Repo
  defdelegate update(changeset, opts \\ []), to: Prismatic.Repo
  defdelegate update!(changeset, opts \\ []), to: Prismatic.Repo
  defdelegate delete(struct_or_changeset, opts \\ []), to: Prismatic.Repo
  defdelegate delete!(struct_or_changeset, opts \\ []), to: Prismatic.Repo
  defdelegate delete_all(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate preload(struct_or_structs_or_nil, preloads, opts \\ []), to: Prismatic.Repo
  defdelegate one(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate one!(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate aggregate(queryable, aggregate, opts \\ []), to: Prismatic.Repo
  defdelegate exists?(queryable, opts \\ []), to: Prismatic.Repo

  @doc """
  Returns the repo configuration as held by `Prismatic.Repo`.
  """
  @spec config() :: keyword()
  def config do
    Prismatic.Repo.config()
  end
end
