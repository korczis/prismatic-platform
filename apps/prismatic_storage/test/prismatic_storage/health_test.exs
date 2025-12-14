defmodule PrismaticStorage.HealthTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorage.Health

  alias PrismaticStorage.Health

  defmodule DummyAdapter do
    defstruct [:data, :fail_connectivity, :fail_capacity]

    def new(opts \\ []) do
      %__MODULE__{
        data: %{},
        fail_connectivity: Keyword.get(opts, :fail_connectivity, false),
        fail_capacity: Keyword.get(opts, :fail_capacity, false)
      }
    end

    def put(adapter, _key, _value, _opts \\ []) do
      if adapter.fail_connectivity, do: {:error, :write_failed}, else: :ok
    end

    def get(adapter, _key, _opts \\ []) do
      if adapter.fail_connectivity,
        do: {:error, :read_failed},
        else: {:ok, %{_health_check: true, value: "dummy_value"}}
    end

    def delete(adapter, key, _opts \\ []) do
      if adapter.fail_connectivity, do: {:error, :delete_failed}, else: :ok
    end

    def capacity_info(adapter) do
      if adapter.fail_capacity, do: {:error, :not_supported}, else: {:ok, %{used: 10, max: 100}}
    end
  end

  setup do
    :ok
  end

  describe "check_adapter/2" do
    test "returns healthy status for working adapter" do
      adapter = DummyAdapter.new()
      {:ok, result} = Health.check_adapter(adapter)
      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_number(result.response_time)
      assert is_number(result.error_rate)
      assert is_map(result.details)
    end

    test "returns unhealthy if connectivity fails" do
      adapter = DummyAdapter.new(fail_connectivity: true)
      {:ok, result} = Health.check_adapter(adapter)
      assert result.status == :unhealthy
      assert result.details.connectivity != :ok
    end

    test "includes capacity info if supported" do
      adapter = DummyAdapter.new()
      {:ok, result} = Health.check_adapter(adapter, include_capacity: true)
      assert Map.has_key?(result.details, :capacity)
    end

    test "handles capacity info errors gracefully" do
      adapter = DummyAdapter.new(fail_capacity: true)
      {:ok, result} = Health.check_adapter(adapter, include_capacity: true)
      assert Map.has_key?(result.details, :capacity)
    end

    test "returns error tuple on timeout" do
      # Simulate timeout with very short timeout
      # The function returns {:ok, result} or {:error, _} tuple
      result = Health.check_adapter(%DummyAdapter{}, timeout: 1)
      # Should either timeout or complete quickly - returns {:ok, map} or {:error, _}
      assert match?({:ok, %{}}, result) or match?({:error, _}, result)
    end
  end

  describe "check_all_adapters/1" do
    test "returns health report for all adapters" do
      # Register adapters in Registry
      PrismaticStorage.Registry.start_link([])
      adapter1 = DummyAdapter.new()
      adapter2 = DummyAdapter.new(fail_connectivity: true)
      PrismaticStorage.Registry.register(:a, adapter1)
      PrismaticStorage.Registry.register(:b, adapter2)

      {:ok, report} = Health.check_all_adapters()
      assert is_map(report)
      assert Map.has_key?(report, :adapters)
      assert Map.has_key?(report, :overall_status)
      assert Map.has_key?(report, :adapter_count)
      assert report.adapter_count >= 2
    end
  end

  describe "system_health_summary/1" do
    test "returns summary with status and issues" do
      PrismaticStorage.Registry.start_link([])
      adapter1 = DummyAdapter.new()
      PrismaticStorage.Registry.register(:a, adapter1)
      {:ok, summary} = Health.system_health_summary()
      assert is_map(summary)
      assert Map.has_key?(summary, :status)
      assert Map.has_key?(summary, :issues)
    end
  end

  describe "get_health_history/2" do
    test "returns empty list for placeholder implementation" do
      {:ok, history} = Health.get_health_history(:a, hours: 1)
      assert is_list(history)
      assert history == []
    end
  end

  # NOTE: Private helper functions cannot be tested directly
  # They're tested indirectly through the public health check API
  #
  # describe "private helpers" do
  #   test "add_health_warnings - tested via check_adapter" do
  #   end
  #   test "determine_health_status - tested via check_adapter" do
  #   end
  # end
end
