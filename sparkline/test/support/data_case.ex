defmodule Sparkline.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  For vision tests, we primarily use mocks instead of database access.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import Sparkline.DataCase
      import Mox

      # Setup mocks by default
      setup :verify_on_exit!
    end
  end

  setup _tags do
    # For vision tests, we don't need database access
    # Using mocks instead
    :ok
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
