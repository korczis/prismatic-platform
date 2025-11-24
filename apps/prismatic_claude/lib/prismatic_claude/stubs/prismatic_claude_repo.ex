# Stub module for PrismaticClaude.Repo to resolve compilation warnings

defmodule PrismaticClaude.Repo do
  @moduledoc """
  Stub implementation for PrismaticClaude.Repo.

  This module exists solely to resolve compilation warnings.
  All functions return empty results or `:not_implemented` errors.
  """

  @compile {:autoload, false}

  def all(_queryable, _opts \\ []) do
    []
  end

  def one(_queryable, _opts \\ []) do
    nil
  end

  def get(_queryable, _id, _opts \\ []) do
    nil
  end

  def insert(_struct_or_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def update(_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def delete(_struct_or_changeset, _opts \\ []) do
    {:error, :not_implemented}
  end

  def aggregate(_queryable, _aggregate, _opts \\ []) do
    nil
  end
end
