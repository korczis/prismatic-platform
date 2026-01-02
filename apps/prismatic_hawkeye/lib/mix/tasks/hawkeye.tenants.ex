defmodule Mix.Tasks.Hawkeye.Tenants do
  @moduledoc """
  Mix task for tenant management operations.

  Provides CLI tools for:
  * Creating tenants
  * Listing tenants
  * Provisioning complete tenant infrastructure
  * Managing tenant lifecycle (suspend, archive, delete)
  * Running tenant-specific migrations
  * Performance diagnostics

  ## Examples

      # Create new tenant
      mix hawkeye.tenants create --name "Acme Corp" --slug acme-corp --plan enterprise

      # List all tenants
      mix hawkeye.tenants list

      # List active tenants only
      mix hawkeye.tenants list --status active

      # Provision complete tenant (with admin user)
      mix hawkeye.tenants provision --name "GlobalCorp" --slug globalcorp \\
        --plan enterprise --email admin@globalcorp.com

      # Suspend tenant
      mix hawkeye.tenants suspend acme-corp

      # Archive tenant (GDPR deletion workflow)
      mix hawkeye.tenants archive acme-corp

      # Permanently delete archived tenant
      mix hawkeye.tenants delete acme-corp --confirm

      # Run migrations for specific tenant
      mix hawkeye.tenants migrate acme-corp

      # Get tenant statistics
      mix hawkeye.tenants stats

      # Performance diagnostics
      mix hawkeye.tenants diagnose acme-corp

  ## Security

  * Requires confirmation for destructive operations
  * Audit logging for all operations
  * GDPR-compliant deletion workflow
  """

  use Mix.Task
  require Logger

  alias PrismaticHawkeye.{Repo, MultiTenant}
  alias PrismaticHawkeye.MultiTenant.{Tenant, SchemaManager}

  @shortdoc "Manage multi-tenant workspaces"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Hawkeye.Tenants.run(arg_1)
    result

    iex> Mix.Tasks.Hawkeye.Tenants.run(arg_2)
    result

    iex> Mix.Tasks.Hawkeye.Tenants.run(arg_3)
    result
  """
  def run(args) do
    Mix.Task.run("app.start")

    case args do
      ["create" | opts] -> create_tenant(opts)
      ["list" | opts] -> list_tenants(opts)
      ["provision" | opts] -> provision_tenant(opts)
      ["suspend", slug] -> suspend_tenant(slug)
      ["archive", slug] -> archive_tenant(slug)
      ["delete", slug | opts] -> delete_tenant(slug, opts)
      ["migrate", slug] -> migrate_tenant(slug)
      ["stats"] -> show_statistics()
      ["diagnose", slug] -> diagnose_tenant(slug)
      ["help"] -> show_help()
      [] -> show_help()
      _ -> Mix.shell().error("Unknown command. Run 'mix hawkeye.tenants help' for usage.")
    end
  end

  ## Commands

  defp create_tenant(opts) do
    case parse_create_opts(opts) do
      {:ok, config} ->
        Mix.shell().info("Creating tenant: #{config[:name]}")

        case MultiTenant.create_tenant(config) do
          {:ok, tenant} ->
            Mix.shell().info("""
            ✓ Tenant created successfully

            ID: #{tenant.id}
            Name: #{tenant.name}
            Slug: #{tenant.slug}
            Plan: #{tenant.plan}
            Status: #{tenant.status}
            Schema: #{tenant.schema_name}

            Access URL: https://#{tenant.slug}.hawkeye.app
            """)

          {:error, changeset} ->
            Mix.shell().error("✗ Failed to create tenant:")
            print_changeset_errors(changeset)
        end

      {:error, reason} ->
        Mix.shell().error("Invalid options: #{reason}")
    end
  end

  defp list_tenants(opts) do
    filter_opts = parse_list_opts(opts)

    case MultiTenant.list_tenants(filter_opts) do
      {:ok, tenants} ->
        Mix.shell().info("\nTenants (#{length(tenants)} total):\n")

        Enum.each(tenants, fn tenant ->
          status_icon = case tenant.status do
            :active -> "✓"
            :suspended -> "⏸"
            :archived -> "🗑"
          end

          Mix.shell().info("""
          #{status_icon} #{tenant.name}
            Slug: #{tenant.slug}
            Plan: #{tenant.plan}
            Status: #{tenant.status}
            Created: #{Calendar.strftime(tenant.inserted_at, "%Y-%m-%d")}
            URL: https://#{tenant.slug}.hawkeye.app
          """)
        end)
    end
  end

  defp provision_tenant(opts) do
    case parse_provision_opts(opts) do
      {:ok, params} ->
        Mix.shell().info("Provisioning tenant: #{params[:name]}")

        case MultiTenant.provision_tenant(params) do
          {:ok, result} ->
            Mix.shell().info("""
            ✓ Tenant provisioned successfully

            Tenant:
              ID: #{result.tenant.id}
              Name: #{result.tenant.name}
              Slug: #{result.tenant.slug}
              Plan: #{result.tenant.plan}

            Admin User:
              Email: #{result.admin_user.email}
              Role: #{result.admin_user.role}

            API Key:
              #{result.api_key.key}

            Resource Quotas:
              Domains: #{inspect(result.resource_quotas.domains)}
              Enrichments/month: #{inspect(result.resource_quotas.enrichments_per_month)}
              Storage: #{inspect(result.resource_quotas.storage_mb)} MB

            Access URL: https://#{result.tenant.slug}.hawkeye.app
            """)

          {:error, reason} ->
            Mix.shell().error("✗ Provisioning failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Invalid options: #{reason}")
    end
  end

  defp suspend_tenant(slug) do
    case MultiTenant.get_tenant_by_slug(slug) do
      {:ok, tenant} ->
        case MultiTenant.suspend_tenant(tenant.id) do
          {:ok, suspended} ->
            Mix.shell().info("""
            ✓ Tenant suspended

            Name: #{suspended.name}
            Slug: #{suspended.slug}
            Suspended at: #{suspended.suspended_at}

            All operations for this tenant are now blocked.
            """)

          {:error, reason} ->
            Mix.shell().error("✗ Failed to suspend: #{inspect(reason)}")
        end

      {:error, :not_found} ->
        Mix.shell().error("✗ Tenant not found: #{slug}")
    end
  end

  defp archive_tenant(slug) do
    case MultiTenant.get_tenant_by_slug(slug) do
      {:ok, tenant} ->
        Mix.shell().info("This will archive tenant '#{tenant.name}' and schedule GDPR deletion in 30 days.")

        if Mix.shell().yes?("Are you sure?") do
          case MultiTenant.archive_tenant(tenant.id) do
            {:ok, archived} ->
              Mix.shell().info("""
              ✓ Tenant archived

              Name: #{archived.name}
              Slug: #{archived.slug}
              Archived at: #{archived.archived_at}

              GDPR deletion scheduled for 30 days from now.
              To cancel, reactivate the tenant before deletion date.
              """)

            {:error, reason} ->
              Mix.shell().error("✗ Failed to archive: #{inspect(reason)}")
          end
        end

      {:error, :not_found} ->
        Mix.shell().error("✗ Tenant not found: #{slug}")
    end
  end

  defp delete_tenant(slug, opts) do
    confirmed = Enum.member?(opts, "--confirm")

    case MultiTenant.get_tenant_by_slug(slug) do
      {:ok, tenant} ->
        Mix.shell().error("""
        ⚠️  WARNING: PERMANENT DELETION

        This will PERMANENTLY DELETE all data for tenant '#{tenant.name}'.
        - PostgreSQL schema will be dropped
        - All tenant data will be destroyed
        - This operation is IRREVERSIBLE

        Schema: #{tenant.schema_name}
        Status: #{tenant.status}
        """)

        if tenant.status != :archived do
          Mix.shell().error("✗ Tenant must be archived before deletion. Run 'mix hawkeye.tenants archive #{slug}' first.")
        else
          if confirmed || Mix.shell().yes?("Type 'DELETE' to confirm:") == "DELETE" do
            case MultiTenant.delete_tenant(tenant.id) do
              :ok ->
                Mix.shell().info("✓ Tenant permanently deleted")

              {:error, reason} ->
                Mix.shell().error("✗ Deletion failed: #{inspect(reason)}")
            end
          else
            Mix.shell().info("Deletion cancelled")
          end
        end

      {:error, :not_found} ->
        Mix.shell().error("✗ Tenant not found: #{slug}")
    end
  end

  defp migrate_tenant(slug) do
    case MultiTenant.get_tenant_by_slug(slug) do
      {:ok, tenant} ->
        Mix.shell().info("Running migrations for tenant: #{tenant.name}")

        case SchemaManager.run_migrations(tenant.id) do
          {:ok, migrations} ->
            Mix.shell().info("""
            ✓ Migrations completed

            Schema: #{tenant.schema_name}
            Applied: #{length(migrations)} migrations
            """)

          {:error, reason} ->
            Mix.shell().error("✗ Migration failed: #{inspect(reason)}")
        end

      {:error, :not_found} ->
        Mix.shell().error("✗ Tenant not found: #{slug}")
    end
  end

  defp show_statistics do
    case MultiTenant.get_tenant_statistics() do
      {:ok, stats} ->
        Mix.shell().info("""
        Tenant Statistics

        Total Tenants: #{stats.total_tenants}
        Active: #{stats.active_tenants}
        Suspended: #{stats.suspended_tenants}
        Archived: #{stats.archived_tenants}

        By Plan:
        #{format_plan_stats(stats.by_plan)}

        Schema Statistics:
        Total Schemas: #{stats.schema_statistics.total_schemas}
        """)

      {:error, reason} ->
        Mix.shell().error("✗ Failed to get statistics: #{inspect(reason)}")
    end
  end

  defp diagnose_tenant(slug) do
    case MultiTenant.get_tenant_by_slug(slug) do
      {:ok, tenant} ->
        Mix.shell().info("Running diagnostics for tenant: #{tenant.name}\n")

        # Check schema exists
        schema_exists = SchemaManager.schema_exists?(tenant.schema_name)
        Mix.shell().info("Schema exists: #{if schema_exists, do: "✓", else: "✗"} (#{tenant.schema_name})")

        # Get schema size
        case SchemaManager.get_schema_size(tenant.schema_name) do
          {:ok, size} ->
            Mix.shell().info("Schema size: #{size}")

          {:error, _} ->
            Mix.shell().info("Schema size: Unable to determine")
        end

        # Test context setting
        try do
          MultiTenant.put_tenant_context(tenant.id)
          {:ok, context_tenant} = MultiTenant.current_tenant()
          Mix.shell().info("Context setting: ✓ (#{context_tenant})")
        rescue
          _ -> Mix.shell().info("Context setting: ✗")
        end

        Mix.shell().info("\nDiagnostics complete")

      {:error, :not_found} ->
        Mix.shell().error("✗ Tenant not found: #{slug}")
    end
  end

  defp show_help do
    Mix.shell().info("""
    Multi-Tenant Management Tasks

    USAGE:
      mix hawkeye.tenants <command> [options]

    COMMANDS:
      create        Create new tenant
      list          List all tenants
      provision     Provision complete tenant infrastructure
      suspend       Suspend tenant (freeze operations)
      archive       Archive tenant (GDPR deletion workflow)
      delete        Permanently delete archived tenant
      migrate       Run migrations for tenant schema
      stats         Show tenant statistics
      diagnose      Run diagnostics for tenant
      help          Show this help

    EXAMPLES:
      mix hawkeye.tenants create --name "Acme Corp" --slug acme-corp --plan enterprise
      mix hawkeye.tenants list --status active
      mix hawkeye.tenants provision --name "GlobalCorp" --slug globalcorp --plan enterprise --email admin@global.com
      mix hawkeye.tenants suspend acme-corp
      mix hawkeye.tenants delete acme-corp --confirm

    For more information, see documentation.
    """)
  end

  ## Parsing Helpers

  defp parse_create_opts(opts) do
    parsed_name = OptionParser.parse(opts, strict: [name: :string])
                  |> elem(0)
    name = Keyword.get(parsed_name, :name)

    parsed_slug = OptionParser.parse(opts, strict: [slug: :string])
                  |> elem(0)
    slug = Keyword.get(parsed_slug, :slug)

    parsed_plan = OptionParser.parse(opts, strict: [plan: :string])
                  |> elem(0)
    plan = Keyword.get(parsed_plan, :plan, "professional")
           |> String.to_existing_atom()

    case {name, slug} do
      {nil, _} -> {:error, "--name required"}
      {_, nil} -> {:error, "--slug required"}
      {name, slug} -> {:ok, %{name: name, slug: slug, plan: plan}}
    end
  end

  defp parse_list_opts(opts) do
    {parsed, _, _} = OptionParser.parse(opts, strict: [status: :string, plan: :string])

    parsed
    |> Enum.map(fn {k, v} -> {k, String.to_existing_atom(v)} end)
  end

  defp parse_provision_opts(opts) do
    {parsed, _, _} = OptionParser.parse(opts, strict: [
      name: :string,
      slug: :string,
      plan: :string,
      email: :string
    ])

    name = Keyword.get(parsed, :name)
    slug = Keyword.get(parsed, :slug)
    email = Keyword.get(parsed, :email)
    plan = Keyword.get(parsed, :plan, "professional")

    case {name, slug, email} do
      {nil, _, _} -> {:error, "--name required"}
      {_, nil, _} -> {:error, "--slug required"}
      {_, _, nil} -> {:error, "--email required"}
      {name, slug, email} ->
        {:ok, %{
          name: name,
          slug: slug,
          plan: String.to_existing_atom(plan),
          admin_email: email,
          admin_password: generate_password()
        }}
    end
  end

  defp print_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.each(fn {field, errors} ->
      Mix.shell().error("  #{field}: #{Enum.join(errors, ", ")}")
    end)
  end

  defp format_plan_stats(by_plan) do
    by_plan
    |> Enum.map(fn {plan, count} -> "  #{plan}: #{count}" end)
    |> Enum.join("\n")
  end

  defp generate_password do
    # Generate secure random password
    :crypto.strong_rand_bytes(16)
    |> Base.encode64()
    |> String.slice(0, 20)
  end
end
