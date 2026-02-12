defmodule PrismaticWeb.Prompts.RendererTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.Renderer

  # doctest disabled: source doctests have compilation errors (ellipsis in examples)
  # doctest Renderer

  describe "render/3" do
    test "renders simple prompt successfully" do
      assert {:ok, result} = Renderer.render("Hello {{NAME}}", %{"NAME" => "World"})
      assert result == "Hello World"
    end

    test "renders prompt with typed variables" do
      prompt = "User {{USER:string}} has {{COUNT:int}} items"
      variables = %{"USER" => "John", "COUNT" => "5"}

      assert {:ok, result} = Renderer.render(prompt, variables)
      assert result == "User John has 5 items"
    end

    test "applies default values" do
      prompt = "Count: {{COUNT:int=10}}"

      assert {:ok, result} = Renderer.render(prompt, %{})
      assert result == "Count: 10"
    end

    test "validates enum values" do
      prompt = "Status: {{STATUS:enum(active,inactive)}}"

      assert {:ok, result} = Renderer.render(prompt, %{"STATUS" => "active"})
      assert result == "Status: active"

      assert {:error, errors} = Renderer.render(prompt, %{"STATUS" => "invalid"})
      assert is_map(errors)
      assert errors["STATUS"] =~ "must be one of"
    end

    test "returns validation errors" do
      prompt = "Age: {{AGE:int}}"

      assert {:error, errors} = Renderer.render(prompt, %{"AGE" => "not_a_number"})
      assert is_map(errors)
      assert errors["AGE"] == "must be a valid integer"
    end

    test "returns missing required variable errors" do
      prompt = "Hello {{NAME}}"

      assert {:error, errors} = Renderer.render(prompt, %{})
      assert is_map(errors)
      assert errors["NAME"] == "is required"
    end

    test "rejects unsafe prompt bodies" do
      prompt = "Unsafe <% System.cmd('rm', ['-rf', '/']) %>"

      assert {:error, reason} = Renderer.render(prompt, %{})
      assert is_binary(reason)
      assert reason =~ "Code injection attempt detected"
    end

    test "renders with HTML context" do
      prompt = "Content: {{CONTENT}}"
      variables = %{"CONTENT" => "<script>alert('xss')</script>"}

      assert {:ok, result} = Renderer.render(prompt, variables, context: :html)
      assert result =~ "&lt;script&gt;"
      assert result =~ "&lt;/script&gt;"
    end
  end

  describe "preview/3" do
    test "renders valid prompt in preview mode" do
      prompt = "Hello {{NAME}}"

      assert {:ok, result} = Renderer.preview(prompt, %{"NAME" => "World"})
      assert result == "Hello World"
    end

    test "shows placeholders for missing required variables" do
      prompt = "Hello {{NAME}}"

      assert {:ok, result} = Renderer.preview(prompt, %{})
      assert result == "Hello [MISSING: NAME]"
    end

    test "shows error messages for invalid values" do
      prompt = "Age: {{AGE:int}}"

      assert {:ok, result} = Renderer.preview(prompt, %{"AGE" => "not_a_number"})
      assert result =~ "[ERROR:"
      assert result =~ "must be a valid integer"
    end

    test "applies defaults in preview mode" do
      prompt = "Count: {{COUNT:int=42}}"

      assert {:ok, result} = Renderer.preview(prompt, %{})
      assert result == "Count: 42"
    end

    test "handles security violations gracefully in preview" do
      prompt = "Unsafe <% code %>"

      assert {:ok, result} = Renderer.preview(prompt, %{})
      assert result =~ "[TRANSFORM ERROR:"
      assert result =~ "Code injection attempt detected"
    end

    test "handles parse errors gracefully in preview" do
      # This would need a malformed variable that causes parse errors
      prompt = "Complex {{VAR:badtype}}"

      assert {:ok, result} = Renderer.preview(prompt, %{})
      assert result =~ "[PARSE ERROR:"
    end
  end

  describe "extract_variables/1" do
    test "extracts variable specifications" do
      prompt = "Hello {{NAME:string}} age {{AGE:int=25}}"

      assert {:ok, variables} = Renderer.extract_variables(prompt)

      assert Map.has_key?(variables, "NAME")
      assert Map.has_key?(variables, "AGE")
      assert variables["NAME"]["type"] == "string"
      assert variables["AGE"]["type"] == "int"
      assert variables["AGE"]["default"] == 25
    end

    test "handles prompts without variables" do
      assert {:ok, variables} = Renderer.extract_variables("No variables here")
      assert variables == %{}
    end
  end

  describe "validate_security/1" do
    test "validates safe prompts" do
      assert :ok = Renderer.validate_security("Hello {{NAME}}")
      assert :ok = Renderer.validate_security("Just plain text")
    end

    test "rejects unsafe prompts" do
      assert {:error, reason} = Renderer.validate_security("<% dangerous %>")
      assert reason =~ "Code injection attempt detected"
    end
  end

  describe "get_prompt_info/1" do
    test "returns comprehensive prompt information" do
      prompt = "Hello {{NAME:string}} age {{AGE:int=25}} status {{STATUS:enum(active,inactive)}}"

      assert {:ok, info} = Renderer.get_prompt_info(prompt)

      assert info.variable_count == 3
      assert "NAME" in info.required_variables
      assert "STATUS" in info.required_variables
      assert "AGE" in info.optional_variables
      assert info.has_defaults == true
      assert info.security_status == :safe
      assert is_map(info.variables)
    end

    test "handles unsafe prompts" do
      prompt = "Unsafe <% code %>"

      assert {:ok, info} = Renderer.get_prompt_info(prompt)

      assert info.variable_count == 0
      assert info.security_status == :unsafe
      assert Map.has_key?(info, :security_error)
    end

    test "handles prompts without variables" do
      assert {:ok, info} = Renderer.get_prompt_info("No variables")

      assert info.variable_count == 0
      assert info.required_variables == []
      assert info.optional_variables == []
      assert info.has_defaults == false
      assert info.security_status == :safe
    end
  end

  describe "convenience functions" do
    test "render_production/3 works" do
      assert {:ok, result} = Renderer.render_production("Hello {{NAME}}", %{"NAME" => "World"})
      assert result == "Hello World"
    end

    test "render_preview/3 works" do
      assert {:ok, result} = Renderer.render_preview("Hello {{NAME}}", %{})
      assert result == "Hello [MISSING: NAME]"
    end
  end

  describe "integration scenarios" do
    test "complex prompt with multiple types" do
      prompt = """
      User: {{USER:string}}
      Age: {{AGE:int=25}}
      Active: {{ACTIVE:bool=true}}
      Tags: {{TAGS:list[string]=["user","active"]}}
      Status: {{STATUS:enum(new,active,inactive)=active}}
      """

      variables = %{
        "USER" => "John Doe",
        "AGE" => "30",
        "ACTIVE" => "false"
        # TAGS and STATUS will use defaults
      }

      assert {:ok, result} = Renderer.render(prompt, variables)

      assert result =~ "User: John Doe"
      assert result =~ "Age: 30"
      assert result =~ "Active: false"
      # JSON representation
      assert result =~ ~s(Tags: ["user","active"])
      assert result =~ "Status: active"
    end

    test "error accumulation across multiple variables" do
      prompt = "Name: {{NAME}} Age: {{AGE:int}} Rate: {{RATE:float}}"
      variables = %{"NAME" => "John", "AGE" => "bad", "RATE" => "also_bad"}

      assert {:error, errors} = Renderer.render(prompt, variables)

      assert Map.has_key?(errors, "AGE")
      assert Map.has_key?(errors, "RATE")
      # This one was valid
      refute Map.has_key?(errors, "NAME")
    end
  end
end
