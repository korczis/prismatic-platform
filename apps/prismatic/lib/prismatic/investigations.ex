defmodule Prismatic.Investigations do
  @moduledoc """
  Context module for managing OSINT investigations.

  Provides functions for creating, updating, and retrieving investigation data.
  """

  alias Prismatic.Investigations.Investigation
  alias Prismatic.Repo

  @doc """
  Get an investigation by ID.

  ## Examples

      iex> Prismatic.Investigations.get_investigation(123)
      {:ok, %Investigation{}}

      iex> Prismatic.Investigations.get_investigation(999)
      {:error, :not_found}
  """
  def get_investigation(id) when is_integer(id) do
    case Repo.get(Investigation, id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  def get_investigation(_), do: {:error, :invalid_id}

  @doc """
  List all investigations.

  ## Examples

      iex> Prismatic.Investigations.list_investigations()
      [%Investigation{}, ...]
  """
  def list_investigations do
    Repo.all(Investigation)
  end

  @doc """
  Create a new investigation.

  ## Examples

      iex> Prismatic.Investigations.create_investigation(%{title: "Test", description: "Test investigation"})
      {:ok, %Investigation{}}
  """
  def create_investigation(attrs \\ %{}) do
    %Investigation{}
    |> Investigation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Update an investigation.

  ## Examples

      iex> Prismatic.Investigations.update_investigation(investigation, %{status: :completed})
      {:ok, %Investigation{}}
  """
  def update_investigation(%Investigation{} = investigation, attrs) do
    investigation
    |> Investigation.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Delete an investigation.

  ## Examples

      iex> Prismatic.Investigations.delete_investigation(investigation)
      {:ok, %Investigation{}}
  """
  def delete_investigation(%Investigation{} = investigation) do
    Repo.delete(investigation)
  end
end
