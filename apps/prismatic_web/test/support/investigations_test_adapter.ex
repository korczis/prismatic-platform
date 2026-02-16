defmodule PrismaticWeb.Contexts.Investigations.TestAdapter do
  @moduledoc """
  Test adapter for PrismaticWeb.Contexts.Investigations.

  This module provides a mockable interface for auto-generated tests
  that expect to use PrismaticWeb.Contexts.Investigations as a mock.
  """

  @behaviour PrismaticWeb.Contexts.InvestigationsBehavior

  use Agent

  def start_link(opts \\ []) do
    Agent.start_link(fn -> %{investigations: [], expectations: []} end,
      name: Keyword.get(opts, :name, __MODULE__)
    )
  end

  @doc """
  Lists investigations with optional filtering.
  """
  @impl true
  def list_investigations(opts \\ []) do
    case get_expectation(:list_investigations, [opts]) do
      {:ok, result} ->
        result

      :no_expectation ->
        # Default behavior for auto-generated tests
        [
          %{
            id: "inv_test_1",
            title: "Test Investigation",
            status: "active",
            type: "compliance",
            created_at: ~N[2024-01-01 00:00:00],
            verification_status: "verified"
          }
        ]
    end
  end

  @doc """
  Gets a single investigation by ID, raising if not found.
  """
  @impl true
  def get_investigation!(id) do
    case get_investigation(id) do
      {:ok, investigation} -> investigation
      {:error, :not_found} -> raise "Investigation not found: #{id}"
    end
  end

  @doc """
  Gets a single investigation by ID.
  """
  @impl true
  def get_investigation(id) do
    case get_expectation(:get_investigation, [id]) do
      {:ok, result} ->
        result

      :no_expectation ->
        {:ok,
         %{
           id: id,
           title: "Test Investigation #{id}",
           status: "active",
           type: "compliance",
           created_at: ~N[2024-01-01 00:00:00],
           verification_status: "verified"
         }}
    end
  end

  @doc """
  Creates a new investigation.
  """
  @impl true
  def create_investigation(attrs) do
    case get_expectation(:create_investigation, [attrs]) do
      {:ok, result} ->
        result

      :no_expectation ->
        id = "inv_#{System.unique_integer([:positive])}"

        investigation =
          Map.merge(
            %{
              id: id,
              status: "active",
              type: "compliance",
              created_at: ~N[2024-01-01 00:00:00],
              verification_status: "pending"
            },
            attrs
          )

        {:ok, investigation}
    end
  end

  @doc """
  Updates an existing investigation.
  """
  @impl true
  def update_investigation(investigation, attrs) do
    case get_expectation(:update_investigation, [investigation, attrs]) do
      {:ok, result} ->
        result

      :no_expectation ->
        updated = Map.merge(investigation, attrs)
        {:ok, updated}
    end
  end

  @doc """
  Deletes an investigation.
  """
  @impl true
  def delete_investigation(investigation) do
    case get_expectation(:delete_investigation, [investigation]) do
      {:ok, result} -> result
      :no_expectation -> {:ok, investigation}
    end
  end

  @doc """
  Searches investigations by query.
  """
  @impl true
  def search_investigations(query, opts \\ []) do
    case get_expectation(:search_investigations, [query, opts]) do
      {:ok, result} -> result
      :no_expectation -> []
    end
  end

  # Mock expectation system
  def expect(function_name, args, return_value) do
    Agent.update(__MODULE__, fn state ->
      expectation = {function_name, args, return_value}
      put_in(state, [:expectations], [expectation | state.expectations])
    end)
  end

  def stub(function_name, return_value) do
    expect(function_name, :any, return_value)
  end

  def clear_expectations do
    Agent.update(__MODULE__, fn state ->
      put_in(state, [:expectations], [])
    end)
  end

  # Private helper
  defp get_expectation(function_name, args) do
    expectations = Agent.get(__MODULE__, & &1.expectations)

    case Enum.find(expectations, fn {fname, fargs, _} ->
           fname == function_name and (fargs == :any or fargs == args)
         end) do
      {_, _, return_value} -> {:ok, return_value}
      nil -> :no_expectation
    end
  end
end
