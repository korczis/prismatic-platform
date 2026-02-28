defmodule Prismatic.RegisteredApplicationTest do
  @moduledoc """
  Comprehensive tests for RegisteredApplication behaviour.

  Tests cover:
  - Behaviour callback validation
  - Metadata schema validation
  - Health result validation
  - Example implementations
  - Error cases
  """

  use ExUnit.Case, async: true

  alias Prismatic.RegisteredApplication

  # Valid implementation example
  defmodule ValidApp do
    @behaviour RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :valid_app,
        display_name: "Valid Application",
        version: "1.2.3",
        description: "A valid test application",
        category: :core,
        dependencies: [:database],
        tags: ["test", "example"],
        capabilities: ["data_processing"],
        contact: %{team: "Platform", email: "team@example.com"},
        repository: "https://github.com/example/app"
      }
    end

    @impl true
    def health_check do
      {:ok, %{status: :healthy, latency_ms: 10, details: %{connections: 5}}}
    end

    @impl true
    def application_metadata do
      %{
        processes: 42,
        memory_mb: 128.5,
        uptime_seconds: 3600,
        connections: 100,
        queue_size: 50,
        throughput: 1000.5,
        error_rate: 0.01
      }
    end

    @impl true
    def telemetry_events do
      [
        [:valid_app, :request, :start],
        [:valid_app, :request, :stop],
        [:valid_app, :request, :exception],
        [:valid_app, :worker, :processing]
      ]
    end
  end

  # Minimal valid implementation
  defmodule MinimalApp do
    @behaviour RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :minimal_app,
        display_name: "Minimal App",
        version: "1.0.0",
        description: "Minimal required fields only"
      }
    end

    @impl true
    def health_check do
      {:ok, %{status: :healthy}}
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  describe "validate_registration_metadata/1" do
    test "accepts valid complete metadata" do
      metadata = ValidApp.registration_metadata()
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "accepts minimal valid metadata" do
      metadata = MinimalApp.registration_metadata()
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects metadata missing name" do
      metadata = %{
        display_name: "Test",
        version: "1.0.0",
        description: "Test app"
      }

      assert {:error, "Missing required field: name"} =
               RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects metadata missing display_name" do
      metadata = %{
        name: :test,
        version: "1.0.0",
        description: "Test app"
      }

      assert {:error, "Missing required field: display_name"} =
               RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects metadata missing version" do
      metadata = %{
        name: :test,
        display_name: "Test",
        description: "Test app"
      }

      assert {:error, "Missing required field: version"} =
               RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects metadata missing description" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "1.0.0"
      }

      assert {:error, "Missing required field: description"} =
               RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects non-atom name" do
      metadata = %{
        name: "not_an_atom",
        display_name: "Test",
        version: "1.0.0",
        description: "Test"
      }

      assert {:error, error} =
               RegisteredApplication.validate_registration_metadata(metadata)

      assert error =~ "Invalid type for field name"
    end

    test "rejects non-string display_name" do
      metadata = %{
        name: :test,
        display_name: :not_a_string,
        version: "1.0.0",
        description: "Test"
      }

      assert {:error, error} =
               RegisteredApplication.validate_registration_metadata(metadata)

      assert error =~ "Invalid type for field display_name"
    end

    test "rejects non-string version" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: 123,
        description: "Test"
      }

      assert {:error, "Version must be a string"} =
               RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "rejects invalid semantic version format" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "invalid",
        description: "Test"
      }

      assert {:error, error} =
               RegisteredApplication.validate_registration_metadata(metadata)

      assert error =~ "semantic versioning"
    end

    test "accepts semantic version with pre-release" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "1.0.0-beta.1",
        description: "Test"
      }

      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "accepts semantic version with build metadata" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "1.0.0+build.123",
        description: "Test"
      }

      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end
  end

  describe "validate_health_result/1" do
    test "accepts healthy result with status" do
      result = {:ok, %{status: :healthy}}
      assert :ok = RegisteredApplication.validate_health_result(result)
    end

    test "accepts degraded result" do
      result = {:ok, %{status: :degraded, reason: "slow"}}
      assert :ok = RegisteredApplication.validate_health_result(result)
    end

    test "accepts unhealthy result" do
      result = {:ok, %{status: :unhealthy, details: "database down"}}
      assert :ok = RegisteredApplication.validate_health_result(result)
    end

    test "accepts error tuple" do
      result = {:error, "Service unavailable"}
      assert :ok = RegisteredApplication.validate_health_result(result)
    end

    test "rejects result missing status field" do
      result = {:ok, %{latency_ms: 10}}

      assert {:error, error} = RegisteredApplication.validate_health_result(result)
      assert error =~ "missing :status field"
    end

    test "rejects result with invalid status" do
      result = {:ok, %{status: :invalid_status}}

      assert {:error, error} = RegisteredApplication.validate_health_result(result)
      assert error =~ "Invalid health status"
    end

    test "rejects non-tuple result" do
      result = "invalid"

      assert {:error, error} = RegisteredApplication.validate_health_result(result)
      assert error =~ "Invalid health result format"
    end

    test "rejects {:ok, non_map}" do
      result = {:ok, "not a map"}

      assert {:error, error} = RegisteredApplication.validate_health_result(result)
      assert error =~ "Invalid health result format"
    end
  end

  describe "registration_metadata/0 callback" do
    test "ValidApp provides complete metadata" do
      metadata = ValidApp.registration_metadata()

      assert metadata.name == :valid_app
      assert metadata.display_name == "Valid Application"
      assert metadata.version == "1.2.3"
      assert metadata.description == "A valid test application"
      assert metadata.category == :core
      assert metadata.dependencies == [:database]
      assert metadata.tags == ["test", "example"]
      assert metadata.capabilities == ["data_processing"]
      assert metadata.contact.team == "Platform"
      assert metadata.repository == "https://github.com/example/app"
    end

    test "MinimalApp provides required fields only" do
      metadata = MinimalApp.registration_metadata()

      assert metadata.name == :minimal_app
      assert metadata.display_name == "Minimal App"
      assert metadata.version == "1.0.0"
      assert metadata.description == "Minimal required fields only"
      refute Map.has_key?(metadata, :category)
      refute Map.has_key?(metadata, :dependencies)
    end
  end

  describe "health_check/0 callback" do
    test "ValidApp returns comprehensive health data" do
      {:ok, health} = ValidApp.health_check()

      assert health.status == :healthy
      assert health.latency_ms == 10
      assert health.details.connections == 5
    end

    test "MinimalApp returns minimal health data" do
      {:ok, health} = MinimalApp.health_check()

      assert health.status == :healthy
      refute Map.has_key?(health, :latency_ms)
    end

    test "health check can return error" do
      defmodule FailingApp do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata,
          do: %{
            name: :failing,
            display_name: "Failing",
            version: "1.0.0",
            description: "Test"
          }

        @impl true
        def health_check, do: {:error, "Database connection failed"}

        @impl true
        def application_metadata, do: %{}

        @impl true
        def telemetry_events, do: []
      end

      assert {:error, reason} = FailingApp.health_check()
      assert reason == "Database connection failed"
    end
  end

  describe "application_metadata/0 callback" do
    test "ValidApp provides comprehensive runtime metadata" do
      metadata = ValidApp.application_metadata()

      assert metadata.processes == 42
      assert metadata.memory_mb == 128.5
      assert metadata.uptime_seconds == 3600
      assert metadata.connections == 100
      assert metadata.queue_size == 50
      assert metadata.throughput == 1000.5
      assert metadata.error_rate == 0.01
    end

    test "MinimalApp provides empty metadata" do
      metadata = MinimalApp.application_metadata()
      assert metadata == %{}
    end

    test "metadata can include custom fields" do
      defmodule CustomMetadataApp do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata,
          do: %{
            name: :custom,
            display_name: "Custom",
            version: "1.0.0",
            description: "Test"
          }

        @impl true
        def health_check, do: {:ok, %{status: :healthy}}

        @impl true
        def application_metadata do
          %{
            custom_field: "value",
            nested: %{data: "here"}
          }
        end

        @impl true
        def telemetry_events, do: []
      end

      metadata = CustomMetadataApp.application_metadata()
      assert metadata.custom_field == "value"
      assert metadata.nested.data == "here"
    end
  end

  describe "telemetry_events/0 callback" do
    test "ValidApp provides standard event list" do
      events = ValidApp.telemetry_events()

      assert length(events) == 4
      assert [:valid_app, :request, :start] in events
      assert [:valid_app, :request, :stop] in events
      assert [:valid_app, :request, :exception] in events
      assert [:valid_app, :worker, :processing] in events
    end

    test "MinimalApp provides empty event list" do
      events = MinimalApp.telemetry_events()
      assert events == []
    end

    test "telemetry events follow naming convention" do
      events = ValidApp.telemetry_events()

      Enum.each(events, fn event ->
        assert is_list(event)
        assert length(event) >= 2
        assert is_atom(List.first(event))
      end)
    end
  end

  describe "behaviour contract enforcement" do
    test "module must implement all required callbacks" do
      # This should not compile if callbacks are missing
      assert Code.ensure_loaded?(ValidApp)
      assert Code.ensure_loaded?(MinimalApp)
    end

    test "optional callbacks can be omitted" do
      defmodule NoOptionalCallbacks do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata,
          do: %{
            name: :no_optional,
            display_name: "No Optional",
            version: "1.0.0",
            description: "Test"
          }

        @impl true
        def health_check, do: {:ok, %{status: :healthy}}

        # Optional callbacks omitted
      end

      # Should still compile successfully
      assert Code.ensure_loaded?(NoOptionalCallbacks)
    end
  end

  describe "real-world usage patterns" do
    test "database-backed application" do
      defmodule DatabaseApp do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata do
          %{
            name: :database_app,
            display_name: "Database Application",
            version: "2.0.0",
            description: "Application using PostgreSQL",
            category: :infrastructure,
            dependencies: [:postgres, :connection_pool]
          }
        end

        @impl true
        def health_check do
          # Simulate database ping
          case :rand.uniform(10) do
            n when n > 8 -> {:error, "Database timeout"}
            n when n > 6 -> {:ok, %{status: :degraded, latency_ms: 200}}
            _ -> {:ok, %{status: :healthy, latency_ms: 15}}
          end
        end

        @impl true
        def application_metadata do
          %{
            connections: 50,
            pool_size: 100,
            active_queries: 5
          }
        end

        @impl true
        def telemetry_events do
          [
            [:database_app, :query, :start],
            [:database_app, :query, :stop],
            [:database_app, :connection, :checkout],
            [:database_app, :connection, :checkin]
          ]
        end
      end

      metadata = DatabaseApp.registration_metadata()
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)

      {:ok, health} = DatabaseApp.health_check()
      assert :ok = RegisteredApplication.validate_health_result({:ok, health})
    end

    test "worker application" do
      defmodule WorkerApp do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata do
          %{
            name: :worker_app,
            display_name: "Background Worker",
            version: "1.5.0",
            description: "Processes background jobs",
            category: :worker,
            dependencies: [:queue, :storage]
          }
        end

        @impl true
        def health_check do
          {:ok,
           %{
             status: :healthy,
             queue_length: 100,
             workers_active: 10,
             workers_idle: 5
           }}
        end

        @impl true
        def application_metadata do
          %{
            jobs_processed: 10_000,
            jobs_failed: 50,
            average_duration_ms: 250
          }
        end

        @impl true
        def telemetry_events do
          [
            [:worker_app, :job, :start],
            [:worker_app, :job, :stop],
            [:worker_app, :job, :exception]
          ]
        end
      end

      metadata = WorkerApp.registration_metadata()
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "api service application" do
      defmodule APIService do
        @behaviour RegisteredApplication

        @impl true
        def registration_metadata do
          %{
            name: :api_service,
            display_name: "REST API Service",
            version: "3.2.1",
            description: "Public REST API endpoints",
            category: :service,
            tags: ["api", "rest", "public"],
            capabilities: ["data_query", "data_mutation"]
          }
        end

        @impl true
        def health_check do
          {:ok,
           %{
             status: :healthy,
             requests_per_second: 500,
             p95_latency_ms: 150,
             error_rate: 0.005
           }}
        end

        @impl true
        def application_metadata do
          %{
            total_requests: 1_000_000,
            cache_hit_ratio: 0.85,
            rate_limit_hits: 1000
          }
        end

        @impl true
        def telemetry_events do
          [
            [:api_service, :request, :start],
            [:api_service, :request, :stop],
            [:api_service, :request, :exception],
            [:api_service, :auth, :success],
            [:api_service, :auth, :failure]
          ]
        end
      end

      metadata = APIService.registration_metadata()
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
      assert metadata.category == :service
      assert "api" in metadata.tags
    end
  end

  describe "edge cases and error handling" do
    test "handles metadata with extra fields" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "1.0.0",
        description: "Test",
        extra_field: "should be ignored",
        another_field: 123
      }

      # Should accept extra fields
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "validates version with leading v" do
      metadata = %{
        name: :test,
        display_name: "Test",
        version: "v1.0.0",
        description: "Test"
      }

      # Should accept version with leading v
      assert :ok = RegisteredApplication.validate_registration_metadata(metadata)
    end

    test "health result can include arbitrary metadata" do
      result = {:ok, %{status: :healthy, custom_field: "value", nested: %{data: 123}}}
      assert :ok = RegisteredApplication.validate_health_result(result)
    end

    test "error result can be any term" do
      assert :ok = RegisteredApplication.validate_health_result({:error, "string error"})
      assert :ok = RegisteredApplication.validate_health_result({:error, :atom_error})

      assert :ok =
               RegisteredApplication.validate_health_result({:error, %{reason: "complex"}})

      assert :ok = RegisteredApplication.validate_health_result({:error, {:tuple, "error"}})
    end
  end
end
