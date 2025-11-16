defmodule Prismatic.PromptEngine.TemplateEngineTest do
  use ExUnit.Case, async: true
  doctest Prismatic.PromptEngine.TemplateEngine
  use PropCheck

  alias Prismatic.PromptEngine.TemplateEngine

  doctest TemplateEngine

  describe "render/3 - simple variable injection" do
    test "replaces simple variables" do
      assert {:ok, "Hello Alice!"} = TemplateEngine.render("Hello {{name}}!", %{name: "Alice"})
    end

    test "replaces multiple variables" do
      template = "{{greeting}} {{name}}, you have {{count}} messages"
      params = %{greeting: "Hello", name: "Bob", count: 5}
      assert {:ok, "Hello Bob, you have 5 messages"} = TemplateEngine.render(template, params)
    end

    test "handles atom keys" do
      assert {:ok, "Value: test"} = TemplateEngine.render("Value: {{key}}", %{key: "test"})
    end

    test "handles string keys" do
      assert {:ok, "Value: test"} = TemplateEngine.render("Value: {{key}}", %{"key" => "test"})
    end

    test "converts non-string values to strings" do
      assert {:ok, "Number: 42"} = TemplateEngine.render("Number: {{num}}", %{num: 42})
      assert {:ok, "Float: 3.14"} = TemplateEngine.render("Float: {{pi}}", %{pi: 3.14})
      assert {:ok, "Bool: true"} = TemplateEngine.render("Bool: {{flag}}", %{flag: true})
    end

    test "returns error for missing variables in strict mode" do
      assert {:error, {:missing_variable, "missing"}} =
               TemplateEngine.render("Hello {{missing}}", %{})
    end

    test "returns empty string for missing variables in non-strict mode" do
      assert {:ok, "Hello"} =
               TemplateEngine.render("Hello {{missing}}", %{}, strict: false)
    end
  end

  describe "render/3 - nested object access" do
    test "accesses nested properties with dot notation" do
      params = %{user: %{name: "Alice", age: 30}}
      assert {:ok, "Name: Alice"} = TemplateEngine.render("Name: {{user.name}}", params)
    end

    test "accesses deeply nested properties" do
      params = %{
        company: %{
          address: %{
            city: "Prague",
            country: "CZ"
          }
        }
      }

      assert {:ok, "City: Prague, Country: CZ"} =
               TemplateEngine.render(
                 "City: {{company.address.city}}, Country: {{company.address.country}}",
                 params
               )
    end

    test "returns error when intermediate value is not a map" do
      params = %{user: "not a map"}
      assert {:error, {:not_a_map, "user"}} = TemplateEngine.render("{{user.name}}", params)
    end

    test "returns error when nested key doesn't exist" do
      params = %{user: %{name: "Alice"}}

      assert {:error, {:missing_variable, "age"}} =
               TemplateEngine.render("{{user.age}}", params)
    end
  end

  describe "render/3 - conditional sections" do
    test "renders section when condition is true" do
      template = "Report{{#detailed}} with details{{/detailed}}"
      assert {:ok, "Report with details"} = TemplateEngine.render(template, %{detailed: true})
    end

    test "omits section when condition is false" do
      template = "Report{{#detailed}} with details{{/detailed}}"
      assert {:ok, "Report"} = TemplateEngine.render(template, %{detailed: false})
    end

    test "renders section when condition is 1" do
      template = "Count{{#show}}: {{count}}{{/show}}"
      assert {:ok, "Count: 5"} = TemplateEngine.render(template, %{show: 1, count: 5})
    end

    test "renders section when condition is truthy string" do
      template = "{{#enabled}}Enabled{{/enabled}}"
      assert {:ok, "Enabled"} = TemplateEngine.render(template, %{enabled: "true"})
      assert {:ok, "Enabled"} = TemplateEngine.render(template, %{enabled: "1"})
    end

    test "omits section when condition is nil" do
      template = "{{#value}}Has value{{/value}}"
      assert {:ok, ""} = TemplateEngine.render(template, %{value: nil})
    end

    test "omits section when condition is empty list" do
      template = "{{#items}}Has items{{/items}}"
      assert {:ok, ""} = TemplateEngine.render(template, %{items: []})
    end

    test "renders section for each item in list" do
      template = "{{#users}}User: {{name}}, {{/users}}"
      params = %{users: [%{name: "Alice"}, %{name: "Bob"}]}
      assert {:ok, "User: Alice, User: Bob,"} = TemplateEngine.render(template, params)
    end
  end

  describe "render/3 - inverted sections" do
    test "renders inverted section when condition is false" do
      template = "{{^disabled}}Enabled{{/disabled}}"
      assert {:ok, "Enabled"} = TemplateEngine.render(template, %{disabled: false})
    end

    test "omits inverted section when condition is true" do
      template = "{{^disabled}}Enabled{{/disabled}}"
      assert {:ok, ""} = TemplateEngine.render(template, %{disabled: true})
    end

    test "renders inverted section when value is nil" do
      template = "{{^value}}No value{{/value}}"
      assert {:ok, "No value"} = TemplateEngine.render(template, %{value: nil})
    end

    test "renders inverted section when value is empty string" do
      template = "{{^text}}No text{{/text}}"
      assert {:ok, "No text"} = TemplateEngine.render(template, %{text: ""})
    end

    test "renders inverted section when value is empty list" do
      template = "{{^items}}No items{{/items}}"
      assert {:ok, "No items"} = TemplateEngine.render(template, %{items: []})
    end

    test "renders inverted section when key doesn't exist" do
      template = "{{^missing}}Not found{{/missing}}"
      assert {:ok, "Not found"} = TemplateEngine.render(template, %{})
    end
  end

  describe "render/3 - HTML escaping" do
    test "escapes HTML by default" do
      params = %{html: "<script>alert('xss')</script>"}

      assert {:ok, "&lt;script&gt;alert(&#39;xss&#39;)&lt;/script&gt;"} =
               TemplateEngine.render("{{html}}", params)
    end

    test "escapes common HTML entities" do
      params = %{text: "< > & \" '"}

      assert {:ok, "&lt; &gt; &amp; &quot; &#39;"} =
               TemplateEngine.render("{{text}}", params)
    end

    test "does not escape when escape_html is false" do
      params = %{html: "<b>Bold</b>"}

      assert {:ok, "<b>Bold</b>"} =
               TemplateEngine.render("{{html}}", params, escape_html: false)
    end

    test "raw triple braces skip escaping" do
      params = %{html: "<b>Bold</b>"}
      assert {:ok, "<b>Bold</b>"} = TemplateEngine.render("{{{html}}}", params)
    end
  end

  describe "render/3 - complex templates" do
    test "handles template with multiple features" do
      template = """
      # Report for {{user.name}}

      {{#detailed}}
      **Detailed Analysis**

      Age: {{user.age}}
      City: {{user.address.city}}
      {{/detailed}}

      {{^detailed}}
      Summary only
      {{/detailed}}

      Status: {{status}}
      """

      params = %{
        user: %{
          name: "Alice",
          age: 30,
          address: %{city: "Prague"}
        },
        detailed: true,
        status: "Active"
      }

      {:ok, result} = TemplateEngine.render(template, params)
      assert result =~ "Report for Alice"
      assert result =~ "**Detailed Analysis**"
      assert result =~ "Age: 30"
      assert result =~ "City: Prague"
      assert result =~ "Status: Active"
      refute result =~ "Summary only"
    end

    test "handles nested sections" do
      template = """
      {{#users}}
      User: {{name}}
      {{#active}}
        Status: Active
      {{/active}}
      {{/users}}
      """

      params = %{
        users: [
          %{name: "Alice", active: true},
          %{name: "Bob", active: false}
        ]
      }

      {:ok, result} = TemplateEngine.render(template, params)
      assert result =~ "User: Alice"
      assert result =~ "Status: Active"
      assert result =~ "User: Bob"
    end
  end

  describe "render/3 - edge cases" do
    test "handles empty template" do
      assert {:ok, ""} = TemplateEngine.render("", %{})
    end

    test "handles template with no variables" do
      assert {:ok, "Hello World"} = TemplateEngine.render("Hello World", %{})
    end

    test "handles empty params" do
      assert {:error, {:missing_variable, "name"}} = TemplateEngine.render("{{name}}", %{})
    end

    test "trims whitespace from result" do
      assert {:ok, "Hello"} = TemplateEngine.render("  {{text}}  ", %{text: "Hello"})
    end

    test "preserves internal whitespace" do
      assert {:ok, "Hello  World"} = TemplateEngine.render("{{text}}", %{text: "Hello  World"})
    end

    test "handles special characters in values" do
      params = %{text: "Line1\nLine2\tTabbed"}
      assert {:ok, result} = TemplateEngine.render("{{text}}", params)
      assert result == "Line1\nLine2\tTabbed"
    end
  end

  # Property-based tests
  property "rendered output never contains variable markers" do
    forall {template, params} <- {utf8(), map(utf8(), utf8())} do
      case TemplateEngine.render(template, params, strict: false) do
        {:ok, result} ->
          # Result should not contain unprocessed {{...}} markers
          not String.contains?(result, "{{")

        {:error, _} ->
          true
      end
    end
  end

  property "same input produces same output" do
    forall {template, params} <- {utf8(), map(utf8(), utf8())} do
      result1 = TemplateEngine.render(template, params, strict: false)
      result2 = TemplateEngine.render(template, params, strict: false)
      result1 == result2
    end
  end

  property "escaping is idempotent" do
    forall text <- utf8() do
      params = %{text: text}
      {:ok, escaped1} = TemplateEngine.render("{{text}}", params, escape_html: true)
      # Escaping twice shouldn't change the result
      params2 = %{text: escaped1}
      {:ok, escaped2} = TemplateEngine.render("{{text}}", params2, escape_html: false)
      escaped1 == escaped2
    end
  end
end
