defmodule PrismaticStorageCore.Traits do
  @moduledoc """
  Core traits for storage adapters.

  This module provides a convenient way to access all trait modules
  in the PrismaticStorageCore.Traits namespace. Each trait is defined
  in its own module following Elixir best practices.

  ## Available Traits

  - `Storable` - Basic storage operations (get, put, delete)
  - `Identifiable` - Key identification and validation
  - `Queryable` - Query interface for complex data retrieval
  - `Streamable` - Streaming operations for large datasets
  - `Transactional` - Transaction support for ACID operations
  - `Observable` - Event observation for monitoring

  ## Usage

      alias PrismaticStorageCore.Traits.{Storable, Identifiable}

      defmodule MyAdapter do
        @behaviour Storable
        @behaviour Identifiable

        # Implementation...
      end

  ## Examples

      iex> traits = PrismaticStorageCore.Traits.all()
      iex> length(traits)
      7
      iex> PrismaticStorageCore.Traits.Storable in traits
      true

  """

  alias PrismaticStorageCore.Traits.{
    Exportable,
    Identifiable,
    Observable,
    Queryable,
    Storable,
    Streamable,
    Transactional
  }

  @doc """
  Returns a list of all available traits.

  ## Examples

      iex> PrismaticStorageCore.Traits.all()
      [
        PrismaticStorageCore.Traits.Storable,
        PrismaticStorageCore.Traits.Identifiable,
        PrismaticStorageCore.Traits.Queryable,
        PrismaticStorageCore.Traits.Streamable,
        PrismaticStorageCore.Traits.Transactional,
        PrismaticStorageCore.Traits.Observable,
        PrismaticStorageCore.Traits.Exportable
      ]

  """
  @spec all() :: [module()]
  def all do
    [
      Storable,
      Identifiable,
      Queryable,
      Streamable,
      Transactional,
      Observable,
      Exportable
    ]
  end

  @doc """
  Returns basic traits that most adapters should implement.

  ## Examples

      iex> PrismaticStorageCore.Traits.basic()
      [
        PrismaticStorageCore.Traits.Storable,
        PrismaticStorageCore.Traits.Identifiable
      ]

  """
  @spec basic() :: [module()]
  def basic do
    [Storable, Identifiable]
  end

  @doc """
  Returns advanced traits for specialized functionality.

  ## Examples

      iex> PrismaticStorageCore.Traits.advanced()
      [
        PrismaticStorageCore.Traits.Queryable,
        PrismaticStorageCore.Traits.Streamable,
        PrismaticStorageCore.Traits.Transactional,
        PrismaticStorageCore.Traits.Observable,
        PrismaticStorageCore.Traits.Exportable
      ]

  """
  @spec advanced() :: [module()]
  def advanced do
    [Queryable, Streamable, Transactional, Observable, Exportable]
  end

  @doc """
  Returns data portability traits for export/import operations.

  ## Examples

      iex> PrismaticStorageCore.Traits.portability()
      [
        PrismaticStorageCore.Traits.Streamable,
        PrismaticStorageCore.Traits.Exportable
      ]

  """
  @spec portability() :: [module()]
  def portability do
    [Streamable, Exportable]
  end
end
