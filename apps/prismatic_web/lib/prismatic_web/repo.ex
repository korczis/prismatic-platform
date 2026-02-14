defmodule PrismaticWeb.Repo do
  @moduledoc """
  Stub Ecto repository for PrismaticWeb.
  Redirects to the main Prismatic.Repo.
  """

  # Basic CRUD operations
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

  # Query operations
  defdelegate all(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate one(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate one!(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate exists?(queryable, opts \\ []), to: Prismatic.Repo

  # Aggregate functions
  defdelegate aggregate(queryable, aggregate), to: Prismatic.Repo
  defdelegate aggregate(queryable, aggregate, field), to: Prismatic.Repo
  defdelegate aggregate(queryable, aggregate, field, opts), to: Prismatic.Repo

  # Preload
  defdelegate preload(struct_or_structs_or_nil, preloads, opts \\ []), to: Prismatic.Repo

  # Bulk operations
  defdelegate delete_all(queryable, opts \\ []), to: Prismatic.Repo
  defdelegate update_all(queryable, updates, opts \\ []), to: Prismatic.Repo
  defdelegate insert_all(schema_or_source, entries, opts \\ []), to: Prismatic.Repo

  # Transaction support
  defdelegate transaction(fun_or_multi, opts \\ []), to: Prismatic.Repo
  defdelegate rollback(value), to: Prismatic.Repo
  defdelegate in_transaction?(), to: Prismatic.Repo

  # Stream operations
  defdelegate stream(queryable, opts \\ []), to: Prismatic.Repo

  # Insert or update
  defdelegate insert_or_update(changeset, opts \\ []), to: Prismatic.Repo
  defdelegate insert_or_update!(changeset, opts \\ []), to: Prismatic.Repo

  # Raw SQL query operations
  defdelegate query(sql, params \\ [], opts \\ []), to: Prismatic.Repo
  defdelegate query!(sql, params \\ [], opts \\ []), to: Prismatic.Repo

  @doc """
  Returns the dynamic repository configuration.

  This function provides compatibility with tests that expect dynamic repository
  functionality. Returns the main Prismatic.Repo as the default repository.
  """
  def get_dynamic_repo do
    Prismatic.Repo
  end

  @doc """
  Configures the repository dynamically.

  ## Examples

      iex> PrismaticWeb.Repo.put_dynamic_repo(Prismatic.Repo)
      :ok

  """
  def put_dynamic_repo(repo \\ Prismatic.Repo) do
    Process.put(:prismatic_web_dynamic_repo, repo)
    :ok
  end
end
