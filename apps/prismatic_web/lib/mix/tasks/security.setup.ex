defmodule Mix.Tasks.Security.Setup do
  @shortdoc "Setup critical security configuration"

  @moduledoc """
  Initial security setup for Prismatic Platform.

  This task performs critical security configuration:
  - Verifies admin user exists
  - Generates secure MCP API key
  - Creates .env file with secure defaults
  - Displays security checklist

  ## Usage

      # Interactive setup (recommended)
      mix security.setup

      # Generate MCP API key only
      mix security.setup --key-only

      # Check security status
      mix security.setup --check

  ## What it does

  1. **Verify Admin User**: Ensures at least one admin user exists
  2. **Generate MCP API Key**: Creates cryptographically secure API key
  3. **Create .env file**: Generates environment configuration with secrets
  4. **Security Checklist**: Displays critical security recommendations

  ## Environment Variables Created

  - `MCP_API_KEY` - Secure API key for Model Context Protocol endpoints
  - `SECRET_KEY_BASE` - Phoenix session encryption key
  - `DATABASE_URL` - Database connection string (if not exists)
  """

  use Mix.Task

  require Logger

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    case args do
      ["--key-only"] ->
        generate_and_display_key()

      ["--check"] ->
        check_security_status()

      _ ->
        run_full_setup()
    end
  end

  defp run_full_setup do
    Mix.shell().info("\n🔒 Prismatic Platform - Security Setup\n")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    # Step 1: Verify admin user
    Mix.shell().info("\n[1/4] Checking admin user...")
    verify_admin_user()

    # Step 2: Generate MCP API key
    Mix.shell().info("\n[2/4] Generating MCP API key...")
    mcp_key = generate_mcp_api_key()

    # Step 3: Generate secret key base
    Mix.shell().info("\n[3/4] Generating secret key base...")
    secret_key_base = generate_secret_key_base()

    # Step 4: Create .env file
    Mix.shell().info("\n[4/4] Creating .env file...")
    create_env_file(mcp_key, secret_key_base)

    # Display security checklist
    Mix.shell().info("\n" <> String.duplicate("=", 52))
    display_security_checklist(mcp_key)
  end

  defp verify_admin_user do
    case PrismaticWeb.Accounts.list_users_with_roles() do
      users when is_list(users) and users != [] ->
        # Check if any user has admin role (role_bindings may be struct or tuple)
        admin_count =
          Enum.count(users, fn user ->
            case user do
              {_user_struct, roles} when is_list(roles) ->
                :admin in roles

              %{role_bindings: role_bindings} when is_list(role_bindings) ->
                Enum.any?(role_bindings, fn rb ->
                  rb |> Map.get(:role) |> Map.get(:name) == :admin
                end)

              _ ->
                false
            end
          end)

        if admin_count > 0 do
          Mix.shell().info("   ✅ #{admin_count} admin user(s) found")
        else
          Mix.shell().error("   ⚠️  No admin users found!")
          Mix.shell().info("   Run: mix users.create_admin --email admin@example.com")
        end

      [] ->
        Mix.shell().error("   ⚠️  No users found in database!")
        Mix.shell().info("   Run: mix users.create_admin --email admin@example.com")
    end
  rescue
    e in [RuntimeError, ArgumentError, Ecto.QueryError, DBConnection.ConnectionError] ->
      Mix.shell().error("   ⚠️  Error checking users: #{inspect(e)}")
      Mix.shell().info("   Run: mix users.create_admin --email admin@example.com")
  end

  defp generate_mcp_api_key do
    # Generate 32-byte cryptographically secure random key
    key = 32 |> :crypto.strong_rand_bytes() |> Base.encode64(padding: false)
    Mix.shell().info("   ✅ MCP API key generated (#{byte_size(key)} characters)")
    key
  end

  defp generate_secret_key_base do
    # Generate 64-byte secret key base (Phoenix standard)
    key = 64 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    Mix.shell().info("   ✅ Secret key base generated")
    key
  end

  defp create_env_file(mcp_key, secret_key_base) do
    env_path = Path.join(File.cwd!(), ".env")

    if File.exists?(env_path) do
      Mix.shell().info("   ⚠️  .env file already exists - skipping")
      Mix.shell().info("   Manually add: MCP_API_KEY=#{mcp_key}")
    else
      content = """
      # Prismatic Platform - Security Configuration
      # Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
      # KEEP THIS FILE SECRET - DO NOT COMMIT TO VERSION CONTROL

      # ============================================================================
      # CRITICAL SECURITY SETTINGS
      # ============================================================================

      # MCP API Key - Required for production
      MCP_API_KEY=#{mcp_key}

      # Bypass MCP authentication in development (default: true)
      MCP_AUTH_BYPASS_DEV=true

      # Phoenix secret key base
      SECRET_KEY_BASE=#{secret_key_base}

      # ============================================================================
      # DATABASE CONFIGURATION
      # ============================================================================

      # PostgreSQL connection
      DATABASE_URL=postgres://postgres:postgres@localhost:5432/prismatic_dev

      # ============================================================================
      # LLM PROVIDER API KEYS (Add your keys here)
      # ============================================================================

      # OpenAI API Key
      # OPENAI_API_KEY=your-openai-api-key-here

      # Anthropic API Key
      # ANTHROPIC_API_KEY=your-anthropic-api-key-here

      # ============================================================================
      # SEARCH CONFIGURATION
      # ============================================================================

      # Meilisearch
      # MEILISEARCH_URL=http://localhost:7700
      # MEILISEARCH_API_KEY=your-meilisearch-master-key
      """

      File.write!(env_path, content)
      Mix.shell().info("   ✅ .env file created at #{env_path}")
    end
  end

  defp display_security_checklist(mcp_key) do
    Mix.shell().info("\n📋 Security Checklist\n")

    Mix.shell().info("   ✅ MCP API key: #{String.slice(mcp_key, 0..15)}...")
    Mix.shell().info("   ⚠️  Add .env to .gitignore (if not already)")
    Mix.shell().info("   ⚠️  Never commit .env to version control")
    Mix.shell().info("   ⚠️  Use different keys for production")
    Mix.shell().info("   ⚠️  Set MCP_AUTH_BYPASS_DEV=false in production")

    Mix.shell().info("\n🔐 Next Steps:\n")
    Mix.shell().info("   1. Create admin user: mix users.create_admin --email admin@example.com")
    Mix.shell().info("   2. Start server: mix phx.server")
    Mix.shell().info("   3. Login at: http://localhost:4000/login")
    Mix.shell().info("   4. Test MCP endpoint with API key:")

    Mix.shell().info(
      "      curl -H \"X-MCP-API-Key: #{String.slice(mcp_key, 0..15)}...\" http://localhost:4000/mcp/describe\n"
    )

    Mix.shell().info("\n⚡ Production Deployment:\n")
    Mix.shell().info("   1. Generate new MCP_API_KEY for production")
    Mix.shell().info("   2. Set MCP_AUTH_BYPASS_DEV=false")
    Mix.shell().info("   3. Use environment variables (not .env file)")
    Mix.shell().info("   4. Enable HTTPS with valid SSL certificate")
    Mix.shell().info("   5. Configure firewall rules (allow only trusted IPs)")
    Mix.shell().info("")
  end

  defp generate_and_display_key do
    Mix.shell().info("\n🔑 Generating MCP API Key...\n")
    key = generate_mcp_api_key()
    Mix.shell().info("\nMCP_API_KEY=#{key}\n")
    Mix.shell().info("Add this to your .env file or environment configuration.\n")
  end

  defp check_security_status do
    Mix.shell().info("\n🔍 Security Status Check\n")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    # Check admin users
    Mix.shell().info("\n[Admin Users]")
    verify_admin_user()

    # Check MCP configuration
    Mix.shell().info("\n[MCP Configuration]")
    check_mcp_config()

    # Check .env file
    Mix.shell().info("\n[Environment Configuration]")
    check_env_file()

    Mix.shell().info("\n" <> String.duplicate("=", 52))
    Mix.shell().info("")
  end

  defp check_mcp_config do
    mcp_key = System.get_env("MCP_API_KEY")
    bypass_dev = System.get_env("MCP_AUTH_BYPASS_DEV", "true")

    case mcp_key do
      nil ->
        Mix.shell().error("   ⚠️  MCP_API_KEY not configured")

      key when byte_size(key) < 32 ->
        Mix.shell().error("   ⚠️  MCP_API_KEY too short (should be 32+ chars)")

      key ->
        Mix.shell().info("   ✅ MCP_API_KEY configured (#{byte_size(key)} chars)")
    end

    if bypass_dev == "true" do
      Mix.shell().info("   ℹ️  Development bypass enabled (localhost allowed)")
    else
      Mix.shell().info("   ✅ Development bypass disabled (API key required)")
    end
  end

  defp check_env_file do
    env_path = Path.join(File.cwd!(), ".env")

    if File.exists?(env_path) do
      Mix.shell().info("   ✅ .env file exists")

      # Check if .gitignore excludes .env
      gitignore_path = Path.join(File.cwd!(), ".gitignore")

      if File.exists?(gitignore_path) do
        content = File.read!(gitignore_path)

        if String.contains?(content, ".env") do
          Mix.shell().info("   ✅ .env excluded from git")
        else
          Mix.shell().error("   ⚠️  .env NOT excluded from git!")
          Mix.shell().info("      Add '.env' to .gitignore")
        end
      end
    else
      Mix.shell().info("   ⚠️  .env file not found")
      Mix.shell().info("      Run: mix security.setup")
    end
  end
end
