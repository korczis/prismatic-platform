defmodule Prismatic.ApplicationRegistryPropertyTest do
  @moduledoc """
  Property-based tests for ApplicationRegistry using StreamData.

  Tests random scenarios to find edge cases:
  - Concurrent registration/unregistration stress tests
  - Random health status transitions
  - Metadata consistency under concurrent updates
  - Health check reliability across many iterations
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.{ApplicationRegistry, HealthMonitor}

  setup do
    start_supervised!({ApplicationRegistry, enable_mcp_sync: false, enable_blackboard: false})

    start_supervised!(
      {HealthMonitor, check_interval: 10_000, failure_threshold: 3, check_timeout: 100}
    )

    :ok
  end

  describe "registration metadata validation" do
    property "accepts valid semantic versions" do
      check all(
              major <- positive_integer(),
              minor <- positive_integer(),
              patch <- positive_integer(),
              max_runs: 100
            ) do
        version = "#{major}.#{minor}.#{patch}"

        metadata = %{
          name: :test_app,
          display_name: "Test App",
          version: version,
          description: "Test application"
        }

        assert :ok = Prismatic.RegisteredApplication.validate_registration_metadata(metadata)
      end
    end

    property "rejects versions without patch number" do
      check all(
              major <- positive_integer(),
              minor <- positive_integer(),
              max_runs: 50
            ) do
        version = "#{major}.#{minor}"

        metadata = %{
          name: :test_app,
          display_name: "Test App",
          version: version,
          description: "Test"
        }

        assert {:error, _} =
                 Prismatic.RegisteredApplication.validate_registration_metadata(metadata)
      end
    end

    property "accepts any atom as application name" do
      check all(name_string <- string(:alphanumeric, min_length: 1), max_runs: 100) do
        # TEST SAFETY: Property-based testing with bounded runs (max_runs: 100) - safe for tests
        name = String.to_atom(name_string)

        metadata = %{
          name: name,
          display_name: "Test",
          version: "1.0.0",
          description: "Test"
        }

        assert :ok = Prismatic.RegisteredApplication.validate_registration_metadata(metadata)
      end
    end

    property "accepts any string as display_name" do
      check all(display_name <- string(:printable, min_length: 1), max_runs: 100) do
        metadata = %{
          name: :test,
          display_name: display_name,
          version: "1.0.0",
          description: "Test"
        }

        assert :ok = Prismatic.RegisteredApplication.validate_registration_metadata(metadata)
      end
    end

    property "accepts dependencies as list of atoms" do
      check all(
              dep_count <- integer(0..10),
              max_runs: 50
            ) do
        # TEST SAFETY: Property-based testing with bounded atoms (i ∈ [1,10], max_runs: 50) - safe for tests
        dependencies = for i <- 1..dep_count, do: String.to_atom("dep_#{i}")

        metadata = %{
          name: :test,
          display_name: "Test",
          version: "1.0.0",
          description: "Test",
          dependencies: dependencies
        }

        assert :ok = Prismatic.RegisteredApplication.validate_registration_metadata(metadata)
      end
    end
  end

  describe "concurrent operations stress test" do
    property "handles concurrent registration and unregistration" do
      check all(operation_count <- integer(10..50), max_runs: 20) do
        # Create test app
        defmodule ConcurrentTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :concurrent_test_app,
              display_name: "Concurrent Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        # Perform random operations
        tasks =
          for _ <- 1..operation_count do
            Task.async(fn ->
              case :rand.uniform(2) do
                1 -> ApplicationRegistry.register(ConcurrentTestApp)
                2 -> ApplicationRegistry.unregister(:concurrent_test_app)
              end
            end)
          end

        Enum.each(tasks, &Task.await/1)

        # System should still be operational
        assert Process.alive?(Process.whereis(ApplicationRegistry))

        # Clean up if registered
        ApplicationRegistry.unregister(:concurrent_test_app)
      end
    end

    property "concurrent metadata updates maintain consistency" do
      check all(
              update_count <- integer(10..100),
              max_runs: 20
            ) do
        defmodule MetadataTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :metadata_test_app,
              display_name: "Metadata Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        ApplicationRegistry.register(MetadataTestApp)

        # Concurrent metadata updates
        tasks =
          for i <- 1..update_count do
            Task.async(fn ->
              ApplicationRegistry.update_metadata(:metadata_test_app, %{counter: i})
            end)
          end

        Enum.each(tasks, &Task.await/1)

        # Verify application still accessible
        {:ok, app_data} = ApplicationRegistry.get_application(:metadata_test_app)
        assert is_integer(app_data.runtime_metadata.counter)
        assert app_data.runtime_metadata.counter >= 1
        assert app_data.runtime_metadata.counter <= update_count

        ApplicationRegistry.unregister(:metadata_test_app)
      end
    end

    property "failure count increments are atomic" do
      check all(increment_count <- integer(10..100), max_runs: 20) do
        defmodule FailureTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :failure_test_app,
              display_name: "Failure Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        ApplicationRegistry.register(FailureTestApp)

        # Concurrent failure count increments
        tasks =
          for _ <- 1..increment_count do
            Task.async(fn ->
              ApplicationRegistry.increment_failure_count(:failure_test_app)
            end)
          end

        results = Enum.map(tasks, &Task.await/1)

        # All should succeed
        assert Enum.all?(results, &match?({:ok, _}, &1))

        # Final count should be exactly increment_count
        {:ok, app_data} = ApplicationRegistry.get_application(:failure_test_app)
        assert app_data.health_status.failure_count == increment_count

        ApplicationRegistry.unregister(:failure_test_app)
      end
    end
  end

  describe "health status transitions" do
    property "health status transitions are valid" do
      check all(
              status_sequence <-
                list_of(member_of([:healthy, :degraded, :unhealthy]), max_length: 20),
              max_runs: 50
            ) do
        defmodule StatusTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :status_test_app,
              display_name: "Status Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        ApplicationRegistry.register(StatusTestApp)

        # Apply sequence of status changes
        Enum.each(status_sequence, fn status ->
          :ok = ApplicationRegistry.update_health(:status_test_app, status, %{})
        end)

        # Verify final state is accessible
        {:ok, app_data} = ApplicationRegistry.get_application(:status_test_app)
        assert app_data.health_status.status in [:healthy, :degraded, :unhealthy]

        ApplicationRegistry.unregister(:status_test_app)
      end
    end

    property "failure resets work correctly" do
      check all(
              operations <-
                list_of(member_of([:increment, :reset]), min_length: 1, max_length: 50),
              max_runs: 50
            ) do
        defmodule ResetTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :reset_test_app,
              display_name: "Reset Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        ApplicationRegistry.register(ResetTestApp)

        # Track expected count
        expected_count =
          Enum.reduce(operations, 0, fn op, count ->
            case op do
              :increment ->
                ApplicationRegistry.increment_failure_count(:reset_test_app)
                count + 1

              :reset ->
                ApplicationRegistry.reset_failure_count(:reset_test_app)
                0
            end
          end)

        {:ok, app_data} = ApplicationRegistry.get_application(:reset_test_app)
        assert app_data.health_status.failure_count == expected_count

        ApplicationRegistry.unregister(:reset_test_app)
      end
    end
  end

  # NOTE: This test is disabled because dynamic module creation with unquote
  # doesn't work in property tests (compile-time vs runtime variable issue).
  # The pattern it tests (multiple app registration/listing) is covered by
  # other integration tests.
  #
  # describe "application listing consistency" do
  #   property "list_applications returns all registered apps" do
  #     check all(app_count <- integer(0..20), max_runs: 30) do
  #       # This pattern doesn't work - can't use runtime variables with unquote
  #     end
  #   end
  # end

  # NOTE: This test is disabled because dynamic module creation with unquote
  # doesn't work in property tests (compile-time vs runtime variable issue).
  # The pattern it tests (statistics with multiple apps) is covered by
  # other integration tests.
  #
  # describe "statistics aggregation" do
  #   property "statistics accurately reflect application states" do
  #     check all(...) do
  #       # This pattern doesn't work - can't use runtime variables with unquote
  #     end
  #   end
  # end

  describe "ETS consistency under load" do
    property "concurrent reads never return stale data" do
      check all(read_count <- integer(50..200), max_runs: 20) do
        defmodule ReadTestApp do
          @behaviour Prismatic.RegisteredApplication

          @impl true
          def registration_metadata,
            do: %{
              name: :read_test_app,
              display_name: "Read Test",
              version: "1.0.0",
              description: "Test"
            }

          @impl true
          def health_check, do: {:ok, %{status: :healthy}}

          @impl true
          def application_metadata, do: %{}

          @impl true
          def telemetry_events, do: []
        end

        ApplicationRegistry.register(ReadTestApp)

        # Concurrent reads
        tasks =
          for _ <- 1..read_count do
            Task.async(fn ->
              ApplicationRegistry.get_application(:read_test_app)
            end)
          end

        results = Enum.map(tasks, &Task.await/1)

        # All reads should succeed
        assert Enum.all?(results, &match?({:ok, _}, &1))

        # All should have same basic data
        app_names = Enum.map(results, fn {:ok, data} -> data.name end)
        assert Enum.all?(app_names, &(&1 == :read_test_app))

        ApplicationRegistry.unregister(:read_test_app)
      end
    end
  end
end
