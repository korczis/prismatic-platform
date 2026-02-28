defmodule Sparkline.Accounts.Workspace do
  @moduledoc """
  Workspace entity struct for multi-tenancy support.

  Represents an isolated tenant workspace in the system. Workspaces provide
  data isolation and resource boundaries for multi-tenant operations.

  ## Fields

  - `:id` - Unique identifier for the workspace
  - `:name` - Display name for the workspace
  - `:owner_id` - ID of the user who owns this workspace
  - `:member_ids` - List of user IDs who are members of this workspace
  - `:settings` - Workspace-specific configuration settings
  - `:status` - Current workspace status (`:active`, `:trial`, `:suspended`, `:deleted`)
  - `:created_at` - Timestamp when the workspace was created
  - `:updated_at` - Timestamp when the workspace was last updated

  ## Status Values

  - `:trial` - Workspace in trial period
  - `:active` - Fully activated workspace
  - `:suspended` - Temporarily disabled workspace
  - `:deleted` - Soft-deleted workspace (retained for audit)

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{
      ...>   id: "ws_123",
      ...>   name: "Acme Corporation",
      ...>   owner_id: "user_456",
      ...>   member_ids: ["user_456", "user_789"],
      ...>   status: :active
      ...> }
      iex> workspace.name
      "Acme Corporation"
  """

  @type status :: :trial | :active | :suspended | :deleted

  @type t :: %__MODULE__{
          id: String.t() | nil,
          name: String.t() | nil,
          owner_id: String.t() | nil,
          member_ids: list(String.t()),
          settings: map(),
          status: status(),
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @enforce_keys []
  defstruct [
    :id,
    :name,
    :owner_id,
    member_ids: [],
    settings: %{},
    status: :trial,
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Creates a new Workspace struct with the given attributes.

  ## Examples

      iex> Sparkline.Accounts.Workspace.new(%{name: "Test Workspace", owner_id: "user_1"})
      %Sparkline.Accounts.Workspace{name: "Test Workspace", owner_id: "user_1", status: :trial}
  """
  def new(attrs \\ %{}) do
    struct(__MODULE__, attrs)
  end

  @doc """
  Checks if the workspace is in an active state.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{status: :active}
      iex> Sparkline.Accounts.Workspace.active?(workspace)
      true

      iex> workspace = %Sparkline.Accounts.Workspace{status: :suspended}
      iex> Sparkline.Accounts.Workspace.active?(workspace)
      false
  """
  def active?(%__MODULE__{status: status}) when status in [:active, :trial], do: true
  def active?(%__MODULE__{}), do: false

  @doc """
  Checks if a user is a member of the workspace.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{owner_id: "user_1", member_ids: ["user_1", "user_2"]}
      iex> Sparkline.Accounts.Workspace.has_member?(workspace, "user_2")
      true

      iex> Sparkline.Accounts.Workspace.has_member?(workspace, "user_3")
      false
  """
  def has_member?(%__MODULE__{member_ids: member_ids}, user_id) do
    user_id in member_ids
  end

  @doc """
  Checks if a user is the owner of the workspace.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{owner_id: "user_1"}
      iex> Sparkline.Accounts.Workspace.is_owner?(workspace, "user_1")
      true

      iex> Sparkline.Accounts.Workspace.is_owner?(workspace, "user_2")
      false
  """
  def is_owner?(%__MODULE__{owner_id: owner_id}, user_id) do
    owner_id == user_id
  end

  @doc """
  Adds a member to the workspace.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{member_ids: ["user_1"]}
      iex> updated = Sparkline.Accounts.Workspace.add_member(workspace, "user_2")
      iex> updated.member_ids
      ["user_1", "user_2"]
  """
  def add_member(%__MODULE__{member_ids: member_ids} = workspace, user_id) do
    if user_id in member_ids do
      workspace
    else
      %{workspace | member_ids: member_ids ++ [user_id]}
    end
  end

  @doc """
  Removes a member from the workspace.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{member_ids: ["user_1", "user_2"]}
      iex> updated = Sparkline.Accounts.Workspace.remove_member(workspace, "user_2")
      iex> updated.member_ids
      ["user_1"]
  """
  def remove_member(%__MODULE__{member_ids: member_ids} = workspace, user_id) do
    %{workspace | member_ids: Enum.reject(member_ids, &(&1 == user_id))}
  end
end
