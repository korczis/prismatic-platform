defmodule Mix.Tasks.Users.CreateAdmin do
  @shortdoc "Creates an admin user"
  @moduledoc """
  Creates an admin user.

  ## Examples

      mix users.create_admin
      mix users.create_admin --email admin@example.com --password mypassword
  """

  use Mix.Task

  alias PrismaticWeb.Accounts.Role
  alias PrismaticWeb.Accounts.RoleBinding
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [email: :string, password: :string]
      )

    email = Map.get(opts, :email) || "admin@prismatic.storage"
    password = Map.get(opts, :password) || "admin123"

    # Create user
    user =
      %User{}
      |> User.changeset(%{email: email, hashed_password: password})
      |> Repo.insert!()

    # Get admin role
    admin_role = Repo.get_by!(Role, name: :admin)

    # Create role binding
    %RoleBinding{}
    |> RoleBinding.changeset(%{user_id: user.id, role_id: admin_role.id})
    |> Repo.insert!()

    Mix.shell().info("Admin user created:")
    Mix.shell().info("Email: #{email}")
    Mix.shell().info("Password: #{password}")
  end
end
