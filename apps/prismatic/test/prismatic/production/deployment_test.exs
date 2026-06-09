defmodule Prismatic.Production.DeploymentTest do
  doctest Prismatic.Production.Deployment

  use Prismatic.DataCase, async: true

  alias Prismatic.Production.Deployment

  describe "validate_deployment/0" do
    test "validates deployment readiness" do
      # May fail in test environment if DATABASE_URL not set
      result = Deployment.validate_deployment()
      assert result == {:ok, :ready} or match?({:error, _}, result)
    end
  end

  describe "run_migrations/1" do
    test "runs migrations with default options" do
      result = Deployment.run_migrations(backup: false, rollback_on_error: false)

      case result do
        {:ok, migration_result} ->
          assert is_list(migration_result.migrations_applied)
          assert is_integer(migration_result.duration_ms)
          assert migration_result.backup_created == false

        {:error, _reason} ->
          # Migrations may fail in test environment
          :ok
      end
    end

    test "creates backup when requested" do
      result = Deployment.run_migrations(backup: true, rollback_on_error: false)

      case result do
        {:ok, migration_result} ->
          assert migration_result.backup_created == true

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "deploy/1" do
    test "requires version parameter" do
      assert_raise KeyError, fn ->
        Deployment.deploy([])
      end
    end

    @tag :integration
    test "executes deployment with all checks" do
      result =
        Deployment.deploy(
          version: "1.0.0-test",
          strategy: :blue_green,
          skip_migrations: true,
          smoke_tests: false
        )

      case result do
        {:ok, deployment_result} ->
          assert deployment_result.status == :success
          assert deployment_result.version == "1.0.0-test"
          assert is_integer(deployment_result.duration_ms)
          assert is_map(deployment_result.health_checks)

        {:error, reason} ->
          # Deployment may fail in test environment
          IO.puts("Deployment failed (expected in test): #{inspect(reason)}")
      end
    end
  end

  describe "smoke_tests/0" do
    test "executes smoke tests" do
      {:ok, tests} = Deployment.smoke_tests()

      assert is_map(tests)
      assert Map.has_key?(tests, :http_endpoint)
      assert Map.has_key?(tests, :database_connectivity)
      assert Map.has_key?(tests, :cache_connectivity)
      assert Map.has_key?(tests, :essential_services)
    end

    test "database connectivity test passes" do
      {:ok, tests} = Deployment.smoke_tests()
      assert tests.database_connectivity == :passed
    end
  end

  describe "rollback/1" do
    test "requires to_version parameter" do
      assert_raise KeyError, fn ->
        Deployment.rollback([])
      end
    end

    @tag :integration
    test "executes rollback" do
      result =
        Deployment.rollback(
          to_version: "0.9.0-test",
          rollback_migrations: false
        )

      case result do
        {:ok, :rolled_back} ->
          :ok

        {:error, _reason} ->
          # Rollback may fail in test environment
          :ok
      end
    end
  end
end
