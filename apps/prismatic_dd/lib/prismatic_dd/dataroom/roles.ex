defmodule PrismaticDd.Dataroom.Roles do
  @moduledoc """
  Role-based access control for DD dataroom operations.

  Provides a simple, explicit permission model for dataroom actions.
  No unsafe atom creation, no hardcoded secrets.

  ## Roles

  - `admin` - Full access, can manage deals and approve answers
  - `reviewer` - Can review and approve/reject answer drafts
  - `contributor` - Can create documents, draft answers
  - `observer` - Read-only access to all dataroom data

  ## Permission Matrix

  | Action                  | Admin | Reviewer | Contributor | Observer |
  |-------------------------|-------|----------|-------------|----------|
  | Create deal             | yes   | no       | no          | no       |
  | Advance deal phase      | yes   | no       | no          | no       |
  | Register document       | yes   | yes      | yes         | no       |
  | Change document status  | yes   | yes      | yes         | no       |
  | Receive question        | yes   | yes      | yes         | no       |
  | Create answer draft     | yes   | yes      | yes         | no       |
  | Submit draft for review | yes   | yes      | yes         | no       |
  | Approve draft           | yes   | yes      | no          | no       |
  | Reject draft            | yes   | yes      | no          | no       |
  | View dataroom           | yes   | yes      | yes         | yes      |
  | View audit trail        | yes   | yes      | yes         | yes      |
  """

  @valid_roles ~w(admin reviewer contributor observer)

  @permissions %{
    "create_deal" => ~w(admin),
    "advance_phase" => ~w(admin),
    "update_deal" => ~w(admin),
    "register_document" => ~w(admin reviewer contributor),
    "change_document_status" => ~w(admin reviewer contributor),
    "receive_question" => ~w(admin reviewer contributor),
    "create_draft" => ~w(admin reviewer contributor),
    "submit_for_review" => ~w(admin reviewer contributor),
    "approve_draft" => ~w(admin reviewer),
    "reject_draft" => ~w(admin reviewer),
    "request_revision" => ~w(admin reviewer),
    "view_dataroom" => ~w(admin reviewer contributor observer),
    "view_audit_trail" => ~w(admin reviewer contributor observer)
  }

  @doc """
  Checks if a role has permission for an action.

  ## Examples

      iex> PrismaticDd.Dataroom.Roles.authorized?("admin", "approve_draft")
      true

      iex> PrismaticDd.Dataroom.Roles.authorized?("observer", "approve_draft")
      false

      iex> PrismaticDd.Dataroom.Roles.authorized?("contributor", "view_dataroom")
      true

  """
  @spec authorized?(String.t(), String.t()) :: boolean()
  def authorized?(role, action) when is_binary(role) and is_binary(action) do
    role in Map.get(@permissions, action, [])
  end

  @doc """
  Returns all valid roles.
  """
  @spec valid_roles() :: [String.t()]
  def valid_roles, do: @valid_roles

  @doc """
  Returns permissions for a given role.

  ## Examples

      iex> "approve_draft" in PrismaticDd.Dataroom.Roles.permissions_for("reviewer")
      true

  """
  @spec permissions_for(String.t()) :: [String.t()]
  def permissions_for(role) when role in @valid_roles do
    @permissions
    |> Enum.filter(fn {_action, roles} -> role in roles end)
    |> Enum.map(fn {action, _roles} -> action end)
    |> Enum.sort()
  end

  def permissions_for(_), do: []

  @doc """
  Guards an action. Returns :ok or {:error, :unauthorized}.

  ## Examples

      iex> PrismaticDd.Dataroom.Roles.guard("admin", "approve_draft")
      :ok

      iex> PrismaticDd.Dataroom.Roles.guard("observer", "approve_draft")
      {:error, :unauthorized}

  """
  @spec guard(String.t(), String.t()) :: :ok | {:error, :unauthorized}
  def guard(role, action) do
    if authorized?(role, action), do: :ok, else: {:error, :unauthorized}
  end
end
