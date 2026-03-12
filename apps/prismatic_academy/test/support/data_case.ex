defmodule PrismaticAcademy.DataCase do
  @moduledoc """
  This module defines the test case to be used by tests that require
  setting up a connection to the database or other data stores.

  Such tests rely on `ExUnit.Case` and set up a sandbox for database
  isolation. This ensures tests don't interfere with each other.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import PrismaticAcademy.DataCase
    end
  end

  setup _tags do
    :ok
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.
  """
  def errors_on(changeset) do
    Enum.map(changeset.errors, fn {key, {message, opts}} ->
      {key, String.replace(message, "%{count}", to_string(opts[:count]))}
    end)
    |> Enum.into(%{})
  end
end
