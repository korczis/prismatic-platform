defmodule PrismaticLabs.Executors.SmalltalkExecutorTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Executors.SmalltalkExecutor

  describe "execute/2 evaluate" do
    test "evaluates numeric expressions" do
      for {expr, expected} <- [{"1", 1}, {"2", 2}, {"3", 3}, {"4", 4}, {"5", 5}] do
        input = %{
          "operation" => "evaluate",
          "expression" => expr,
          "workspace" => %{}
        }

        assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
        assert result["result"] == expected
        assert result["result_class"] == "SmallInteger"
      end
    end

    test "evaluates arithmetic expressions" do
      input = %{
        "operation" => "evaluate",
        "expression" => "1 + 1",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 2
      assert result["result_class"] == "SmallInteger"
    end

    test "evaluates string expressions" do
      input = %{
        "operation" => "evaluate",
        "expression" => "'hello world'",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == "hello world"
      assert result["result_class"] == "String"
    end

    test "evaluates boolean true" do
      input = %{
        "operation" => "evaluate",
        "expression" => "true",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == true
      assert result["result_class"] == "Boolean"
    end

    test "evaluates boolean false" do
      input = %{
        "operation" => "evaluate",
        "expression" => "false",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == false
      assert result["result_class"] == "Boolean"
    end

    test "evaluates array literal" do
      input = %{
        "operation" => "evaluate",
        "expression" => "#(1 2 3)",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == [1, 2, 3]
      assert result["result_class"] == "Array"
    end

    test "evaluates Array new:" do
      input = %{
        "operation" => "evaluate",
        "expression" => "Array new: 3",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == [nil, nil, nil]
    end

    test "evaluates Object new" do
      input = %{
        "operation" => "evaluate",
        "expression" => "Object new",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert is_map(result["result"])
      assert result["result"]["class"] == "Object"
    end

    test "evaluates Point new" do
      input = %{
        "operation" => "evaluate",
        "expression" => "Point new",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"]["class"] == "Point"
      assert result["result"]["x"] == 0
      assert result["result"]["y"] == 0
    end

    test "evaluates variable from workspace" do
      input = %{
        "operation" => "evaluate",
        "expression" => "myVar",
        "workspace" => %{"myVar" => 42}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 42
    end

    test "evaluates undefined variable returns UndefinedObject" do
      input = %{
        "operation" => "evaluate",
        "expression" => "unknownVar",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == "UndefinedObject"
    end

    test "evaluates Transcript show:" do
      input = %{
        "operation" => "evaluate",
        "expression" => "Transcript show: 'Hello'",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert is_nil(result["result"])
      assert is_list(result["output"])
    end

    test "evaluates concatenation" do
      input = %{
        "operation" => "evaluate",
        "expression" => "2 + 3",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 5
    end

    test "evaluates multiplication" do
      input = %{
        "operation" => "evaluate",
        "expression" => "5 * 6",
        "workspace" => %{}
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 30
    end
  end

  describe "execute/2 inspect" do
    test "inspects map object at basic level" do
      input = %{
        "operation" => "inspect",
        "object" => %{"class" => "Point", "x" => 1, "y" => 2},
        "detail_level" => "basic"
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["operation"] == "inspect"
      assert result["inspection"]["class"] == "Point"
      assert is_list(result["inspection"]["instance_variables"])
    end

    test "inspects map object at detailed level" do
      input = %{
        "operation" => "inspect",
        "object" => %{"class" => "Point", "x" => 1, "y" => 2},
        "detail_level" => "detailed"
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["inspection"]["class"] == "Point"
      assert is_list(result["inspection"]["methods"])
      assert is_list(result["inspection"]["class_hierarchy"])
    end

    test "inspects non-map value" do
      input = %{
        "operation" => "inspect",
        "object" => 42,
        "detail_level" => "basic"
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["inspection"]["value"] == 42
      assert result["inspection"]["class"] == "SmallInteger"
    end

    test "inspects with default detail level" do
      input = %{
        "operation" => "inspect",
        "object" => "hello"
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["detail_level"] == "basic"
      assert result["inspection"]["class"] == "String"
    end
  end

  describe "execute/2 define_class" do
    test "defines class with name" do
      input = %{
        "operation" => "define_class",
        "class_name" => "Dog",
        "superclass" => "Animal",
        "instance_variables" => ["name", "breed"],
        "methods" => [
          %{"name" => "bark", "code" => "^ 'Woof!'"},
          %{"name" => "name", "code" => "^ name"}
        ]
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["operation"] == "define_class"
      assert result["class_name"] == "Dog"
      assert result["superclass"] == "Animal"
      assert result["instance_variables"] == ["name", "breed"]
      assert result["method_count"] == 2
      assert is_map(result["definition"])
    end

    test "defines class with default superclass" do
      input = %{
        "operation" => "define_class",
        "class_name" => "MyClass"
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["superclass"] == "Object"
      assert result["instance_variables"] == []
      assert result["method_count"] == 0
    end

    test "defines class with string-only methods" do
      input = %{
        "operation" => "define_class",
        "class_name" => "Foo",
        "methods" => ["getter", "setter"]
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["method_count"] == 2
    end

    test "returns error when class_name is missing" do
      input = %{"operation" => "define_class"}

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "class_name"
    end
  end

  describe "execute/2 send_message" do
    test "sends class message" do
      input = %{
        "operation" => "send_message",
        "receiver" => 42,
        "message" => "class",
        "arguments" => []
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["operation"] == "send_message"
      assert result["result"] == "SmallInteger"
    end

    test "sends yourself message" do
      input = %{
        "operation" => "send_message",
        "receiver" => [1, 2, 3],
        "message" => "yourself",
        "arguments" => []
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == [1, 2, 3]
    end

    test "sends size message to list" do
      input = %{
        "operation" => "send_message",
        "receiver" => [1, 2, 3],
        "message" => "size",
        "arguments" => []
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 3
    end

    test "sends size message to string" do
      input = %{
        "operation" => "send_message",
        "receiver" => "hello",
        "message" => "size",
        "arguments" => []
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert result["result"] == 5
    end

    test "sends at: message to list" do
      input = %{
        "operation" => "send_message",
        "receiver" => [10, 20, 30],
        "message" => "at:",
        "arguments" => [2]
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      # Smalltalk is 1-indexed
      assert result["result"] == 20
    end

    test "sends at: with out of bounds index" do
      input = %{
        "operation" => "send_message",
        "receiver" => [1, 2],
        "message" => "at:",
        "arguments" => [5]
      }

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "Message send failed"
    end

    test "sends printString message" do
      input = %{
        "operation" => "send_message",
        "receiver" => 42,
        "message" => "printString",
        "arguments" => []
      }

      assert {:ok, result} = SmalltalkExecutor.execute(input, %{})
      assert is_binary(result["result"])
    end

    test "sends unrecognized message" do
      input = %{
        "operation" => "send_message",
        "receiver" => 42,
        "message" => "doesNotUnderstand",
        "arguments" => ["test"]
      }

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "Message send failed"
      assert msg =~ "not understood"
    end

    test "returns error when receiver is missing" do
      input = %{
        "operation" => "send_message",
        "message" => "size"
      }

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "receiver"
      assert msg =~ "message"
    end

    test "returns error when message is missing" do
      input = %{
        "operation" => "send_message",
        "receiver" => [1, 2, 3]
      }

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "receiver"
      assert msg =~ "message"
    end
  end

  describe "execute/2 unsupported operation" do
    test "returns error for unknown operation" do
      input = %{"operation" => "garbage_collect"}

      assert {:error, msg} = SmalltalkExecutor.execute(input, %{})
      assert msg =~ "Unsupported Smalltalk operation"
    end
  end

  describe "run_loop/1 message handling" do
    test "processes execute messages and returns results" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> SmalltalkExecutor.run_loop(config) end)

      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "operation" => "evaluate",
          "expression" => "1 + 1",
          "workspace" => %{}
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:ok, result}}, 2000
      assert result["result"] == 2

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end

    test "handles error in execution and continues" do
      config = %{
        session_id: Ecto.UUID.generate(),
        config: %{},
        classification_level: "public"
      }

      pid = spawn(fn -> SmalltalkExecutor.run_loop(config) end)

      execution = %{
        id: Ecto.UUID.generate(),
        input_data: %{
          "operation" => "send_message",
          "receiver" => [1],
          "message" => "at:",
          "arguments" => [99]
        },
        reply_to: self()
      }

      send(pid, {:execute, execution})
      assert_receive {:execution_result, {:error, _}}, 2000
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

      pid = spawn(fn -> SmalltalkExecutor.run_loop(config) end)

      send(pid, {:unexpected, :message})
      Process.sleep(50)
      assert Process.alive?(pid)

      send(pid, :terminate)
      PrismaticLabs.TestHelpers.wait_until(fn -> not Process.alive?(pid) end, 2000)
    end
  end
end
