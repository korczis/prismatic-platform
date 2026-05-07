defmodule PrismaticLabs.Executors.BlackboardExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Executors.BlackboardExecutor

  describe "execute/2 read operation" do
    test "reads value by key" do
      input = %{"operation" => "read", "key" => "system.status"}

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["operation"] == "read"
      assert result["key"] == "system.status"
      assert result["value"] == "active"
      assert %DateTime{} = result["timestamp"]
    end

    test "reads value by pattern" do
      input = %{"operation" => "read", "pattern" => "system.*"}

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["operation"] == "read"
      assert result["pattern"] == "system.*"
      assert is_list(result["matches"])
      assert not Enum.empty?(result["matches"])
    end

    test "reads agents pattern" do
      input = %{"operation" => "read", "pattern" => "agents.*"}

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert is_list(result["matches"])
      assert not Enum.empty?(result["matches"])
    end

    test "reads unknown pattern returns empty matches" do
      input = %{"operation" => "read", "pattern" => "nonexistent.*"}

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["matches"] == []
    end

    test "reads unknown key returns nil value" do
      input = %{"operation" => "read", "key" => "nonexistent.key"}

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert is_nil(result["value"])
    end

    test "returns error when neither key nor pattern provided" do
      input = %{"operation" => "read"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "key"
      assert msg =~ "pattern"
    end
  end

  describe "execute/2 write operation" do
    test "writes value with key" do
      input = %{
        "operation" => "write",
        "key" => "test.value",
        "value" => "hello world",
        "metadata" => %{"source" => "test"}
      }

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["operation"] == "write"
      assert result["key"] == "test.value"
      assert result["value"] == "hello world"
      assert result["metadata"] == %{"source" => "test"}
      assert result["success"] == true
      assert %DateTime{} = result["timestamp"]
    end

    test "writes value with default empty metadata" do
      input = %{
        "operation" => "write",
        "key" => "test.key",
        "value" => 42
      }

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["metadata"] == %{}
    end

    test "returns error when key is missing" do
      input = %{"operation" => "write", "value" => "test"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "key"
    end
  end

  describe "execute/2 subscribe operation" do
    test "subscribes with pattern and agent_id" do
      input = %{
        "operation" => "subscribe",
        "pattern" => "system.*",
        "agent_id" => "agent_001"
      }

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["operation"] == "subscribe"
      assert result["pattern"] == "system.*"
      assert result["agent_id"] == "agent_001"
      assert String.starts_with?(result["subscription_id"], "sub_")
      assert %DateTime{} = result["timestamp"]
    end

    test "returns error when pattern is missing" do
      input = %{"operation" => "subscribe", "agent_id" => "agent_001"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "pattern"
    end

    test "returns error when agent_id is missing" do
      input = %{"operation" => "subscribe", "pattern" => "system.*"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "agent_id"
    end
  end

  describe "execute/2 notify operation" do
    test "sends notification with event_type" do
      input = %{
        "operation" => "notify",
        "event_type" => "data_updated",
        "data" => %{"key" => "test", "value" => 42},
        "targets" => "all"
      }

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["operation"] == "notify"
      assert result["event_type"] == "data_updated"
      assert result["data"] == %{"key" => "test", "value" => 42}
      assert result["targets"] == "all"
      assert String.starts_with?(result["event_id"], "evt_")
      assert %DateTime{} = result["timestamp"]
    end

    test "sends notification with default targets and data" do
      input = %{
        "operation" => "notify",
        "event_type" => "heartbeat"
      }

      assert {:ok, result} = BlackboardExecutor.execute(input, %{})
      assert result["data"] == %{}
      assert result["targets"] == "all"
    end

    test "returns error when event_type is missing" do
      input = %{"operation" => "notify"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "event_type"
    end
  end

  describe "execute/2 unsupported operation" do
    test "returns error for unknown operation" do
      input = %{"operation" => "delete"}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "Unsupported blackboard operation"
    end

    test "returns error for nil operation" do
      input = %{}

      assert {:error, msg} = BlackboardExecutor.execute(input, %{})
      assert msg =~ "Unsupported blackboard operation"
    end
  end

  describe "run_loop/1 message handling" do
    test "processes execute messages and returns results" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> BlackboardExecutor.run_loop(config) end)
      assert Process.alive?(pid)

      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "operation" => "read",
          "key" => "system.status"
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:ok, result}}, 2000
      assert result["value"] == "active"

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end

    test "handles blackboard_event messages" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> BlackboardExecutor.run_loop(config) end)

      send(pid, {:blackboard_event, %{type: :external, data: "test"}})
      Process.sleep(50)
      assert Process.alive?(pid)

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end

    test "handles unknown messages gracefully" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> BlackboardExecutor.run_loop(config) end)

      send(pid, {:random_message, :stuff})
      Process.sleep(50)
      assert Process.alive?(pid)

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end
  end
end
