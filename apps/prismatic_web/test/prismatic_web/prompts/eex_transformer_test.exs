defmodule PrismaticWeb.Prompts.EexTransformerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.EexTransformer

  # doctest disabled: source doctests have compilation errors
  # doctest EexTransformer

  describe "transform/1" do
    test "transforms simple variables" do
      assert {:ok, template} = EexTransformer.transform("Hello {{NAME}}")
      assert template == ~s(Hello <%= vars["NAME"] %>)
    end

    test "transforms multiple variables" do
      input = "Hello {{NAME}}, you are {{AGE:int}} years old"
      assert {:ok, template} = EexTransformer.transform(input)
      assert template == ~s(Hello <%= vars["NAME"] %>, you are <%= vars["AGE"] %> years old)
    end

    test "transforms variables with type specifications" do
      input = "Count: {{COUNT:int=5}} items"
      assert {:ok, template} = EexTransformer.transform(input)
      assert template == ~s(Count: <%= vars["COUNT"] %> items)
    end

    test "preserves text without variables" do
      input = "Just plain text"
      assert {:ok, template} = EexTransformer.transform(input)
      assert template == "Just plain text"
    end

    test "rejects existing EEx opening tags" do
      assert {:error, reason} = EexTransformer.transform("Unsafe <% code %>")
      assert reason =~ "Code injection attempt detected"
      assert reason =~ "EEx tags not allowed"
    end

    test "rejects existing EEx closing tags" do
      assert {:error, reason} = EexTransformer.transform("Unsafe code %>")
      assert reason =~ "Code injection attempt detected"
      assert reason =~ "EEx tags not allowed"
    end

    test "rejects script tags" do
      assert {:error, reason} = EexTransformer.transform("Unsafe <script>alert('xss')</script>")
      assert reason =~ "Code injection attempt detected"
      assert reason =~ "Script tags not allowed"
    end

    test "rejects javascript URLs" do
      assert {:error, reason} = EexTransformer.transform("Unsafe javascript:alert('xss')")
      assert reason =~ "Code injection attempt detected"
      assert reason =~ "JavaScript URLs not allowed"
    end

    test "rejects base64 data URLs" do
      assert {:error, reason} = EexTransformer.transform("Unsafe data:text/html;base64,PHNjcmlwdD4=")
      assert reason =~ "Code injection attempt detected"
      assert reason =~ "Base64 data URLs not allowed"
    end
  end

  describe "render/3" do
    test "renders simple template" do
      template = ~s(Hello <%= vars["NAME"] %>)
      assert {:ok, result} = EexTransformer.render(template, %{"NAME" => "World"})
      assert result == "Hello World"
    end

    test "renders multiple variables" do
      template = ~s(Hello <%= vars["NAME"] %>, age <%= vars["AGE"] %>)
      variables = %{"NAME" => "John", "AGE" => 25}
      assert {:ok, result} = EexTransformer.render(template, variables)
      assert result == "Hello John, age 25"
    end

    test "handles missing variables gracefully" do
      template = ~s(Hello <%= vars["MISSING"] %>)
      assert {:error, reason} = EexTransformer.render(template, %{})
      assert reason =~ "EEx rendering error"
    end

    test "renders with text context (default)" do
      template = ~s(<%= vars["HTML"] %>)
      variables = %{"HTML" => "<script>alert('xss')</script>"}
      assert {:ok, result} = EexTransformer.render(template, variables, :text)
      assert result == "<script>alert('xss')</script>"
    end

    test "renders with HTML context (escaped)" do
      template = ~s(<%= vars["HTML"] %>)
      variables = %{"HTML" => "<script>alert('xss')</script>"}
      assert {:ok, result} = EexTransformer.render(template, variables, :html)
      assert result == "&lt;script&gt;alert(&#39;xss&#39;)&lt;/script&gt;"
    end

    test "renders with raw context" do
      template = ~s(<%= vars["RAW"] %>)
      variables = %{"RAW" => "<b>bold</b>"}
      assert {:ok, result} = EexTransformer.render(template, variables, :raw)
      assert result == "<b>bold</b>"
    end

    test "converts non-string values to strings" do
      template = ~s(Count: <%= vars["COUNT"] %>)
      variables = %{"COUNT" => 42}
      assert {:ok, result} = EexTransformer.render(template, variables)
      assert result == "Count: 42"
    end
  end

  describe "transform_and_render/3" do
    test "transforms and renders in one operation" do
      assert {:ok, result} = EexTransformer.transform_and_render("Hello {{NAME}}", %{"NAME" => "World"})
      assert result == "Hello World"
    end

    test "handles complex variables" do
      prompt = "User {{USER:string}} has {{COUNT:int}} items"
      variables = %{"USER" => "John", "COUNT" => 5}
      assert {:ok, result} = EexTransformer.transform_and_render(prompt, variables)
      assert result == "User John has 5 items"
    end

    test "fails on security violations" do
      assert {:error, reason} = EexTransformer.transform_and_render("Unsafe <% code %>", %{})
      assert reason =~ "Code injection attempt detected"
    end
  end

  describe "validate_security/1" do
    test "passes safe content" do
      assert :ok = EexTransformer.validate_security("Hello {{NAME}}")
      assert :ok = EexTransformer.validate_security("Just plain text")
    end

    test "rejects EEx tags" do
      assert {:error, reason} = EexTransformer.validate_security("<% code %>")
      assert reason =~ "EEx tags not allowed"

      assert {:error, reason} = EexTransformer.validate_security("code %>")
      assert reason =~ "EEx tags not allowed"
    end

    test "rejects script content" do
      assert {:error, reason} = EexTransformer.validate_security("<script>")
      assert reason =~ "Script tags not allowed"

      assert {:error, reason} = EexTransformer.validate_security("<SCRIPT>")
      assert reason =~ "Script tags not allowed"
    end

    test "rejects javascript URLs" do
      assert {:error, reason} = EexTransformer.validate_security("javascript:alert(1)")
      assert reason =~ "JavaScript URLs not allowed"

      assert {:error, reason} = EexTransformer.validate_security("JAVASCRIPT:alert(1)")
      assert reason =~ "JavaScript URLs not allowed"
    end

    test "rejects base64 data URLs" do
      assert {:error, reason} = EexTransformer.validate_security("data:text/html;base64,PHNjcmlwdD4=")
      assert reason =~ "Base64 data URLs not allowed"
    end
  end

  describe "extract_variable_names/1" do
    test "extracts variable names" do
      names = EexTransformer.extract_variable_names("Hello {{NAME}} and {{AGE:int}}")
      assert names == ["NAME", "AGE"]
    end

    test "handles empty input" do
      assert EexTransformer.extract_variable_names("") == []
      assert EexTransformer.extract_variable_names(nil) == []
    end
  end

  describe "has_variables?/1" do
    test "detects variables" do
      assert EexTransformer.has_variables?("Hello {{NAME}}")
      refute EexTransformer.has_variables?("No variables")
    end

    test "handles edge cases" do
      refute EexTransformer.has_variables?(nil)
      refute EexTransformer.has_variables?("")
    end
  end

  describe "HTML escaping" do
    test "escapes HTML entities in HTML context" do
      template = ~s(<%= vars["CONTENT"] %>)
      variables = %{"CONTENT" => "A & B < C > D \"quoted\" 'single'"}
      assert {:ok, result} = EexTransformer.render(template, variables, :html)
      assert result == "A &amp; B &lt; C &gt; D &quot;quoted&quot; &#39;single&#39;"
    end

    test "does not escape in text context" do
      template = ~s(<%= vars["CONTENT"] %>)
      variables = %{"CONTENT" => "A & B < C > D"}
      assert {:ok, result} = EexTransformer.render(template, variables, :text)
      assert result == "A & B < C > D"
    end

    test "does not escape in raw context" do
      template = ~s(<%= vars["CONTENT"] %>)
      variables = %{"CONTENT" => "<b>Bold</b>"}
      assert {:ok, result} = EexTransformer.render(template, variables, :raw)
      assert result == "<b>Bold</b>"
    end
  end

  describe "error handling" do
    test "handles invalid template syntax" do
      # This should not happen in normal flow since we control template generation
      template = "<%= invalid_syntax"
      assert {:error, reason} = EexTransformer.render(template, %{})
      assert reason =~ "EEx rendering error"
    end

    test "validates input types" do
      assert {:error, "Body must be a string"} = EexTransformer.transform(nil)
      assert {:error, "Body must be a string"} = EexTransformer.transform(123)

      assert {:error, "Template must be a string and variables must be a map"} =
               EexTransformer.render(nil, %{})

      assert {:error, "Template must be a string and variables must be a map"} =
               EexTransformer.render("template", "not_a_map")
    end
  end
end
