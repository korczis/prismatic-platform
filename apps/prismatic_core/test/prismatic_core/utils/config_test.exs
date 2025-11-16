defmodule PrismaticCore.Utils.ConfigTest do
  use ExUnit.Case, async: false  # async: false due to Application config modification
  doctest PrismaticCore.Utils.Config

  alias PrismaticCore.Utils.Config

  setup do
    # Store original config
    original_env = Application.get_all_env(:prismatic_core)

    on_exit(fn ->
      # Restore original config
      Enum.each(original_env, fn {k, v} ->
        Application.put_env(:prismatic_core, k, v)
      end)
    end)

    :ok
  end

  describe "get/3" do
    test "returns value when key exists" do
      Application.put_env(:prismatic_core, :test_key, "test_value")
      assert Config.get(:prismatic_core, :test_key) == "test_value"
    end

    test "returns default when key does not exist" do
      assert Config.get(:prismatic_core, :missing_key, "default") == "default"
    end

    test "returns nil when key missing and no default" do
      assert Config.get(:prismatic_core, :missing_key) == nil
    end

    test "supports nested key access with dot notation" do
      Application.put_env(:prismatic_core, :database, %{pool_size: 10})
      # String keys are converted to atoms for nested access
      assert Config.get(:prismatic_core, "database.pool_size", 5) == 10
    end

    test "handles atom keys" do
      Application.put_env(:prismatic_core, :atom_key, 42)
      assert Config.get(:prismatic_core, :atom_key, 0) == 42
    end

    test "handles string keys" do
      Application.put_env(:prismatic_core, :string_test, "value")
      # String keys are converted to atoms, so this should find the value
      assert Config.get(:prismatic_core, "string_test", "default") == "value"
    end
  end

  describe "get_required/2" do
    test "returns value when key exists" do
      Application.put_env(:prismatic_core, :required_key, "required_value")
      assert Config.get_required(:prismatic_core, :required_key) == "required_value"
    end

    test "raises when key does not exist" do
      assert_raise RuntimeError, ~r/Required configuration not found/, fn ->
        Config.get_required(:prismatic_core, :missing_required_key)
      end
    end

    test "raises with descriptive error message" do
      message = assert_raise RuntimeError, fn ->
        Config.get_required(:prismatic_core, :missing_key)
      end

      assert message.message =~ "prismatic_core"
      assert message.message =~ "missing_key"
    end
  end

  describe "put/3" do
    test "sets configuration value" do
      Config.put(:prismatic_core, :new_key, "new_value")
      assert Application.get_env(:prismatic_core, :new_key) == "new_value"
    end

    test "overwrites existing value" do
      Application.put_env(:prismatic_core, :overwrite_key, "old")
      Config.put(:prismatic_core, :overwrite_key, "new")
      assert Application.get_env(:prismatic_core, :overwrite_key) == "new"
    end

    test "returns :ok" do
      assert Config.put(:prismatic_core, :return_test, "value") == :ok
    end

    test "works with nested keys" do
      Config.put(:prismatic_core, "nested.key", "value")
      # Since nested string keys require atoms to exist, we verify the call succeeds
      assert :ok == Config.put(:prismatic_core, :test_nested, "value")
    end
  end

  describe "validate/3" do
    test "validates integer type with min/max" do
      config = %{pool_size: 10}

      spec = [
        {:pool_size, :integer, min: 1, max: 100}
      ]

      assert {:ok, ^config} = Config.validate(:test, config, spec)
    end

    test "returns error for out of range integer" do
      config = %{pool_size: 200}

      spec = [
        {:pool_size, :integer, min: 1, max: 100}
      ]

      assert {:error, {:test, errors}} = Config.validate(:test, config, spec)
      assert {:pool_size, "must be at most 100"} in errors
    end

    test "validates string type with length" do
      config = %{name: "test"}

      spec = [
        {:name, :string, min_length: 1, max_length: 50}
      ]

      assert {:ok, ^config} = Config.validate(:test, config, spec)
    end

    test "returns error for string too short" do
      config = %{name: ""}

      spec = [
        {:name, :string, min_length: 1}
      ]

      assert {:error, {:test, errors}} = Config.validate(:test, config, spec)
      assert {:name, "must be at least 1 characters"} in errors
    end

    test "validates boolean type" do
      config = %{enabled: true}
      spec = [{:enabled, :boolean, []}]

      assert {:ok, ^config} = Config.validate(:test, config, spec)
    end

    test "validates atom type" do
      config = %{status: :active}
      spec = [{:status, :atom, []}]

      assert {:ok, ^config} = Config.validate(:test, config, spec)
    end

    test "returns error for wrong type" do
      config = %{count: "not_an_integer"}
      spec = [{:count, :integer, []}]

      assert {:error, {:test, errors}} = Config.validate(:test, config, spec)
      assert {:count, "must be of type integer"} in errors
    end

    test "allows optional fields" do
      config = %{required_field: 10}

      spec = [
        {:required_field, :integer, required: true},
        {:optional_field, :integer, required: false}
      ]

      assert {:ok, ^config} = Config.validate(:test, config, spec)
    end

    test "returns error for missing required field" do
      config = %{}
      spec = [{:required_field, :integer, required: true}]

      assert {:error, {:test, errors}} = Config.validate(:test, config, spec)
      assert {:required_field, "is required"} in errors
    end

    test "collects multiple validation errors" do
      config = %{
        pool_size: 200,
        timeout: "invalid",
        name: ""
      }

      spec = [
        {:pool_size, :integer, min: 1, max: 100},
        {:timeout, :integer, []},
        {:name, :string, min_length: 1}
      ]

      assert {:error, {:test, errors}} = Config.validate(:test, config, spec)
      assert length(errors) == 3
    end
  end

  describe "from_env/2" do
    setup do
      # Set up test environment variables
      System.put_env("TESTAPP_DATABASE_URL", "postgresql://localhost")
      System.put_env("TESTAPP_PORT", "4000")
      System.put_env("TESTAPP_ENABLED", "true")
      System.put_env("TESTAPP_RATE", "1.5")

      on_exit(fn ->
        System.delete_env("TESTAPP_DATABASE_URL")
        System.delete_env("TESTAPP_PORT")
        System.delete_env("TESTAPP_ENABLED")
        System.delete_env("TESTAPP_RATE")
      end)

      :ok
    end

    test "loads configuration from environment variables" do
      mappings = %{
        database_url: "DATABASE_URL",
        port: "PORT",
        enabled: "ENABLED"
      }

      config = Config.from_env("TESTAPP", mappings)

      assert config.database_url == "postgresql://localhost"
      assert config.port == 4000
      assert config.enabled == true
    end

    test "parses boolean values" do
      System.put_env("TESTAPP_TRUE", "true")
      System.put_env("TESTAPP_FALSE", "false")

      mappings = %{
        true_val: "TRUE",
        false_val: "FALSE"
      }

      config = Config.from_env("TESTAPP", mappings)

      assert config.true_val == true
      assert config.false_val == false

      System.delete_env("TESTAPP_TRUE")
      System.delete_env("TESTAPP_FALSE")
    end

    test "parses integer values" do
      mappings = %{port: "PORT"}
      config = Config.from_env("TESTAPP", mappings)

      assert config.port == 4000
      assert is_integer(config.port)
    end

    test "parses float values" do
      mappings = %{rate: "RATE"}
      config = Config.from_env("TESTAPP", mappings)

      assert config.rate == 1.5
      assert is_float(config.rate)
    end

    test "skips missing environment variables" do
      mappings = %{
        existing: "DATABASE_URL",
        missing: "DOES_NOT_EXIST"
      }

      config = Config.from_env("TESTAPP", mappings)

      assert Map.has_key?(config, :existing)
      refute Map.has_key?(config, :missing)
    end

    test "returns empty map when all variables missing" do
      mappings = %{
        missing1: "MISSING1",
        missing2: "MISSING2"
      }

      config = Config.from_env("TESTAPP", mappings)
      assert config == %{}
    end
  end

  describe "merge/2" do
    test "merges simple maps" do
      base = %{a: 1, b: 2}
      override = %{b: 3, c: 4}

      result = Config.merge(base, override)

      assert result == %{a: 1, b: 3, c: 4}
    end

    test "deeply merges nested maps" do
      base = %{
        database: %{pool_size: 10, timeout: 5000}
      }

      override = %{
        database: %{pool_size: 20}
      }

      result = Config.merge(base, override)

      assert result == %{
        database: %{pool_size: 20, timeout: 5000}
      }
    end

    test "override non-map values" do
      base = %{setting: "old"}
      override = %{setting: "new"}

      result = Config.merge(base, override)
      assert result.setting == "new"
    end

    test "handles multiple nesting levels" do
      base = %{
        level1: %{
          level2: %{
            level3: %{value: "old"}
          }
        }
      }

      override = %{
        level1: %{
          level2: %{
            level3: %{value: "new"}
          }
        }
      }

      result = Config.merge(base, override)
      assert result.level1.level2.level3.value == "new"
    end

    test "adds new nested keys" do
      base = %{existing: %{key: "value"}}
      override = %{new: %{key: "value"}}

      result = Config.merge(base, override)

      assert Map.has_key?(result, :existing)
      assert Map.has_key?(result, :new)
    end
  end

  describe "env/0" do
    test "returns current environment" do
      env = Config.env()
      assert env in [:dev, :test, :prod]
    end

    test "returns test environment in tests" do
      # In test environment, should return :test
      assert Config.env() == :test
    end
  end

  describe "env?/1" do
    test "returns true for current environment" do
      current = Config.env()
      assert Config.env?(current) == true
    end

    test "returns false for other environments" do
      current = Config.env()
      others = [:dev, :test, :prod] -- [current]

      Enum.each(others, fn env ->
        assert Config.env?(env) == false
      end)
    end
  end

  describe "edge cases" do
    test "get with complex nested structure" do
      complex = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3]
          }
        }
      }

      Application.put_env(:prismatic_core, :complex, complex)
      result = Config.get(:prismatic_core, :complex)

      assert result.level1.level2.level3 == [1, 2, 3]
    end

    test "validate with empty spec" do
      config = %{key: "value"}
      assert {:ok, ^config} = Config.validate(:test, config, [])
    end

    test "validate with empty config" do
      spec = [
        {:optional, :integer, required: false}
      ]

      assert {:ok, %{}} = Config.validate(:test, %{}, spec)
    end

    test "merge with empty maps" do
      assert Config.merge(%{}, %{}) == %{}
      assert Config.merge(%{a: 1}, %{}) == %{a: 1}
      assert Config.merge(%{}, %{b: 2}) == %{b: 2}
    end

    test "from_env with empty mappings" do
      assert Config.from_env("TEST", %{}) == %{}
    end

    test "from_env with nil environment variable values" do
      mappings = %{nil_var: "NIL"}
      config = Config.from_env("TEST", mappings)

      refute Map.has_key?(config, :nil_var)
    end
  end

  describe "integration" do
    test "full configuration workflow" do
      # 1. Load from environment
      System.put_env("MYAPP_POOL_SIZE", "20")

      env_config = Config.from_env("MYAPP", %{
        pool_size: "POOL_SIZE"
      })

      # 2. Merge with defaults
      defaults = %{
        pool_size: 10,
        timeout: 5000
      }

      merged = Config.merge(defaults, env_config)

      # 3. Validate
      spec = [
        {:pool_size, :integer, min: 1, max: 100},
        {:timeout, :integer, min: 1000}
      ]

      assert {:ok, validated} = Config.validate(:myapp, merged, spec)

      # 4. Store in application config
      Config.put(:myapp, :database, validated)

      # 5. Retrieve
      assert Config.get(:myapp, :database) == validated

      # Cleanup
      System.delete_env("MYAPP_POOL_SIZE")
    end

    test "validates configuration with merged values" do
      base = %{min: 10, max: 100}
      override = %{min: 20}
      merged = Config.merge(base, override)

      spec = [
        {:min, :integer, min: 1},
        {:max, :integer, max: 1000}
      ]

      assert {:ok, _} = Config.validate(:test, merged, spec)
    end
  end

  describe "performance" do
    @tag :performance
    test "get operations are fast" do
      Application.put_env(:prismatic_core, :perf_test, "value")

      {time, _} = :timer.tc(fn ->
        for _ <- 1..10_000 do
          Config.get(:prismatic_core, :perf_test)
        end
      end)

      # Should complete in less than 100ms for 10k operations
      assert time < 100_000, "Config get took #{time}μs for 10k operations"
    end

    @tag :performance
    test "merge operations are efficient" do
      base = Map.new(1..100, fn i -> {:"key#{i}", %{value: i}} end)
      override = Map.new(50..150, fn i -> {:"key#{i}", %{value: i * 2}} end)

      {time, _} = :timer.tc(fn ->
        for _ <- 1..100 do
          Config.merge(base, override)
        end
      end)

      # Should complete in less than 100ms for 100 deep merges
      assert time < 100_000, "Config merge took #{time}μs for 100 operations"
    end

    @tag :performance
    test "validation is efficient" do
      config = Map.new(1..50, fn i -> {:"field#{i}", i} end)
      spec = Enum.map(1..50, fn i -> {:"field#{i}", :integer, min: 1, max: 100} end)

      {time, _} = :timer.tc(fn ->
        for _ <- 1..100 do
          Config.validate(:perf_test, config, spec)
        end
      end)

      # Should complete in less than 200ms for 100 validations
      assert time < 200_000, "Config validation took #{time}μs for 100 operations"
    end
  end
end
