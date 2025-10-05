defmodule Prismatic.PromptEngine.TemplateEngine do
  @moduledoc """
  Template engine for variable injection in prompts.

  Provides Mustache-style template rendering with `{{variable}}` syntax
  and support for conditional sections.

  ## Features

  - Simple variable injection: `{{variable_name}}`
  - Nested object access: `{{user.name}}`, `{{company.address.city}}`
  - Conditional sections: `{{#condition}}...{{/condition}}`
  - Inverted sections: `{{^condition}}...{{/condition}}`
  - HTML escaping by default
  - Raw output: `{{{raw_html}}}`

  ## Template Syntax

  ### Variable Injection

  ```
  Hello {{user_name}}!
  Your email is {{email}}.
  ```

  With params: `%{user_name: "Alice", email: "alice@example.com"}`
  Result: `"Hello Alice!\nYour email is alice@example.com."`

  ### Nested Access

  ```
  Company: {{company.name}}
  Address: {{company.address.city}}, {{company.address.country}}
  ```

  With params:
  ```elixir
  %{
    company: %{
      name: "Prismatic",
      address: %{city: "Prague", country: "CZ"}
    }
  }
  ```

  ### Conditional Sections

  ```
  {{#include_social}}
  Analyze social media presence.
  {{/include_social}}
  ```

  With params: `%{include_social: true}` → renders section
  With params: `%{include_social: false}` → omits section

  ### Inverted Sections

  ```
  {{^exclude_details}}
  Include detailed analysis.
  {{/exclude_details}}
  ```

  With params: `%{exclude_details: false}` → renders section
  With params: `%{exclude_details: true}` → omits section

  ## Examples

      iex> alias Prismatic.PromptEngine.TemplateEngine
      iex> TemplateEngine.render("Hello {{name}}!", %{name: "Alice"})
      {:ok, "Hello Alice!"}

      iex> alias Prismatic.PromptEngine.TemplateEngine
      iex> TemplateEngine.render("{{user.name}} from {{user.city}}", %{user: %{name: "Bob", city: "Prague"}})
      {:ok, "Bob from Prague"}

      iex> alias Prismatic.PromptEngine.TemplateEngine
      iex> TemplateEngine.render("Report{{#detailed}} with details{{/detailed}}", %{detailed: true})
      {:ok, "Report with details"}

      iex> alias Prismatic.PromptEngine.TemplateEngine
      iex> TemplateEngine.render("Hello {{missing}}", %{})
      {:error, {:missing_variable, "missing"}}
  """

  @doc """
  Render a template with variable substitution.

  ## Parameters

  - `template` - Template string with `{{variable}}` placeholders
  - `params` - Map of variables to inject

  ## Options

  - `:strict` - If false, missing variables return empty string (default: true)
  - `:escape_html` - If true, escape HTML in variables (default: true)

  ## Examples

      iex> TemplateEngine.render("Hello {{name}}", %{name: "World"})
      {:ok, "Hello World"}

      iex> TemplateEngine.render("Hello {{name}}", %{}, strict: false)
      {:ok, "Hello"}

      iex> TemplateEngine.render("{{html}}", %{html: "<b>Bold</b>"}, escape_html: false)
      {:ok, "<b>Bold</b>"}

      iex> TemplateEngine.render("{{#show}}visible{{/show}}", %{show: true})
      {:ok, "visible"}

      iex> TemplateEngine.render("{{user.name}}", %{user: %{name: "Alice"}})
      {:ok, "Alice"}
  """
  @spec render(String.t(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def render(template, params \\ %{}, opts \\ []) when is_binary(template) and is_map(params) do
    strict = Keyword.get(opts, :strict, true)
    escape_html = Keyword.get(opts, :escape_html, true)

    context = %{
      params: params,
      strict: strict,
      escape_html: escape_html
    }

    case render_template(template, context) do
      {:ok, result} -> {:ok, String.trim(result)}
      error -> error
    end
  end

  # Private Functions

  defp render_template(template, context) do
    # Process template in order:
    # 1. Conditional sections {{#...}}...{{/...}}
    # 2. Inverted sections {{^...}}...{{/...}}
    # 3. Raw variables {{{...}}}
    # 4. Regular variables {{...}}

    with {:ok, processed} <- process_sections(template, context),
         {:ok, processed} <- process_inverted_sections(processed, context),
         {:ok, processed} <- process_raw_variables(processed, context),
         {:ok, processed} <- process_variables(processed, context) do
      {:ok, processed}
    end
  end

  defp process_sections(template, context) do
    # Match {{#key}}...{{/key}} patterns
    regex = ~r/\{\{#(\w+(?:\.\w+)*)\}\}(.*?)\{\{\/\1\}\}/s

    result =
      Regex.replace(regex, template, fn _, key, content ->
        case get_value(key, context.params) do
          {:ok, value} when value in [true, 1, "true", "1"] ->
            # Render section
            content

          {:ok, value} when is_list(value) and value != [] ->
            # Render for each item in list
            Enum.map_join(value, "", fn item ->
              case render_template(content, %{context | params: item}) do
                {:ok, rendered} -> rendered
                _ -> ""
              end
            end)

          _ ->
            # Omit section
            ""
        end
      end)

    {:ok, result}
  end

  defp process_inverted_sections(template, context) do
    # Match {{^key}}...{{/key}} patterns (inverted)
    regex = ~r/\{\{\^(\w+(?:\.\w+)*)\}\}(.*?)\{\{\/\1\}\}/s

    result =
      Regex.replace(regex, template, fn _, key, content ->
        case get_value(key, context.params) do
          {:ok, value} when value in [false, 0, nil, "", [], "false", "0"] ->
            # Render section (inverted)
            content

          {:error, _} ->
            # Key not found - render section in inverted mode
            content

          _ ->
            # Omit section
            ""
        end
      end)

    {:ok, result}
  end

  defp process_raw_variables(template, context) do
    # Match {{{key}}} patterns (no HTML escaping)
    regex = ~r/\{\{\{(\w+(?:\.\w+)*)\}\}\}/

    result =
      Regex.replace(regex, template, fn _, key ->
        case get_value(key, context.params) do
          {:ok, value} ->
            to_string(value)

          {:error, {:missing_variable, _}} when not context.strict ->
            ""

          {:error, reason} ->
            throw({:error, reason})
        end
      end)

    {:ok, result}
  catch
    {:error, reason} -> {:error, reason}
  end

  defp process_variables(template, context) do
    # Match {{key}} patterns
    regex = ~r/\{\{(\w+(?:\.\w+)*)\}\}/

    result =
      Regex.replace(regex, template, fn _, key ->
        case get_value(key, context.params) do
          {:ok, value} ->
            value_str = to_string(value)

            if context.escape_html do
              escape_html(value_str)
            else
              value_str
            end

          {:error, {:missing_variable, _}} when not context.strict ->
            ""

          {:error, reason} ->
            throw({:error, reason})
        end
      end)

    {:ok, result}
  catch
    {:error, reason} -> {:error, reason}
  end

  defp get_value(key, params) when is_binary(key) do
    # Handle nested keys like "user.name"
    keys = String.split(key, ".")
    get_nested_value(keys, params)
  end

  defp get_nested_value([key], params) do
    atom_key = String.to_existing_atom(key)

    case Map.fetch(params, atom_key) do
      {:ok, value} -> {:ok, value}
      :error -> handle_missing_key(key, params)
    end
  rescue
    ArgumentError ->
      # Atom doesn't exist, try string key
      handle_missing_key(key, params)
  end

  defp get_nested_value([key | rest], params) do
    atom_key = String.to_existing_atom(key)

    case Map.fetch(params, atom_key) do
      {:ok, nested} when is_map(nested) ->
        get_nested_value(rest, nested)

      {:ok, _} ->
        {:error, {:not_a_map, key}}

      :error ->
        handle_missing_key(key, params)
    end
  rescue
    ArgumentError ->
      handle_missing_key(key, params)
  end

  defp handle_missing_key(key, params) do
    # Try string key as fallback
    case Map.fetch(params, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, {:missing_variable, key}}
    end
  end

  defp escape_html(string) do
    string
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end
end
