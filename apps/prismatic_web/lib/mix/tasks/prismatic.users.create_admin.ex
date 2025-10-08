defmodule Mix.Tasks.Prismatic.Users.CreateAdmin do
  @moduledoc """
  Creates an admin user.

  ## Usage

      mix prismatic.users.create_admin <email> <password>
  """

  use Mix.Task

  alias PrismaticWeb.Accounts.Role
  alias PrismaticWeb.Accounts.RoleBinding
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @impl Mix.Task
  def run([email, password]) do
    Mix.Task.run("app.start")

    # Create user
    user =
      %User{}
      # Stub: plain password
      |> User.changeset(%{email: email, hashed_password: password})
      |> Repo.insert!()

    # Get admin role
    admin_role = Repo.get_by!(Role, name: "admin")

    # Bind role
    %RoleBinding{}
    |> RoleBinding.changeset(%{user_id: user.id, role_id: admin_role.id})
    |> Repo.insert!()

    Mix.shell().info("Admin user created: #{email}")
  end

  def run(_) do
    Mix.shell().error("Usage: mix prismatic.users.create_admin <email> <password>")
  end
end
