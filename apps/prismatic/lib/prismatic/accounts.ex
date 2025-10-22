defmodule Prismatic.Accounts do
  @moduledoc """
  User accounts and authentication context.
  """

  @doc """
  Authenticate a user with email and password.

  For development, accepts:
  - investigator@prismatic.com / investigator@prismatic.com

  Returns {:ok, user} or {:error, :invalid_credentials}
  """
  def authenticate_user(email, password) do
    # Development credentials
    # TODO: Replace with real database authentication in production
    case {email, password} do
      {"investigator@prismatic.com", "investigator@prismatic.com"} ->
        {:ok,
         %{
           id: "550e8400-e29b-41d4-a716-446655440000",
           email: "investigator@prismatic.com",
           name: "Investigator",
           role: "admin"
         }}

      {"admin@prismatic.com", "admin"} ->
        {:ok,
         %{
           id: "550e8400-e29b-41d4-a716-446655440001",
           email: "admin@prismatic.com",
           name: "Admin User",
           role: "admin"
         }}

      {"user@prismatic.com", "user"} ->
        {:ok,
         %{
           id: "550e8400-e29b-41d4-a716-446655440002",
           email: "user@prismatic.com",
           name: "Regular User",
           role: "user"
         }}

      _ ->
        # Simulate database lookup delay
        Process.sleep(100)
        {:error, :invalid_credentials}
    end
  end

  @doc """
  Get user by ID.
  """
  def get_user(id) do
    # Mock implementation
    # TODO: Replace with real database lookup
    case id do
      "550e8400-e29b-41d4-a716-446655440000" ->
        {:ok,
         %{
           id: id,
           email: "investigator@prismatic.com",
           name: "Investigator",
           role: "admin"
         }}

      _ ->
        {:error, :not_found}
    end
  end
end
