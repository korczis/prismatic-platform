defmodule PVM.TypeSystemTest do
  use ExUnit.Case, async: true

  alias PVM.{TypeSystem, Instruction, Program}

  describe "type checking" do
    test "checks simple instruction sequence" do
      instructions = [
        %Instruction{
          id: "fetch",
          op: :http_fetch,
          args: [url: "https://example.com"],
          registers: %{output: :r0}
        },
        %Instruction{
          id: "parse",
          op: :parse_html,
          args: [html: :r0],
          registers: %{input: :r0, output: :r1}
        }
      ]

      assert {:ok, type_env} = TypeSystem.infer_register_types(instructions)
      assert type_env[:r0] == :http_response
      assert type_env[:r1] == :html_document
    end

    test "detects type mismatches" do
      instructions = [
        %Instruction{
          id: "fetch",
          op: :http_fetch,
          registers: %{output: :r0}
        },
        %Instruction{
          id: "invalid",
          op: :csv_parse,
          args: [csv: :r0],
          registers: %{input: :r0, output: :r1}
        }
      ]

      # csv_parse expects string, not http_response
      assert {:error, errors} = TypeSystem.infer_register_types(instructions)
      assert length(errors) > 0
    end

    test "handles type conversions" do
      assert TypeSystem.can_convert?(:integer, :float)
      assert TypeSystem.can_convert?(:integer, :string)
      assert TypeSystem.can_convert?(:atom, :string)
      refute TypeSystem.can_convert?(:string, :integer)
    end
  end

  describe "type inference" do
    test "infers http_fetch output type" do
      instruction = %Instruction{
        op: :http_fetch,
        args: [url: "https://example.com"],
        registers: %{output: :r0}
      }

      assert {:ok, :http_response} = TypeSystem.infer_instruction_type(instruction, %{})
    end

    test "infers transform output type" do
      instruction = %Instruction{
        op: :transform,
        args: [operation: :map],
        registers: %{input: :r0, output: :r1}
      }

      type_env = %{r0: {:list, :integer}}
      assert {:ok, {:list, :any}} = TypeSystem.infer_instruction_type(instruction, type_env)
    end
  end

  describe "subtype relations" do
    test "integer is subtype of float" do
      assert TypeSystem.is_subtype?(:integer, :float)
    end

    test "atom is subtype of string" do
      assert TypeSystem.is_subtype?(:atom, :string)
    end

    test "any type is supertype of all" do
      assert TypeSystem.is_subtype?(:integer, :any)
      assert TypeSystem.is_subtype?(:string, :any)
      assert TypeSystem.is_subtype?(:html_document, :any)
    end
  end

  describe "program type checking" do
    test "type checks complete program" do
      program = %Program{
        id: "test-program",
        instructions: [
          %Instruction{
            id: "fetch",
            op: :http_fetch,
            args: [url: "https://example.com"],
            registers: %{output: :r0}
          },
          %Instruction{
            id: "parse",
            op: :parse_html,
            args: [html: :r0],
            registers: %{input: :r0, output: :r1}
          },
          %Instruction{
            id: "extract",
            op: :extract_pattern,
            args: [text: :r1, patterns: %{}],
            registers: %{input: :r1, output: :r2}
          }
        ]
      }

      assert {:ok, type_env} = TypeSystem.check_program(program)
      assert is_map(type_env)
      assert Map.has_key?(type_env, :r0)
      assert Map.has_key?(type_env, :r1)
      assert Map.has_key?(type_env, :r2)
    end
  end
end
