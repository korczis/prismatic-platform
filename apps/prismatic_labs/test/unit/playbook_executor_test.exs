defmodule PrismaticLabs.Executors.PlaybookExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Executors.PlaybookExecutor

  describe "execute/2 template_render" do
    test "renders template with variables" do
      input = %{
        "type" => "template_render",
        "template" => "Hello {{name}}! Welcome to {{place}}.",
        "variables" => %{"name" => "Alice", "place" => "Prismatic"}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["type"] == "template_render"
      assert result["rendered"] == "Hello Alice! Welcome to Prismatic."
      assert result["template"] == "Hello {{name}}! Welcome to {{place}}."
      assert "name" in result["variables_used"]
      assert "place" in result["variables_used"]
    end

    test "renders template with empty variables" do
      input = %{
        "type" => "template_render",
        "template" => "No variables here.",
        "variables" => %{}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["rendered"] == "No variables here."
      assert result["variables_used"] == []
    end

    test "renders template with missing template key defaults to empty string" do
      input = %{
        "type" => "template_render",
        "variables" => %{"name" => "Bob"}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["rendered"] == ""
    end

    test "renders template with missing variables key defaults to empty map" do
      input = %{
        "type" => "template_render",
        "template" => "Hello {{name}}!"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      # Variables not substituted because no variables provided
      assert result["rendered"] == "Hello {{name}}!"
    end
  end

  describe "execute/2 code_check" do
    test "checks valid elixir code" do
      input = %{
        "type" => "code_check",
        "code" => "Enum.map([1, 2, 3], fn x -> x * 2 end)",
        "language" => "elixir"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["type"] == "code_check"
      assert result["language"] == "elixir"
      assert result["valid"] == true
      assert is_integer(result["ast_nodes"])
      assert result["ast_nodes"] > 0
    end

    test "checks invalid elixir code" do
      input = %{
        "type" => "code_check",
        "code" => "def foo(",
        "language" => "elixir"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["valid"] == false
      assert is_binary(result["error"])
    end

    test "checks valid json code" do
      input = %{
        "type" => "code_check",
        "code" => ~s({"key": "value", "number": 42}),
        "language" => "json"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["language"] == "json"
      assert result["valid"] == true
      assert "key" in result["object_keys"]
      assert "number" in result["object_keys"]
    end

    test "checks invalid json code" do
      input = %{
        "type" => "code_check",
        "code" => "{not valid json}",
        "language" => "json"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["valid"] == false
      assert is_binary(result["error"])
    end

    test "returns error for unsupported language" do
      input = %{
        "type" => "code_check",
        "code" => "print('hello')",
        "language" => "python"
      }

      assert {:error, "Unsupported language: python"} = PlaybookExecutor.execute(input, %{})
    end

    test "checks json array (non-map)" do
      input = %{
        "type" => "code_check",
        "code" => "[1, 2, 3]",
        "language" => "json"
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["valid"] == true
      assert result["object_keys"] == []
    end
  end

  describe "execute/2 evaluate" do
    test "evaluates known expression '1 + 1'" do
      input = %{
        "type" => "evaluate",
        "expression" => "1 + 1",
        "context" => %{}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["type"] == "evaluate"
      assert result["result"] == 2
    end

    test "evaluates known expression 'hello world'" do
      input = %{
        "type" => "evaluate",
        "expression" => "hello world",
        "context" => %{}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["result"] == "hello world"
    end

    test "evaluates unknown expression returns expression with context" do
      input = %{
        "type" => "evaluate",
        "expression" => "x * 2",
        "context" => %{"x" => 5}
      }

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["result"] == %{expression: "x * 2", context: %{"x" => 5}}
    end

    test "evaluate defaults missing expression to empty string" do
      input = %{"type" => "evaluate"}

      assert {:ok, result} = PlaybookExecutor.execute(input, %{})
      assert result["type"] == "evaluate"
      assert result["expression"] == ""
    end
  end

  describe "execute/2 unsupported type" do
    test "returns error for unknown execution type" do
      input = %{"type" => "unknown_operation"}

      assert {:error, msg} = PlaybookExecutor.execute(input, %{})
      assert msg =~ "Unsupported execution type"
    end

    test "returns error for nil execution type" do
      input = %{}

      assert {:error, msg} = PlaybookExecutor.execute(input, %{})
      assert msg =~ "Unsupported execution type"
    end
  end

  describe "run_loop/1 message handling" do
    test "processes execute messages and returns results" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> PlaybookExecutor.run_loop(config) end)
      assert Process.alive?(pid)

      # Send an execute message
      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "type" => "template_render",
          "template" => "Hello {{who}}!",
          "variables" => %{"who" => "World"}
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})

      assert_receive {:execution_result, {:ok, result}}, 2000
      assert result["rendered"] == "Hello World!"

      # Terminate
      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end

    test "handles error in execution and continues loop" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> PlaybookExecutor.run_loop(config) end)

      # Send an execution that will error
      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "type" => "code_check",
          "code" => "hello",
          "language" => "python"
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:error, _reason}}, 2000

      # Process should still be alive after error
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

      pid = spawn(fn -> PlaybookExecutor.run_loop(config) end)

      send(pid, {:unknown_message, "some data"})
      Process.sleep(50)
      assert Process.alive?(pid)

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end
  end
end
