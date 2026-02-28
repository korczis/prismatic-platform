defmodule PrismaticWeb.Auth.User do
  @moduledoc """
  User authentication and management for Prismatic Platform.

  This module provides user lookup, verification, and basic user management
  functions for the authentication system. It delegates to PrismaticWeb.Accounts
  for actual database operations.

  ## Usage

      # Get user by email (username is email in this system)
      {:ok, user} = Auth.User.get_by_username("user@example.com")

      # Verify password
      if Auth.User.verify_password(user, "password123") do
        # Authentication successful
      end

      # Get user by ID
      {:ok, user} = Auth.User.get_by_id("550e8400-e29b-41d4-a716-446655440000")
  """

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User, as: AccountsUser

  require Logger

  @type t :: AccountsUser.t()

  @doc """
  Gets a user by username (email).

  In this system, username is the user's email address.

  ## Examples

      iex> Auth.User.get_by_username("user@example.com")
      {:ok, %User{email: "user@example.com"}}

      iex> Auth.User.get_by_username("nonexistent@example.com")
      {:error, :not_found}
  """
  @spec get_by_username(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_by_username(email) when is_binary(email) do
    Logger.debug("Auth.User.get_by_username/1 called", email: email)

    # NOTE: Accounts.get_user_by_email is a stub that always returns nil
    # Once real implementation is added, revert to proper pattern matching
    case Accounts.get_user_by_email(email) do
      nil -> {:error, :not_found}
      user -> {:ok, user}
    end
  end

  @doc """
  Verifies a password against a user's hashed password.

  Uses Bcrypt for secure password verification with constant-time comparison
  to prevent timing attacks.

  ## Examples

      iex> user = %User{hashed_password: "$2b$12$..."}
      iex> Auth.User.verify_password(user, "correct_password")
      true

      iex> Auth.User.verify_password(user, "wrong_password")
      false
  """
  @spec verify_password(t(), String.t()) :: boolean()
  def verify_password(%AccountsUser{} = user, password) when is_binary(password) do
    Logger.debug("Auth.User.verify_password/2 called")
    AccountsUser.valid_password?(user, password)
  end

  @doc """
  Gets a user by their ID.

  ## Examples

      iex> Auth.User.get_by_id("550e8400-e29b-41d4-a716-446655440000")
      {:ok, %User{id: "550e8400-e29b-41d4-a716-446655440000"}}

      iex> Auth.User.get_by_id("00000000-0000-0000-0000-000000000000")
      {:error, :not_found}
  """
  @spec get_by_id(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_by_id(user_id) when is_binary(user_id) do
    Logger.debug("Auth.User.get_by_id/1 called", user_id: user_id)

    try do
      user = Accounts.get_user!(user_id)
      {:ok, user}
    rescue
      Ecto.NoResultsError ->
        {:error, :not_found}

      Ecto.Query.CastError ->
        # Invalid UUID format
        {:error, :not_found}
    end
  end
end
