defmodule PrismaticWeb.AccountsFixtures do
  @moduledoc """
  Test fixtures for Accounts context.

  Provides helper functions for creating test users with various configurations.
  """

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User

  @doc """
  Creates a user with default or custom attributes.

  ## Options

    * `:email` - Custom email (default: random unique email)
    * `:password` - Custom password (default: "ValidPassword123!")
    * `:confirmed_at` - Confirmation timestamp (default: now)

  ## Examples

      iex> user_fixture()
      %User{email: "user1@example.com"}

      iex> user_fixture(%{email: "custom@example.com", password: "MyPassword456!"})
      %User{email: "custom@example.com"}

  """
  def user_fixture(attrs \\ %{}) do
    email = Map.get(attrs, :email, unique_user_email())
    password = Map.get(attrs, :password, "ValidPassword123!")

    user_attrs =
      Map.merge(
        %{
          email: email,
          password: password
        },
        attrs
      )

    {:ok, user} = Accounts.register_user(user_attrs)

    # Confirm user if not explicitly set to unconfirmed
    if Map.has_key?(attrs, :confirmed_at) do
      user
    else
      user
      |> User.confirm_changeset()
      |> PrismaticWeb.Repo.update!()
    end
  end

  # NOTE: The following fixtures are disabled until Accounts.lock_account/2
  # and Accounts.record_failed_login/1 are implemented.
  #
  # @doc """
  # Creates a locked user.
  #
  # ## Options
  #
  #   * `:duration_minutes` - Lockout duration (default: 60)
  #   * Other options are passed to `user_fixture/1`
  #
  # ## Examples
  #
  #     iex> locked_user_fixture()
  #     %User{locked_at: ~U[...]}
  #
  #     iex> locked_user_fixture(%{email: "locked@example.com", duration_minutes: 120})
  #     %User{email: "locked@example.com", locked_at: ~U[...]}
  #
  # """
  # def locked_user_fixture(attrs \\ %{}) do
  #   duration_minutes = Map.get(attrs, :duration_minutes, 60)
  #   user_attrs = Map.delete(attrs, :duration_minutes)
  #
  #   user = user_fixture(user_attrs)
  #   {:ok, locked_user} = Accounts.lock_account(user, duration_minutes)
  #   locked_user
  # end
  #
  # @doc """
  # Creates a user with failed login attempts.
  #
  # ## Options
  #
  #   * `:attempts` - Number of failed attempts (default: 3)
  #   * Other options are passed to `user_fixture/1`
  #
  # ## Examples
  #
  #     iex> user_with_failed_attempts_fixture()
  #     %User{failed_login_attempts: 3}
  #
  #     iex> user_with_failed_attempts_fixture(%{attempts: 4})
  #     %User{failed_login_attempts: 4}
  #
  # """
  # def user_with_failed_attempts_fixture(attrs \\ %{}) do
  #   attempts = Map.get(attrs, :attempts, 3)
  #   user_attrs = Map.delete(attrs, :attempts)
  #
  #   user = user_fixture(user_attrs)
  #
  #   # Record failed attempts
  #   final_user =
  #     Enum.reduce(1..attempts, user, fn _, acc ->
  #       {:ok, updated} = Accounts.record_failed_login(acc)
  #       updated
  #     end)
  #
  #   final_user
  # end

  @doc """
  Generates a unique user email.

  ## Examples

      iex> unique_user_email()
      "user42@example.com"

  """
  def unique_user_email do
    "user#{System.unique_integer([:positive])}@example.com"
  end

  @doc """
  Generates valid user password.

  ## Examples

      iex> valid_user_password()
      "ValidPassword123!"

  """
  def valid_user_password, do: "ValidPassword123!"

  @doc """
  Generates invalid user password (too short).

  ## Examples

      iex> invalid_user_password()
      "short"

  """
  def invalid_user_password, do: "short"

  @doc """
  Generates valid user attributes for registration.

  ## Examples

      iex> valid_user_attributes()
      %{email: "user@example.com", password: "ValidPassword123!"}

  """
  def valid_user_attributes(attrs \\ %{}) do
    Enum.into(attrs, %{
      email: unique_user_email(),
      password: valid_user_password()
    })
  end

  @doc """
  Extracts user token from email notification.

  ## Examples

      iex> extract_user_token(email_body)
      "abc123token"

  """
  def extract_user_token(text) do
    [_, token | _] = String.split(text, "token=")
    [token | _] = String.split(token, "\"")
    token
  end
end
