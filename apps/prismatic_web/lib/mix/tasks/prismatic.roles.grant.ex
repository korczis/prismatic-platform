defmodule Mix.Tasks.Prismatic.Roles.Grant do
  @moduledoc """
  Grants a role to a user.

  ## Usage

      mix prismatic.roles.grant <email> <role_name>
  """

  use Mix.Task

  alias PrismaticWeb.Accounts.Role
  alias PrismaticWeb.Accounts.RoleBinding
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | {:error, term()}
  def run([email, role_name]) do
    Mix.Task.run("app.start")

    user = Repo.get_by!(User, email: email)
    role = Repo.get_by!(Role, name: role_name)

    %RoleBinding{}
    |> RoleBinding.changeset(%{user_id: user.id, role_id: role.id})
    |> Repo.insert!()

    Mix.shell().info("Role #{role_name} granted to #{email}")
  end

  @spec run(term()) :: term()
  def run(_) do
    Mix.shell().error("Usage: mix prismatic.roles.grant <email> <role_name>")
  end
end
