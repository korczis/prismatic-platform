defmodule PrismaticWeb.Accounts do
  @moduledoc """
  The Accounts context.
  """

  import Ecto.Query, warn: false
  alias PrismaticWeb.Repo

  alias PrismaticWeb.Accounts.User

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      {:ok, %User{}}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      {:error, :invalid_credentials}

  """
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email)
    if user && user.hashed_password == password do  # Stub: plain password
      {:ok, user}
    else
      {:error, :invalid_credentials}
    end
  end
end
