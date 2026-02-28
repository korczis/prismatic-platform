defmodule Sparkline.Accounts.User do
  @moduledoc """
  User entity struct for the Accounts domain.

  Represents a user in the system with essential identity and status information.
  This is a pure data structure with no database dependencies.

  ## Fields

  - `:id` - Unique identifier for the user
  - `:email` - User's email address (primary identifier)
  - `:name` - Display name for the user
  - `:status` - Current account status (`:active`, `:pending`, `:suspended`, `:deleted`)
  - `:metadata` - Optional map for additional user attributes
  - `:created_at` - Timestamp when the user was created
  - `:updated_at` - Timestamp when the user was last updated

  ## Status Values

  - `:pending` - User registered but not yet verified
  - `:active` - Fully activated user account
  - `:suspended` - Temporarily disabled account
  - `:deleted` - Soft-deleted account (retained for audit)

  ## Examples

      iex> user = %Sparkline.Accounts.User{
      ...>   id: "user_123",
      ...>   email: "john@example.com",
      ...>   name: "John Doe",
      ...>   status: :active
      ...> }
      iex> user.email
      "john@example.com"
  """

  @type status :: :pending | :active | :suspended | :deleted

  @type t :: %__MODULE__{
          id: String.t() | nil,
          email: String.t() | nil,
          name: String.t() | nil,
          status: status(),
          metadata: map(),
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @enforce_keys []
  defstruct [
    :id,
    :email,
    :name,
    status: :pending,
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Creates a new User struct with the given attributes.

  ## Examples

      iex> Sparkline.Accounts.User.new(%{email: "test@example.com", name: "Test User"})
      %Sparkline.Accounts.User{email: "test@example.com", name: "Test User", status: :pending}
  """
  def new(attrs \\ %{}) do
    struct(__MODULE__, attrs)
  end

  @doc """
  Checks if the user is in an active state.

  ## Examples

      iex> user = %Sparkline.Accounts.User{status: :active}
      iex> Sparkline.Accounts.User.active?(user)
      true

      iex> user = %Sparkline.Accounts.User{status: :suspended}
      iex> Sparkline.Accounts.User.active?(user)
      false
  """
  def active?(%__MODULE__{status: :active}), do: true
  def active?(%__MODULE__{}), do: false

  @doc """
  Checks if the user can perform actions (active or pending).

  ## Examples

      iex> user = %Sparkline.Accounts.User{status: :active}
      iex> Sparkline.Accounts.User.can_act?(user)
      true

      iex> user = %Sparkline.Accounts.User{status: :suspended}
      iex> Sparkline.Accounts.User.can_act?(user)
      false
  """
  def can_act?(%__MODULE__{status: status}) when status in [:active, :pending], do: true
  def can_act?(%__MODULE__{}), do: false
end
