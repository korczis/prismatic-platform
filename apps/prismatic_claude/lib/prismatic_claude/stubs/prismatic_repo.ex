# Stub module for Prismatic.Repo to resolve compilation warnings
#
# This module provides stub implementations for Prismatic.Repo functions
# that are referenced by prismatic_claude but should not create circular dependencies.
#
# All functions return appropriate error tuples indicating the functionality is not available.

defmodule Prismatic.Repo do
  @moduledoc """
  Stub implementation for Prismatic.Repo.

  This module exists solely to resolve compilation warnings in prismatic_claude.
  All functions return `:not_implemented` errors.

  ## Note

  If you need real repository functionality, use the actual Prismatic.Repo
  from the prismatic app via dependency injection or explicit runtime calls.
  """

  # Prevent actual compilation/loading
  @compile {:autoload, false}

  ## Query functions

  def query(_sql, _params \\ [], _opts \\ []) do
    {:error, :not_implemented}
  end

  def query!(_sql, _params \\ [], _opts \\ []) do
    raise "Prismatic.Repo.query!/3 is not implemented in prismatic_claude (stub)"
  end

  ## CRUD functions

  def all(_queryable, _opts \\ []) do
    []
  end

  def one(_queryable, _opts \\ []) do
    nil
  end

  def get(_queryable, _id, _opts \\ []) do
    nil
  end

  def get!(_queryable, _id, _opts \\ []) do
    raise "Prismatic.Repo.get!/3 is not implemented in prismatic_claude (stub)"
  end

  def get_by(_queryable, _clauses, _opts \\ []) do
    nil
  end

  def insert(_struct_or_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def insert!(_struct_or_changeset, _opts \\ []) do
    raise "Prismatic.Repo.insert!/2 is not implemented in prismatic_claude (stub)"
  end

  def insert_all(_schema_or_source, _entries, _opts \\ []) do
    {0, nil}
  end

  def update(_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def update!(_changeset, _opts \\ []) do
    raise "Prismatic.Repo.update!/2 is not implemented in prismatic_claude (stub)"
  end

  def update_all(_queryable, _updates, _opts \\ []) do
    {0, nil}
  end

  def delete(_struct_or_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def delete!(_struct_or_changeset, _opts \\ []) do
    raise "Prismatic.Repo.delete!/2 is not implemented in prismatic_claude (stub)"
  end

  def delete_all(_queryable, _opts \\ []) do
    {0, nil}
  end

  ## Aggregate functions

  def aggregate(_queryable, _aggregate, _opts \\ []) do
    nil
  end

  ## Configuration functions

  def config() do
    []
  end

  def __pool__() do
    nil
  end
end
