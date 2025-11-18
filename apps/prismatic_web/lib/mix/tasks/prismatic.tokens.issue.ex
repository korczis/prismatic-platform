defmodule Mix.Tasks.Prismatic.Tokens.Issue do
  @moduledoc """
  Issues an API token for a user.

  ## Usage

      mix prismatic.tokens.issue <email> <name> <type> [scopes]
  """

  use Mix.Task

  alias PrismaticWeb.Accounts.ApiTokens
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | {:error, term()}
  def run([email, name, type | scopes]) do
    Mix.Task.run("app.start")

    user = Repo.get_by!(User, email: email)

    {:ok, token} = ApiTokens.generate_token(user, name, String.to_atom(type), scopes)

    Mix.shell().info("Token issued: #{token}")
  end

  @spec run(term()) :: term()
  def run(_) do
    Mix.shell().error("Usage: mix prismatic.tokens.issue <email> <name> <type> [scopes]")
  end
end
