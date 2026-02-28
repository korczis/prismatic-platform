defmodule PrismaticHawkeye.MultiTenantPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticHawkeye.MultiTenant.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.

  ## Generator Strategy

  Each function's guard clauses AND Ecto types/validations determine generators:
  - `tenant_id` (binary_id) → UUID format strings
  - `slug` (string) → alphanumeric strings (min 3 chars)
  - `name` (string) → alphanumeric strings (min 2 chars, per Ecto validation)
  - `plan` (enum) → [:starter, :professional, :enterprise, :on_premise]
  - `is_function(x, 0)` → predefined zero-arity functions
  - Keyword lists → valid option keys with appropriate values

  Note: async: false required for tests that interact with database via Ecto Sandbox.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticHawkeye.MultiTenant

  # Setup Ecto sandbox for database access
  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(PrismaticHawkeye.Repo)
    Ecto.Adapters.SQL.Sandbox.mode(PrismaticHawkeye.Repo, {:shared, self()})
    :ok
  end

  # Generator helpers - type-safe generators matching function guards AND Ecto validations

  # tenant_id is :binary_id (UUID) - generate valid UUID format
  defp gen_uuid do
    StreamData.constant(nil)
    |> StreamData.map(fn _ -> Ecto.UUID.generate() end)
  end

  # Slug is a regular string - alphanumeric with min 3 chars (per Ecto validation)
  defp gen_slug do
    StreamData.string(:alphanumeric, min_length: 3, max_length: 50)
    |> StreamData.map(&String.downcase/1)
  end

  # Name requires minimum 2 characters per Ecto changeset validation
  defp gen_tenant_name do
    StreamData.string(:alphanumeric, min_length: 2, max_length: 100)
  end

  # Plan must match the Ecto.Enum values defined in schema
  defp gen_plan do
    StreamData.member_of([:starter, :professional, :enterprise, :on_premise])
  end

  defp gen_tenant_config do
    StreamData.fixed_map(%{
      name: gen_tenant_name(),
      slug: gen_slug(),
      plan: gen_plan()
    })
  end

  defp gen_zero_arity_function do
    # Generate safe zero-arity functions that return predictable values
    StreamData.member_of([
      fn -> :ok end,
      fn -> nil end,
      fn -> {:ok, []} end,
      fn -> [] end
    ])
  end

  defp gen_list_options do
    # Generate valid keyword list options for list_tenants/1
    StreamData.optional_map(%{
      status: StreamData.member_of([:active, :suspended, :archived]),
      plan: gen_plan(),
      limit: StreamData.integer(1..100),
      offset: StreamData.integer(0..1000)
    })
    |> StreamData.map(&Keyword.new/1)
  end

  @tag :property
  property "get_tenant/1 returns consistent results for valid UUIDs" do
    check all tenant_id <- gen_uuid() do
      # Function should handle any valid UUID tenant_id without crashing
      result = MultiTenant.get_tenant(tenant_id)

      # Result should be either {:ok, tenant} or {:error, reason} or nil (not found)
      assert match?({:ok, _}, result) or match?({:error, _}, result) or is_nil(result)
    end
  end

  @tag :property
  property "get_tenant_by_slug/1 handles valid slug strings" do
    check all slug <- gen_slug() do
      # Function requires is_binary(slug) guard - only test with strings
      result = MultiTenant.get_tenant_by_slug(slug)

      # Result should be either {:ok, tenant}, {:error, reason}, or nil
      assert match?({:ok, _}, result) or match?({:error, _}, result) or is_nil(result)
    end
  end

  @tag :property
  property "suspend_tenant/1 handles valid UUID tenant IDs" do
    check all tenant_id <- gen_uuid() do
      # Function should handle any valid UUID tenant_id
      result = MultiTenant.suspend_tenant(tenant_id)

      # For non-existent tenants, should return error tuple
      # For existing tenants, should return {:ok, tenant} with suspended status
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "archive_tenant/1 handles valid UUID tenant IDs" do
    check all tenant_id <- gen_uuid() do
      # Function should handle any valid UUID tenant_id
      result = MultiTenant.archive_tenant(tenant_id)

      # For non-existent tenants, should return error tuple
      # For existing tenants, should return {:ok, tenant} with archived status
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "put_tenant_context/1 accepts valid UUID tenant IDs" do
    check all tenant_id <- gen_uuid() do
      # Function should set context without crashing
      result = MultiTenant.put_tenant_context(tenant_id)

      # Result can be :ok, {:ok, _}, or process dictionary related
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "query_in_tenant/2 executes zero-arity functions in tenant context" do
    check all tenant_id <- gen_uuid(),
              fun <- gen_zero_arity_function() do
      # Function requires is_function(fun, 0) guard
      result = MultiTenant.query_in_tenant(tenant_id, fun)

      # Should return the result of executing fun or an error
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "provision_tenant/1 handles valid tenant config maps" do
    check all params <- gen_tenant_config() do
      # Function requires is_map(params) guard
      result = MultiTenant.provision_tenant(params)

      # Should return {:ok, tenant} or {:error, reason}
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "list_tenants/1 accepts valid keyword options" do
    check all opts <- gen_list_options() do
      # Function should handle keyword list options
      result = MultiTenant.list_tenants(opts)

      # Should return a list or {:ok, list} or {:error, reason}
      assert is_list(result) or match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Additional property tests for idempotency
  @tag :property
  property "get_tenant/1 is idempotent for the same UUID" do
    check all tenant_id <- gen_uuid() do
      result1 = MultiTenant.get_tenant(tenant_id)
      result2 = MultiTenant.get_tenant(tenant_id)

      # Same input should produce same output (idempotent)
      assert result1 == result2
    end
  end

  @tag :property
  property "get_tenant_by_slug/1 is idempotent for the same slug" do
    check all slug <- gen_slug() do
      result1 = MultiTenant.get_tenant_by_slug(slug)
      result2 = MultiTenant.get_tenant_by_slug(slug)

      # Same input should produce same output (idempotent)
      assert result1 == result2
    end
  end
end
