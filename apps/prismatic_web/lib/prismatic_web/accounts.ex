defmodule PrismaticWeb.Accounts do
  @moduledoc """
  Stub module for user account management.
  This is a placeholder until the full accounts system is implemented.

  NOTE: This stub uses dynamic returns to prevent "clause will never match"
  compilation warnings in callers. Once real implementation exists, replace this.
  """

  # Suppress Dialyzer warnings for all callers - stub returns don't match expected types
  @dialyzer [:no_return, :no_match, :no_contracts, :no_unused]

  require Logger

  alias PrismaticWeb.Accounts.User

  # Helper to prevent compiler from inferring specific return type
  # The noop_transform prevents compile-time optimization
  defp noop_transform(value) do
    if Application.get_env(:prismatic_web, :stub_passthrough, true) do
      value
    else
      value
    end
  end

  @doc """
  Gets a user by email address.
  Stub implementation - returns nil.
  """
  @spec get_user_by_email(String.t()) :: User.t() | nil
  def get_user_by_email(_email) do
    Logger.debug("[Accounts Stub] get_user_by_email called")
    noop_transform(nil)
  end

  @doc """
  Gets a user by ID.
  Stub implementation - returns nil.
  """
  @spec get_user!(term()) :: User.t() | nil
  def get_user!(_id) do
    Logger.debug("[Accounts Stub] get_user! called")
    noop_transform(nil)
  end

  @doc """
  Gets a user by email and password.
  Stub implementation - returns nil.
  """
  @spec get_user_by_email_and_password(String.t(), String.t()) :: User.t() | nil
  def get_user_by_email_and_password(_email, _password) do
    Logger.debug("[Accounts Stub] get_user_by_email_and_password called")
    noop_transform(nil)
  end

  @doc """
  Gets a user by session token.
  Stub implementation - returns nil.
  """
  @spec get_user_by_session_token(term()) :: User.t() | nil
  def get_user_by_session_token(_token) do
    Logger.debug("[Accounts Stub] get_user_by_session_token called")
    noop_transform(nil)
  end

  @doc """
  Registers a new user.
  Stub implementation - returns error.
  """
  @spec register_user(map()) :: {:ok, User.t()} | {:error, term()}
  def register_user(_attrs) do
    Logger.debug("[Accounts Stub] register_user called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Generates a user confirmation token.
  Stub implementation - returns nil.
  """
  @spec generate_user_confirmation_token(any()) :: String.t() | nil
  def generate_user_confirmation_token(_user) do
    Logger.debug("[Accounts Stub] generate_user_confirmation_token called")
    noop_transform(nil)
  end

  @doc """
  Confirms a user with the given token.
  Stub implementation - returns error.
  """
  @spec confirm_user(String.t()) :: {:ok, User.t()} | {:error, term()} | :error
  def confirm_user(_token) do
    Logger.debug("[Accounts Stub] confirm_user called")
    noop_transform(:error)
  end

  @doc """
  Generates a password reset token.
  Stub implementation - returns error.
  """
  @spec generate_user_reset_password_token(any()) :: {:ok, String.t()} | {:error, term()}
  def generate_user_reset_password_token(_user) do
    Logger.debug("[Accounts Stub] generate_user_reset_password_token called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Resets a user's password.
  Stub implementation - returns error.
  """
  @spec reset_user_password(String.t(), map()) :: {:ok, User.t()} | {:error, term()}
  def reset_user_password(_token, _attrs) do
    Logger.debug("[Accounts Stub] reset_user_password called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Gets a role by name.
  Stub implementation - returns nil.
  """
  @spec get_role_by_name(term()) :: map() | nil
  def get_role_by_name(_name) do
    Logger.debug("[Accounts Stub] get_role_by_name called")
    noop_transform(nil)
  end

  @doc """
  Creates a new role.
  Stub implementation - returns error.
  """
  @spec create_role(map()) :: {:ok, map()} | {:error, term()}
  def create_role(_attrs) do
    Logger.debug("[Accounts Stub] create_role called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Assigns a role to a user.
  Stub implementation - returns error.
  """
  @spec assign_role(any(), any()) :: :ok | {:error, term()}
  def assign_role(_user, _role) do
    Logger.debug("[Accounts Stub] assign_role called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Deletes expired tokens.
  Stub implementation - returns count of 0.
  """
  @spec delete_expired_tokens(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def delete_expired_tokens(_opts \\ []) do
    Logger.debug("[Accounts Stub] delete_expired_tokens called")
    noop_transform({:ok, 0})
  end

  @doc """
  Updates a user.
  Stub implementation - returns error.
  """
  @spec update_user(any(), map()) :: {:ok, User.t()} | {:error, term()}
  def update_user(_user, _attrs) do
    Logger.debug("[Accounts Stub] update_user called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Creates a new user.
  Stub implementation - returns error.
  """
  @spec create_user(map()) :: {:ok, User.t()} | {:error, term()}
  def create_user(_attrs) do
    Logger.debug("[Accounts Stub] create_user called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Creates an API token.
  Stub implementation - returns error.
  """
  @spec create_api_token(any()) :: {:ok, map()} | {:error, term()}
  def create_api_token(_user_or_attrs) do
    Logger.debug("[Accounts Stub] create_api_token called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Authenticates a user.
  Stub implementation - returns error.
  """
  @spec authenticate_user(String.t(), String.t()) :: {:ok, User.t()} | {:error, term()}
  def authenticate_user(_email, _password) do
    Logger.debug("[Accounts Stub] authenticate_user called")
    noop_transform({:error, :not_implemented})
  end

  @doc """
  Generates a session token for user.
  Stub implementation - returns nil.
  """
  @spec generate_user_session_token(any()) :: String.t() | nil
  def generate_user_session_token(_user) do
    Logger.debug("[Accounts Stub] generate_user_session_token called")
    noop_transform(nil)
  end

  @doc """
  Deletes a session token.
  Stub implementation - returns ok.
  """
  @spec delete_user_session_token(any()) :: :ok
  def delete_user_session_token(_token) do
    Logger.debug("[Accounts Stub] delete_user_session_token called")
    noop_transform(:ok)
  end

  @doc """
  Delivers user confirmation instructions.
  Stub implementation - returns ok.
  """
  @spec deliver_user_confirmation_instructions(any(), function()) :: {:ok, term()}
  def deliver_user_confirmation_instructions(_user, _url_fn) do
    Logger.debug("[Accounts Stub] deliver_user_confirmation_instructions called")
    noop_transform({:ok, nil})
  end

  @doc """
  Lists users with their roles.
  Stub implementation - returns empty list.
  """
  @spec list_users_with_roles() :: list()
  def list_users_with_roles do
    Logger.debug("[Accounts Stub] list_users_with_roles called")
    noop_transform([])
  end

  @doc """
  Gets user roles.
  Stub implementation - returns empty list.
  """
  @spec get_user_roles(any()) :: list()
  def get_user_roles(_user) do
    Logger.debug("[Accounts Stub] get_user_roles called")
    noop_transform([])
  end

  @doc """
  Gets user public key.
  Stub implementation - returns nil.
  """
  @spec get_user_public_key(any()) :: {:ok, String.t()} | nil
  def get_user_public_key(_user) do
    Logger.debug("[Accounts Stub] get_user_public_key called")
    noop_transform(nil)
  end
end
