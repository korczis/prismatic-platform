defmodule PrismaticCore.TestHelpers do
  @moduledoc """
  Shared test helpers and utilities for PrismaticCore tests.

  This module provides common test fixtures, data generators, and
  assertion helpers used across all test suites.
  """

  @doc """
  Generates a random string of specified length.
  """
  @spec random_string(non_neg_integer()) :: String.t()
  def random_string(length \\ 10) do
    :crypto.strong_rand_bytes(length)
    |> Base.url_encode64()
    |> binary_part(0, length)
  end

  @doc """
  Generates a valid UUID string.
  """
  @spec random_uuid() :: String.t()
  def random_uuid do
    Ecto.UUID.generate()
  end

  @doc """
  Waits for a condition to become true within a timeout.
  """
  @spec wait_until(function(), non_neg_integer()) :: :ok | :timeout
  def wait_until(fun, timeout \\ 1000) do
    wait_until(fun, timeout, System.monotonic_time(:millisecond))
  end

  defp wait_until(fun, timeout, start_time) do
    if fun.() do
      :ok
    else
      now = System.monotonic_time(:millisecond)

      if now - start_time >= timeout do
        :timeout
      else
        Process.sleep(10)
        wait_until(fun, timeout, start_time)
      end
    end
  end

  @doc """
  Captures log messages during function execution.
  """
  defmacro capture_log(fun) do
    quote do
      ExUnit.CaptureLog.capture_log(unquote(fun))
    end
  end

  @doc """
  Generates a random LLM provider.
  """
  @spec random_provider() :: atom()
  def random_provider do
    Enum.random([:openai, :anthropic, :ollama, :lmstudio])
  end

  @doc """
  Generates a random memory policy type.
  """
  @spec random_memory_type() :: atom()
  def random_memory_type do
    Enum.random([:none, :short, :long, :vector, :episodic])
  end

  @doc """
  Generates valid LLM agent attributes.
  """
  @spec valid_agent_attrs(map()) :: map()
  def valid_agent_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        name: "Test Agent #{random_string(5)}",
        description: "Test agent description",
        provider: :openai,
        model: "gpt-4",
        system_prompt: "You are a helpful assistant.",
        memory_policy: %{type: :short, max_tokens: 2000},
        provider_config: %{temperature: 0.7},
        is_active: true,
        metadata: %{}
      },
      overrides
    )
  end

  @doc """
  Generates valid storage adapter attributes.
  """
  @spec valid_adapter_attrs(map()) :: map()
  def valid_adapter_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        name: "Test Adapter #{random_string(5)}",
        type: :ets,
        config: %{table_name: "test_table"},
        is_active: true,
        metadata: %{}
      },
      overrides
    )
  end

  @doc """
  Generates valid agent registry attributes.
  """
  @spec valid_registry_attrs(map()) :: map()
  def valid_registry_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        agent_id: random_uuid(),
        name: "Test Registry Agent",
        type: "coordinator",
        capabilities: ["search", "analyze"],
        status: :idle,
        metadata: %{}
      },
      overrides
    )
  end

  @doc """
  Generates valid agent execution attributes.
  """
  @spec valid_execution_attrs(map()) :: map()
  def valid_execution_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        agent_id: random_uuid(),
        task_id: random_uuid(),
        task_type: "osint_analysis",
        input: %{target: "example.com"},
        status: :pending,
        metadata: %{}
      },
      overrides
    )
  end

  # Creates a mock storage adapter for testing.
  defmodule MockStorageAdapter do
    @moduledoc """
    Mock storage adapter for testing purposes.
    """
    @behaviour PrismaticCore.Behaviour.Storage

    def init do
      Agent.start_link(fn -> %{} end, name: __MODULE__)
    end

    def cleanup do
      case Process.whereis(__MODULE__) do
        nil -> :ok
        pid when is_pid(pid) ->
          try do
            Agent.stop(__MODULE__)
          catch
            :exit, _ -> :ok
          end
      end
    end

    @impl true
    def get(_adapter, key) do
      case Agent.get(__MODULE__, &Map.get(&1, key)) do
        nil -> {:error, :not_found}
        value -> {:ok, value}
      end
    end

    @impl true
    def put(_adapter, key, value) do
      Agent.update(__MODULE__, &Map.put(&1, key, value))
      :ok
    end

    @impl true
    def delete(_adapter, key) do
      Agent.update(__MODULE__, &Map.delete(&1, key))
      :ok
    end

    @impl true
    def exists?(_adapter, key) do
      result = Agent.get(__MODULE__, &Map.has_key?(&1, key))
      {:ok, result}
    end

    @impl true
    def get_batch(_adapter, keys) do
      results = Agent.get(__MODULE__, fn state ->
        keys
        |> Enum.filter(&Map.has_key?(state, &1))
        |> Enum.map(&{&1, Map.get(state, &1)})
        |> Map.new()
      end)

      {:ok, results}
    end

    @impl true
    def put_batch(_adapter, items) do
      items = PrismaticCore.Behaviour.Storage.normalize_batch_items(items)
      Agent.update(__MODULE__, fn state ->
        Enum.reduce(items, state, fn {k, v}, acc -> Map.put(acc, k, v) end)
      end)
      :ok
    end

    @impl true
    def delete_batch(_adapter, keys) do
      Agent.update(__MODULE__, fn state ->
        Enum.reduce(keys, state, fn k, acc -> Map.delete(acc, k) end)
      end)
      :ok
    end

    @impl true
    def health_check(_adapter) do
      if Process.whereis(__MODULE__) do
        {:ok, %{status: :healthy, keys: Agent.get(__MODULE__, &map_size(&1))}}
      else
        {:error, :not_running}
      end
    end

    @impl true
    def stats(_adapter) do
      {:ok, %{
        total_keys: Agent.get(__MODULE__, &map_size(&1)),
        memory_usage: :erlang.memory(:processes)
      }}
    end
  end

  @doc """
  Asserts that a map contains specific keys.
  """
  defmacro assert_map_has_keys(map, keys) do
    quote do
      map = unquote(map)
      keys = unquote(keys)

      Enum.each(keys, fn key ->
        assert Map.has_key?(map, key),
               "Expected map to have key #{inspect(key)}, but it didn't. Map: #{inspect(map)}"
      end)
    end
  end

  @doc """
  Asserts that a changeset has specific errors.
  """
  defmacro assert_changeset_error(changeset, field, message) do
    quote do
      changeset = unquote(changeset)
      field = unquote(field)
      message = unquote(message)

      errors = Keyword.get_values(changeset.errors, field)

      assert Enum.any?(errors, fn {msg, _} -> msg == message end),
             "Expected changeset to have error on #{inspect(field)} with message #{inspect(message)}, but got: #{inspect(errors)}"
    end
  end

  @doc """
  Asserts that two values are equal within a tolerance.
  """
  defmacro assert_in_delta(value1, value2, delta) do
    quote do
      v1 = unquote(value1)
      v2 = unquote(value2)
      d = unquote(delta)
      diff = abs(v1 - v2)

      assert diff <= d,
             "Expected #{v1} and #{v2} to be within #{d}, but difference was #{diff}"
    end
  end

  # Generates test data for property-based testing.
  defmodule PropertyGenerators do
    @moduledoc """
    Property-based test data generators.
    """
    use ExUnitProperties

    @doc """
    Generator for valid UUIDs.
    """
    def uuid do
      gen all bytes <- binary(length: 16) do
        <<a::32, b::16, c::16, d::16, e::48>> = bytes
        "#{encode_hex(<<a::32>>)}-#{encode_hex(<<b::16>>)}-#{encode_hex(<<c::16>>)}-#{encode_hex(<<d::16>>)}-#{encode_hex(<<e::48>>)}"
      end
    end

    @doc """
    Generator for storage keys.
    """
    def storage_key do
      one_of([
        string(:alphanumeric, min_length: 1, max_length: 50),
        atom(:alphanumeric),
        integer(1..1_000_000)
      ])
    end

    @doc """
    Generator for storage values.
    """
    def storage_value do
      one_of([
        string(:alphanumeric),
        integer(),
        float(),
        boolean(),
        map_of(atom(:alphanumeric), term())
      ])
    end

    @doc """
    Generator for LLM providers.
    """
    def llm_provider do
      member_of([:openai, :anthropic, :ollama, :lmstudio])
    end

    @doc """
    Generator for memory policy types.
    """
    def memory_type do
      member_of([:none, :short, :long, :vector, :episodic])
    end

    defp encode_hex(binary) do
      Base.encode16(binary, case: :lower)
    end
  end
end
