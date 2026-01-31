defmodule PrismaticApi.Spec.ApiSpecTest do
  use ExUnit.Case

  alias PrismaticApi.Spec.ApiSpec
  alias OpenApiSpex.OpenApi

  describe "spec/0" do
    test "returns a valid OpenApi struct" do
      # Ensure the registry is running (may be started by application)
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert %OpenApi{} = spec
      assert spec.openapi == "3.0.3"
    end

    test "has required info fields" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert spec.info.title == "Prismatic Platform API"
      assert spec.info.version == "1.0.0"
      assert is_binary(spec.info.description)
      assert String.length(spec.info.description) > 100
    end

    test "has server definitions" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert length(spec.servers) >= 1
      assert Enum.any?(spec.servers, fn s -> String.contains?(s.url, "localhost:4004") end)
    end

    test "has security schemes defined" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert Map.has_key?(spec.components.securitySchemes, "BearerAuth")
      assert Map.has_key?(spec.components.securitySchemes, "SessionAuth")
    end

    test "has common schemas defined" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert Map.has_key?(spec.components.schemas, "SuccessResponse")
      assert Map.has_key?(spec.components.schemas, "ErrorResponse")
      assert Map.has_key?(spec.components.schemas, "HealthResponse")
    end

    test "has default security requirements" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert length(spec.security) > 0
    end

    test "has external documentation link" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      assert spec.externalDocs.url
      assert spec.externalDocs.description
    end

    test "paths are generated from endpoints" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      # paths should be a map (even if empty when no modules discovered)
      assert is_map(spec.paths)
    end

    test "tags are generated from endpoints" do
      start_registry_if_needed()

      spec = ApiSpec.spec()

      # tags should be a list (even if empty)
      assert is_list(spec.tags)
    end
  end

  describe "version/0" do
    test "returns the API version" do
      assert "1.0.0" = ApiSpec.version()
    end
  end

  # Helper to ensure registry is available for tests
  defp start_registry_if_needed do
    case Process.whereis(PrismaticApi.Discovery.Registry) do
      nil ->
        # Try to start the registry GenServer
        try do
          {:ok, _} = PrismaticApi.Discovery.Registry.start_link([])
        rescue
          _ -> :ok
        catch
          _, _ -> :ok
        end

      _pid ->
        :ok
    end
  end
end
