defmodule PrismaticWeb.Performance.SecurityBench do
  @moduledoc false
  use Benchfella

  alias PrismaticWeb.Accounts.ApiTokens
  alias PrismaticWeb.Accounts.User

  setup_all do
    # Setup user and token
    user = PrismaticWeb.Repo.insert!(%User{email: "bench@example.com", hashed_password: "password"})

    {:ok, token} = ApiTokens.generate_token(user, "bench")

    {:ok, user: user, token: token}
  end

  bench "login" do
    # Simulate login
    PrismaticWeb.Accounts.get_user_by_email_and_password("bench@example.com", "password")
  end

  bench "RBAC check" do
    user = %User{role_bindings: [%{role: %{name: :viewer}}]}
    PrismaticWeb.Accounts.Policy.can?(user, :read_dashboards)
  end

  bench "token verify" do
    ApiTokens.verify_token("prism_#{@token}")
  end
end
