# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.Hawkeye.SeedTestUser do
  @moduledoc """
  Creates a deterministic test user for HAWKEYE development and testing.

  This task ensures a test user exists with known credentials:
  - Email: test@test.com
  - Password: Test123!
  - Confirmed: true

  If the user already exists, resets password and ensures confirmed status.

  ## Usage

      # In development environment with hawkeye_dev database
      DATABASE_URL=postgres://postgres:postgres@localhost:5432/hawkeye_dev mix hawkeye.seed_test_user

  ## Examples

      mix hawkeye.seed_test_user
      mix hawkeye.seed_test_user --force

  """

  use Mix.Task

  # Suppress undefined module warnings - these modules are in prismatic_web umbrella app
  @compile {:no_warn_undefined, [PrismaticWeb.Accounts, PrismaticWeb.Accounts.User]}

  alias PrismaticWeb.Accounts

  @shortdoc "Creates or resets deterministic test user for HAWKEYE"

  # REAL:DOCTEST_OK - documentation/test example
  @test_email "test@test.com"
  @test_password "Test123!"
  @test_name "Test User"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    opts = parse_options(args)

    case create_or_reset_test_user(opts) do
      {:ok, user} ->
        Mix.shell().info([:green, "✅ Test user ready"])
        Mix.shell().info("   Email: #{@test_email}")
        Mix.shell().info("   Password: #{@test_password}")

        Mix.shell().info(
          "   Status: #{if user.confirmed_at, do: "Confirmed", else: "Unconfirmed"}"
        )

        Mix.shell().info("   ID: #{user.id}")

      {:error, reason} ->
        Mix.shell().error([:red, "❌ Failed to create test user"])
        Mix.shell().error("   Reason: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp parse_options(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [force: :boolean],
        aliases: [f: :force]
      )

    opts
  end

  defp create_or_reset_test_user(opts) do
    case Accounts.get_user_by_email(@test_email) do
      nil ->
        # User doesn't exist - create new
        Mix.shell().info("Creating new test user...")
        create_test_user()

      existing_user ->
        # User exists - reset password and confirm
        if Keyword.get(opts, :force, false) do
          Mix.shell().info("Resetting existing test user...")
          reset_test_user(existing_user)
        else
          Mix.shell().info("Test user already exists (use --force to reset)")
          {:ok, existing_user}
        end
    end
  end

  defp create_test_user do
    user_params = %{
      "name" => @test_name,
      "email" => @test_email,
      "password" => @test_password,
      "password_confirmation" => @test_password
    }

    case Accounts.register_user(user_params) do
      {:ok, user} ->
        # Automatically confirm the user for testing
        confirm_test_user(user)

      {:error, changeset} ->
        {:error, changeset.errors}
    end
  end

  defp reset_test_user(user) do
    # Generate password reset token
    case Accounts.get_user_by_email_and_password(@test_email, @test_password) do
      {:ok, _} ->
        # Password is already correct, just ensure confirmed
        confirm_test_user(user)

      {:error, :invalid_email_or_password} ->
        # Need to reset password
        with {:ok, token} <- Accounts.generate_user_reset_password_token(user),
             {:ok, updated_user} <-
               Accounts.reset_user_password(token, %{
                 "password" => @test_password,
                 "password_confirmation" => @test_password
               }) do
          confirm_test_user(updated_user)
        end
    end
  end

  defp confirm_test_user(user) do
    if user.confirmed_at do
      {:ok, user}
    else
      # Generate confirmation token and confirm immediately
      case Accounts.generate_user_confirmation_token(user) do
        token when is_binary(token) ->
          case Accounts.confirm_user(token) do
            {:ok, confirmed_user} -> {:ok, confirmed_user}
            :error -> {:error, "Failed to confirm user"}
          end

        _error ->
          {:error, "Failed to generate confirmation token"}
      end
    end
  end
end
