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

  # ARCHER SUPREME: Safe token type whitelist (memory safety)
  @valid_token_types %{
    "api" => :api,
    "admin" => :admin,
    "readonly" => :readonly,
    "full" => :full,
    "integration" => :integration
  }

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | {:error, term()}
  def run([email, name, type | scopes]) do
    Mix.Task.run("app.start")

    user = Repo.get_by!(User, email: email)

    token_type = Map.get(@valid_token_types, type, :api)
    {:ok, token} = ApiTokens.generate_token(user, name, token_type, scopes)

    Mix.shell().info("Token issued: #{token}")
  end

  @spec run(term()) :: term()
  def run(_) do
    Mix.shell().error("Usage: mix prismatic.tokens.issue <email> <name> <type> [scopes]")
  end
end
