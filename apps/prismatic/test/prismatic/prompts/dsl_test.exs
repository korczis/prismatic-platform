defmodule Prismatic.Prompts.DSLTest do
  use ExUnit.Case, async: true

  doctest Prismatic.Prompts.DSL
  doctest Prismatic.Prompts.Examples

  alias Prismatic.Prompts.DSL
  alias Prismatic.Prompts.Examples

  describe "defprompt macro" do
    test "defines a prompt with basic metadata" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      assert prompt.id =~ "hello_world"
      assert prompt.title == "Hello World"
      assert prompt.status == :draft
      assert "greeting" in prompt.tags
    end

    test "generates unique IDs from module and name" do
      id = DSL.generate_prompt_id(Examples, :test_prompt)
      assert is_binary(id)
      assert id =~ "examples"
      assert id =~ "test_prompt"
    end

    test "stores prompt content" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)
      assert prompt.content =~ "Hello {{name}}"
    end

    test "parses parameter definitions" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      assert Map.has_key?(prompt.params, "code")
      assert Map.has_key?(prompt.params, "language")
      assert Map.has_key?(prompt.params, "focus")

      code_param = prompt.params["code"]
      assert code_param.type == :string
      assert code_param.required == true
    end

    test "handles enum parameters with values" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      focus_param = prompt.params["focus"]
      assert focus_param.type == :enum
      assert focus_param.constraints.enum_values == ["security", "performance", "style", "all"]
      assert focus_param.default == "all"
    end

    test "handles boolean parameters" do
      {:ok, prompt} = Examples.get_prompt(:sql_generator)

      optimize_param = prompt.params["optimize"]
      assert optimize_param.type == :boolean
      assert optimize_param.default == true
    end
  end

  describe "list_prompts/0" do
    test "returns list of all defined prompts" do
      prompts = Examples.list_prompts()

      assert is_list(prompts)
      assert :hello_world in prompts
      assert :code_review in prompts
      assert :sql_generator in prompts
    end
  end

  describe "get_prompt/1" do
    test "retrieves defined prompt" do
      assert {:ok, prompt} = Examples.get_prompt(:hello_world)
      assert prompt.title == "Hello World"
    end

    test "returns error for undefined prompt" do
      assert {:error, :not_found} = Examples.get_prompt(:nonexistent)
    end
  end

  describe "all_prompts/0" do
    test "returns all prompt structs" do
      prompts = Examples.all_prompts()

      assert is_list(prompts)
      assert length(prompts) > 0
      assert Enum.all?(prompts, fn p -> match?(%Prismatic.Prompts.Core.Types.Prompt{}, p) end)
    end
  end

  describe "render/2" do
    test "renders prompt with valid parameters" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)
      {:ok, rendered} = DSL.render(prompt, %{"name" => "Alice"})

      assert rendered == "Hello Alice! How are you today?"
    end

    test "applies parameter defaults" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      params = %{
        "code" => "def hello(): pass",
        "language" => "Python"
        # "focus" not provided, should use default
      }

      {:ok, rendered} = DSL.render(prompt, params)
      assert rendered =~ "Focus on: all"
    end

    test "validates required parameters" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      assert {:error, errors} = DSL.validate_params(prompt, %{})
      assert Enum.any?(errors, &(&1 =~ "name"))
    end

    test "validates parameter types" do
      {:ok, prompt} = Examples.get_prompt(:sql_generator)

      params = %{
        "schema" => "valid schema",
        "requirement" => "valid requirement",
        # Invalid type
        "optimize" => "not_a_boolean"
      }

      assert {:error, errors} = DSL.validate_params(prompt, params)
      assert Enum.any?(errors, &(&1 =~ "boolean"))
    end

    test "validates enum constraints" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      params = %{
        "code" => "test",
        "language" => "Elixir",
        # Not in enum_values
        "focus" => "invalid_value"
      }

      assert {:error, errors} = DSL.validate_params(prompt, params)
      assert Enum.any?(errors, &(&1 =~ "must be one of"))
    end

    test "rejects unknown parameters" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      params = %{
        "name" => "Alice",
        "unknown_param" => "value"
      }

      assert {:error, errors} = DSL.validate_params(prompt, params)
      assert Enum.any?(errors, &(&1 =~ "Unknown parameter"))
    end
  end

  describe "parameter validation" do
    test "validates string type" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      # Valid
      assert {:ok, _} = DSL.validate_params(prompt, %{"name" => "Alice"})

      # Invalid
      assert {:error, _} = DSL.validate_params(prompt, %{"name" => 123})
    end

    test "validates enum type" do
      {:ok, prompt} = Examples.get_prompt(:bug_analyzer)

      # Valid
      assert {:ok, _} =
               DSL.validate_params(prompt, %{
                 "bug_report" => "Test",
                 "priority" => "critical"
               })

      # Invalid
      assert {:error, errors} =
               DSL.validate_params(prompt, %{
                 "bug_report" => "Test",
                 "priority" => "invalid"
               })

      assert Enum.any?(errors, &(&1 =~ "must be one of"))
    end

    test "applies default values" do
      {:ok, prompt} = Examples.get_prompt(:sql_generator)

      params = %{
        "schema" => "test schema",
        "requirement" => "test requirement"
      }

      {:ok, validated} = DSL.validate_params(prompt, params)

      assert validated["dialect"] == "postgresql"
      assert validated["optimize"] == true
    end
  end

  describe "template rendering" do
    test "substitutes simple variables" do
      template = "Hello {{name}}!"
      params = %{"name" => "World"}

      {:ok, rendered} = DSL.render_template(template, params)
      assert rendered == "Hello World!"
    end

    test "substitutes multiple variables" do
      template = "{{greeting}} {{name}}, welcome to {{place}}!"
      params = %{"greeting" => "Hello", "name" => "Alice", "place" => "Wonderland"}

      {:ok, rendered} = DSL.render_template(template, params)
      assert rendered == "Hello Alice, welcome to Wonderland!"
    end

    test "leaves undefined variables as-is" do
      template = "Hello {{name}}, your score is {{score}}"
      params = %{"name" => "Bob"}

      {:ok, rendered} = DSL.render_template(template, params)
      assert rendered == "Hello Bob, your score is {{score}}"
    end

    test "handles multiline templates" do
      template = """
      Hello {{name}},

      This is a test message.
      """

      params = %{"name" => "Charlie"}

      {:ok, rendered} = DSL.render_template(template, params)
      assert rendered =~ "Hello Charlie,"
    end
  end

  describe "metadata preservation" do
    test "stores module and name in metadata" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      assert prompt.metadata.module == Examples
      assert prompt.metadata.name == :hello_world
    end

    test "stores version in metadata" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      assert prompt.metadata.version == "1.0.0"
    end

    test "stores defined_at timestamp" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      assert %DateTime{} = prompt.metadata.defined_at
    end
  end

  describe "prompt status" do
    test "defaults to draft status" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)
      assert prompt.status == :draft
    end

    test "can be set to published" do
      {:ok, prompt} = Examples.get_prompt(:code_review)
      assert prompt.status == :published
    end
  end

  describe "tags and audience" do
    test "stores tags" do
      {:ok, prompt} = Examples.get_prompt(:sql_generator)

      assert "database" in prompt.tags
      assert "sql" in prompt.tags
      assert "generation" in prompt.tags
    end

    test "stores audience" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      assert "developers" in prompt.audience
      assert "code-reviewers" in prompt.audience
    end
  end

  describe "complex parameter types" do
    test "handles string parameters with descriptions" do
      {:ok, prompt} = Examples.get_prompt(:bug_analyzer)

      bug_param = prompt.params["bug_report"]
      assert bug_param.type == :string
      assert bug_param.required == true
      assert bug_param.description =~ "Bug report"
    end

    test "handles optional parameters with defaults" do
      {:ok, prompt} = Examples.get_prompt(:bug_analyzer)

      context_param = prompt.params["context"]
      assert context_param.type == :string
      assert context_param.required == false
      assert context_param.default == ""
    end
  end

  describe "error handling" do
    test "raises on invalid prompt definition" do
      assert_raise ArgumentError, fn ->
        defmodule InvalidPrompt do
          use Prismatic.Prompts.DSL

          # Missing required :title option
          defprompt :invalid, description: "Missing title" do
            "content"
          end

          # This will fail during compilation
          def trigger_compilation do
            get_prompt(:invalid)
          end
        end

        InvalidPrompt.trigger_compilation()
      end
    end
  end

  describe "integration with Types.Prompt" do
    test "creates valid Prompt struct" do
      {:ok, prompt} = Examples.get_prompt(:hello_world)

      assert %Prismatic.Prompts.Core.Types.Prompt{} = prompt
      assert {:ok, _} = Prismatic.Prompts.Core.Types.Prompt.validate(prompt)
    end

    test "all example prompts are valid" do
      prompts = Examples.all_prompts()

      Enum.each(prompts, fn prompt ->
        assert {:ok, _} = Prismatic.Prompts.Core.Types.Prompt.validate(prompt)
      end)
    end
  end

  describe "real-world usage scenarios" do
    test "code review prompt with all parameters" do
      {:ok, prompt} = Examples.get_prompt(:code_review)

      params = %{
        "code" => "def greet(name):\n    print(f'Hello {name}')",
        "language" => "Python",
        "focus" => "style"
      }

      {:ok, rendered} = DSL.render(prompt, params)

      assert rendered =~ "Python"
      assert rendered =~ "def greet(name)"
      assert rendered =~ "Focus on: style"
    end

    test "SQL generator with defaults" do
      {:ok, prompt} = Examples.get_prompt(:sql_generator)

      params = %{
        "schema" => "users(id, name, email)",
        "requirement" => "Find all users with Gmail addresses"
      }

      {:ok, rendered} = DSL.render(prompt, params)

      assert rendered =~ "postgresql"
      assert rendered =~ "users(id, name, email)"
      assert rendered =~ "Gmail"
    end

    test "bug analyzer with priority" do
      {:ok, prompt} = Examples.get_prompt(:bug_analyzer)

      params = %{
        "bug_report" => "Application crashes on startup",
        "priority" => "critical",
        "context" => "Stack trace: NullPointerException at line 42"
      }

      {:ok, rendered} = DSL.render(prompt, params)

      assert rendered =~ "Application crashes"
      assert rendered =~ "critical"
      assert rendered =~ "Stack trace"
    end
  end
end
