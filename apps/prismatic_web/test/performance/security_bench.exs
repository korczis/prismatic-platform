defmodule PrismaticWeb.Performance.SecurityBench do
  use Benchfella

  setup_all do
    # Setup user and token
    user = %PrismaticWeb.Accounts.User{email: "bench@example.com", hashed_password: "password"}
    |> PrismaticWeb.Repo.insert!()

    {:ok, token} = PrismaticWeb.Accounts.ApiTokens.generate_token(user, "bench")

    {:ok, user: user, token: token}
  end

  bench "login" do
    # Simulate login
    PrismaticWeb.Accounts.get_user_by_email_and_password("bench@example.com", "password")
  end

  bench "RBAC check" do
    user = %PrismaticWeb.Accounts.User{role_bindings: [%{role: %{name: :viewer}}]}
    PrismaticWeb.Accounts.Policy.can?(user, :read_dashboards)
  end

  bench "token verify" do
    PrismaticWeb.Accounts.ApiTokens.verify_token("prism_#{@token}")
  end
end
