defmodule PrismaticOllama.ExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.Executor

  # ── execute/2 (direct dispatch) ─────────────────────────────────────

  describe "execute/2 - chat operation" do
    test "dispatches chat operation and returns result" do
      input = %{"operation" => "chat", "prompt" => "Hello"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["operation"] == "chat"
      assert is_binary(result["content"])
      assert is_binary(result["model"])
      assert is_integer(result["latency_ms"])
    end

    test "chat operation passes model option" do
      input = %{"operation" => "chat", "prompt" => "Hello", "model" => "llama3"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["model"] == "llama3"
    end

    test "chat operation with system prompt" do
      input = %{
        "operation" => "chat",
        "prompt" => "Hello",
        "system" => "Be concise"
      }

      {:ok, result} = Executor.execute(input, %{})
      assert is_binary(result["content"])
    end

    test "chat operation with temperature" do
      input = %{
        "operation" => "chat",
        "prompt" => "Hello",
        "temperature" => 0.2
      }

      {:ok, result} = Executor.execute(input, %{})
      assert is_binary(result["content"])
    end
  end

  describe "execute/2 - generate operation" do
    test "dispatches generate operation and returns result" do
      input = %{"operation" => "generate", "prompt" => "Once upon a time"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["operation"] == "generate"
      assert is_binary(result["text"])
      assert is_binary(result["model"])
      assert is_integer(result["latency_ms"])
    end

    test "generate operation passes model option" do
      input = %{"operation" => "generate", "prompt" => "Hello", "model" => "llama3"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["model"] == "llama3"
    end
  end

  describe "execute/2 - embed operation" do
    test "dispatches embed operation and returns result" do
      input = %{"operation" => "embed", "text" => "hello world"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["operation"] == "embed"
      assert is_list(result["embedding"])
      assert is_integer(result["dimensions"])
      assert result["dimensions"] == 10
    end

    test "embed operation with custom model" do
      input = %{"operation" => "embed", "text" => "test", "model" => "nomic-embed"}
      {:ok, result} = Executor.execute(input, %{})

      assert is_list(result["embedding"])
    end
  end

  describe "execute/2 - list_models operation" do
    test "dispatches list_models operation and returns result" do
      input = %{"operation" => "list_models"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["operation"] == "list_models"
      assert is_list(result["models"])
      assert is_integer(result["count"])
      assert result["count"] == 2
    end
  end

  describe "execute/2 - health operation" do
    test "dispatches health operation and returns result" do
      input = %{"operation" => "health"}
      {:ok, result} = Executor.execute(input, %{})

      assert result["operation"] == "health"
      assert result["status"] == "healthy"
      assert is_binary(result["version"])
      assert is_integer(result["models_count"])
    end
  end

  describe "execute/2 - error cases" do
    test "returns error for missing operation" do
      {:error, reason} = Executor.execute(%{}, %{})
      assert reason == "Missing required field: operation"
    end

    test "returns error for nil operation" do
      {:error, reason} = Executor.execute(%{"operation" => nil}, %{})
      assert reason == "Missing required field: operation"
    end

    test "returns error for unsupported operation" do
      {:error, reason} = Executor.execute(%{"operation" => "unknown_op"}, %{})
      assert reason == "Unsupported operation: unknown_op"
    end
  end

  # ── run_loop/1 (message-based execution) ────────────────────────────

  describe "run_loop/1 - execution loop" do
    test "processes :execute message and sends result back" do
      config = %{session_id: "test-session-1", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-1",
        input_data: %{"operation" => "health"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 5_000
      assert result["operation"] == "health"
      assert result["status"] == "healthy"

      # Terminate the loop
      send(pid, :terminate)
    end

    test "processes chat execution in loop" do
      config = %{session_id: "test-session-2", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-chat-1",
        input_data: %{"operation" => "chat", "prompt" => "Hello from loop"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 5_000
      assert result["operation"] == "chat"
      assert is_binary(result["content"])

      send(pid, :terminate)
    end

    test "processes generate execution in loop" do
      config = %{session_id: "test-session-3", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-gen-1",
        input_data: %{"operation" => "generate", "prompt" => "Once upon"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 5_000
      assert result["operation"] == "generate"
      assert is_binary(result["text"])

      send(pid, :terminate)
    end

    test "processes embed execution in loop" do
      config = %{session_id: "test-session-4", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-embed-1",
        input_data: %{"operation" => "embed", "text" => "test embedding"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 5_000
      assert result["operation"] == "embed"
      assert is_list(result["embedding"])

      send(pid, :terminate)
    end

    test "processes list_models execution in loop" do
      config = %{session_id: "test-session-5", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-list-1",
        input_data: %{"operation" => "list_models"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 5_000
      assert result["operation"] == "list_models"
      assert result["count"] == 2

      send(pid, :terminate)
    end

    test "sends error result for unsupported operation" do
      config = %{session_id: "test-session-6", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      execution = %{
        id: "exec-bad-1",
        input_data: %{"operation" => "not_real"},
        reply_to: test_pid
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:error, reason}}, 5_000
      assert reason == "Unsupported operation: not_real"

      send(pid, :terminate)
    end

    test ":terminate message stops the loop" do
      config = %{session_id: "test-session-term", config: %{}}

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      ref = Process.monitor(pid)
      send(pid, :terminate)

      assert_receive {:DOWN, ^ref, :process, ^pid, :normal}, 5_000
    end

    test "handles multiple sequential executions" do
      config = %{session_id: "test-session-multi", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      # First execution
      send(pid, {:execute, %{id: "m1", input_data: %{"operation" => "health"}, reply_to: test_pid}})
      assert_receive {:execution_result, {:ok, _}}, 5_000

      # Second execution
      send(pid, {:execute, %{id: "m2", input_data: %{"operation" => "list_models"}, reply_to: test_pid}})
      assert_receive {:execution_result, {:ok, _}}, 5_000

      # Third execution
      send(pid, {:execute, %{id: "m3", input_data: %{"operation" => "chat", "prompt" => "Hi"}, reply_to: test_pid}})
      assert_receive {:execution_result, {:ok, _}}, 5_000

      send(pid, :terminate)
    end

    test "unknown messages do not crash the loop" do
      config = %{session_id: "test-session-unknown", config: %{}}
      test_pid = self()

      pid =
        spawn(fn ->
          Executor.run_loop(config)
        end)

      # Send unknown message
      send(pid, {:unknown_message, "something"})

      # Process should still be alive and responsive
      Process.sleep(50)
      assert Process.alive?(pid)

      # Send a valid execution to verify loop is still running
      send(pid, {:execute, %{id: "after-unknown", input_data: %{"operation" => "health"}, reply_to: test_pid}})
      assert_receive {:execution_result, {:ok, _}}, 5_000

      send(pid, :terminate)
    end
  end
end
