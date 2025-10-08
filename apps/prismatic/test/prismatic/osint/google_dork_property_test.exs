defmodule Prismatic.OSINT.GoogleDorkPropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  alias Prismatic.OSINT.GoogleDork

  describe "slug_from_name/1 property tests" do
    property "slug_from_name always returns lowercase string" do
      check all(name <- string(:printable)) do
        slug = GoogleDork.slug_from_name(name)
        assert slug == String.downcase(slug)
      end
    end

    property "slug_from_name removes all non-alphanumeric characters except hyphens" do
      check all(name <- string(:printable)) do
        slug = GoogleDork.slug_from_name(name)
        # Should only contain lowercase letters, numbers, and hyphens
        assert Regex.match?(~r/^[a-z0-9-]*$/, slug)
      end
    end

    property "slug_from_name is deterministic" do
      check all(name <- string(:printable)) do
        slug1 = GoogleDork.slug_from_name(name)
        slug2 = GoogleDork.slug_from_name(name)
        assert slug1 == slug2
      end
    end

    property "slug_from_name handles empty and whitespace-only strings" do
      check all(
              name <-
                one_of([
                  constant(""),
                  string(:whitespace, min_length: 1, max_length: 10)
                ])
            ) do
        slug = GoogleDork.slug_from_name(name)
        # Empty or whitespace-only strings should produce empty slug
        assert slug == ""
      end
    end

    property "slug_from_name preserves word boundaries with hyphens" do
      check all(
              words <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 10),
                  min_length: 1,
                  max_length: 5
                )
            ) do
        name = Enum.join(words, " ")
        slug = GoogleDork.slug_from_name(name)

        # Should have hyphens between words (if multiple words)
        if length(words) > 1 do
          assert String.contains?(slug, "-")
        end

        # Should not start or end with hyphen
        refute String.starts_with?(slug, "-")
        refute String.ends_with?(slug, "-")
      end
    end

    property "slug_from_name handles unicode characters" do
      check all(name <- string(:utf8)) do
        slug = GoogleDork.slug_from_name(name)
        # Should handle unicode gracefully (remove non-ASCII)
        assert String.valid?(slug)
        assert Regex.match?(~r/^[a-z0-9-]*$/, slug)
      end
    end

    property "slug_from_name handles repeated special characters" do
      check all(
              {prefix, special_chars, suffix} <- {
                string(:alphanumeric, max_length: 5),
                string(:ascii, min_length: 1, max_length: 10),
                string(:alphanumeric, max_length: 5)
              }
            ) do
        name = prefix <> special_chars <> suffix
        slug = GoogleDork.slug_from_name(name)

        # Should not have consecutive hyphens
        refute String.contains?(slug, "--")
      end
    end
  end

  describe "build_query/2 property tests" do
    property "build_query preserves template when no variables provided" do
      check all(template <- string(:printable, max_length: 100)) do
        result = GoogleDork.build_query(template, %{})
        assert result == template
      end
    end

    property "build_query replaces all variable occurrences" do
      check all(
              {var_name, value} <-
                {string(:alphanumeric, min_length: 1, max_length: 10),
                 string(:printable, max_length: 20)}
            ) do
        template = "before {{#{var_name}}} middle {{#{var_name}}} after"
        variables = %{var_name => value}

        result = GoogleDork.build_query(template, variables)

        # All instances should be replaced
        refute String.contains?(result, "{{#{var_name}}}")

        # Value should appear twice
        assert String.contains?(result, value)

        # Count occurrences of value
        value_count =
          result
          |> String.split(value)
          |> length()
          |> Kernel.-(1)

        assert value_count >= 2
      end
    end

    property "build_query handles empty variable values" do
      check all(
              {var_name, template_parts} <- {
                string(:alphanumeric, min_length: 1, max_length: 10),
                list_of(string(:printable, max_length: 20), min_length: 2, max_length: 4)
              }
            ) do
        template = Enum.join(template_parts, "{{#{var_name}}}")
        variables = %{var_name => ""}

        result = GoogleDork.build_query(template, variables)

        # Variable should be replaced with empty string
        refute String.contains?(result, "{{#{var_name}}}")

        # Result should be the template parts joined with empty string
        expected = Enum.join(template_parts, "")
        assert result == expected
      end
    end

    property "build_query ignores unknown variables" do
      check all(
              {known_var, unknown_var, value, template_parts} <- {
                string(:alphanumeric, min_length: 1, max_length: 10),
                string(:alphanumeric, min_length: 1, max_length: 10),
                string(:printable, max_length: 20),
                list_of(string(:printable, max_length: 20), min_length: 3, max_length: 3)
              }
            ) do
        # Ensure variables are different
        if known_var != unknown_var do
          template =
            template_parts
            |> Enum.with_index()
            |> Enum.map(fn
              {part, 0} -> part <> "{{#{known_var}}}"
              {part, 1} -> part <> "{{#{unknown_var}}}"
              {part, _} -> part
            end)
            |> Enum.join("")

          variables = %{known_var => value}

          result = GoogleDork.build_query(template, variables)

          # Known variable should be replaced
          refute String.contains?(result, "{{#{known_var}}}")
          assert String.contains?(result, value)

          # Unknown variable should remain
          assert String.contains?(result, "{{#{unknown_var}}}")
        end
      end
    end

    property "build_query handles special characters in values" do
      check all(
              {var_name, special_value} <- {
                string(:alphanumeric, min_length: 1, max_length: 10),
                one_of([
                  constant("!@#$%^&*()"),
                  constant("<script>alert('xss')</script>"),
                  constant("\"'\\"),
                  constant("{{nested}}"),
                  constant("http://example.com/path?param=value&other=test")
                ])
              }
            ) do
        template = "test {{#{var_name}}} end"
        variables = %{var_name => special_value}

        result = GoogleDork.build_query(template, variables)

        # Should handle special characters gracefully
        assert String.contains?(result, special_value)
        refute String.contains?(result, "{{#{var_name}}}")
      end
    end

    property "build_query is associative for multiple variables" do
      check all(
              {var1, var2, val1, val2} <- {
                string(:alphanumeric, min_length: 1, max_length: 5),
                string(:alphanumeric, min_length: 1, max_length: 5),
                string(:printable, max_length: 10),
                string(:printable, max_length: 10)
              }
            ) do
        # Ensure variables are different
        if var1 != var2 do
          template = "{{#{var1}}} middle {{#{var2}}}"

          # Replace in different orders
          result1 =
            template
            |> GoogleDork.build_query(%{var1 => val1})
            |> GoogleDork.build_query(%{var2 => val2})

          result2 =
            template
            |> GoogleDork.build_query(%{var2 => val2})
            |> GoogleDork.build_query(%{var1 => val1})

          result3 = GoogleDork.build_query(template, %{var1 => val1, var2 => val2})

          # All approaches should give same result
          assert result1 == result3
          assert result2 == result3
          assert result1 == result2
        end
      end
    end
  end

  describe "extract_variables/1 property tests" do
    property "extract_variables finds all variable patterns" do
      check all(
              variables <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 10),
                  min_length: 1,
                  max_length: 5
                )
            ) do
        # Create template with all variables
        template =
          variables
          # Remove duplicates to make test deterministic
          |> Enum.uniq()
          |> Enum.map(&"{{#{&1}}}")
          |> Enum.join(" ")

        result = GoogleDork.extract_variables(template)
        unique_variables = Enum.uniq(variables)

        # Should find all unique variables
        assert length(result) == length(unique_variables)

        # All variables should be found
        for var <- unique_variables do
          assert var in result
        end
      end
    end

    property "extract_variables handles malformed patterns" do
      check all(template <- string(:printable, max_length: 50)) do
        result = GoogleDork.extract_variables(template)

        # Should always return a list
        assert is_list(result)

        # Should only contain valid variable names (if any)
        for var <- result do
          assert is_binary(var)
          assert String.length(var) > 0
        end
      end
    end

    property "extract_variables returns unique variables only" do
      check all(var_name <- string(:alphanumeric, min_length: 1, max_length: 10)) do
        # Create template with repeated variable
        template = "{{#{var_name}}} middle {{#{var_name}}} end {{#{var_name}}}"

        result = GoogleDork.extract_variables(template)

        # Should return variable only once
        assert result == [var_name]
      end
    end

    property "extract_variables preserves order of first occurrence" do
      check all(
              variables <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 8),
                  min_length: 2,
                  max_length: 4
                )
            ) do
        unique_vars = Enum.uniq(variables)

        if length(unique_vars) > 1 do
          # Create template with variables in specific order
          template =
            unique_vars
            |> Enum.map(&"{{#{&1}}}")
            |> Enum.join(" ")

          result = GoogleDork.extract_variables(template)

          # Should preserve order
          assert result == unique_vars
        end
      end
    end

    property "extract_variables handles edge cases" do
      check all(
              template <-
                one_of([
                  constant(""),
                  constant("no variables here"),
                  constant("{{}}"),
                  constant("{ single brace }"),
                  constant("{{unclosed"),
                  constant("unopened}}"),
                  constant("{{a}} {{}} {{b}}"),
                  constant("{{nested {{variable}} }}"),
                  string(:ascii, max_length: 20)
                ])
            ) do
        result = GoogleDork.extract_variables(template)

        # Should handle gracefully
        assert is_list(result)

        # All results should be non-empty strings
        for var <- result do
          assert is_binary(var)
          assert String.length(var) > 0
        end
      end
    end

    property "extract_variables is consistent with build_query" do
      check all(
              {variables, values, template_parts} <- {
                list_of(string(:alphanumeric, min_length: 1, max_length: 8),
                  min_length: 1,
                  max_length: 3
                ),
                list_of(string(:printable, max_length: 10), min_length: 1, max_length: 3),
                list_of(string(:printable, max_length: 10), min_length: 2, max_length: 4)
              }
            ) do
        # Ensure we have same number of variables and values
        var_count = min(length(variables), length(values))
        vars = Enum.take(variables, var_count) |> Enum.uniq()
        vals = Enum.take(values, length(vars))

        if length(vars) > 0 and length(template_parts) > length(vars) do
          # Create template by interleaving template parts with variables
          template =
            vars
            |> Enum.with_index()
            |> Enum.reduce(Enum.at(template_parts, 0, ""), fn {var, i}, acc ->
              acc <> "{{#{var}}}" <> Enum.at(template_parts, i + 1, "")
            end)

          extracted_vars = GoogleDork.extract_variables(template)

          # All extracted variables should be in our original list
          for var <- extracted_vars do
            assert var in vars
          end

          # All our variables should be extracted
          for var <- vars do
            assert var in extracted_vars
          end
        end
      end
    end
  end

  describe "changeset validation property tests" do
    property "changeset requires name and query_template" do
      check all(attrs <- map_of(atom(:alphanumeric), term(), max_length: 10)) do
        # Remove required fields if present
        attrs_without_required =
          attrs
          |> Map.delete(:name)
          |> Map.delete(:query_template)

        changeset = GoogleDork.changeset(%GoogleDork{}, attrs_without_required)

        refute changeset.valid?
        assert changeset.errors[:name]
        assert changeset.errors[:query_template]
      end
    end

    property "changeset accepts valid minimal attributes" do
      check all(
              {name, template} <- {
                string(:alphanumeric, min_length: 1, max_length: 50),
                string(:printable, min_length: 1, max_length: 100)
              }
            ) do
        attrs = %{name: name, query_template: template}
        changeset = GoogleDork.changeset(%GoogleDork{}, attrs)

        assert changeset.valid?
        assert changeset.changes.name == name
        assert changeset.changes.query_template == template
      end
    end

    property "changeset handles various data types gracefully" do
      check all(attrs <- map_of(atom(:alphanumeric), term(), max_length: 10)) do
        # Ensure we have required fields
        valid_attrs =
          Map.merge(attrs, %{
            name: "Test Name",
            query_template: "test template"
          })

        # Should not crash, regardless of input types
        changeset = GoogleDork.changeset(%GoogleDork{}, valid_attrs)

        # Should at least have the required fields valid
        assert changeset.changes.name == "Test Name"
        assert changeset.changes.query_template == "test template"
      end
    end
  end

  # Generators for complex test data
  defp google_dork_attrs do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 50),
          description <- string(:printable, max_length: 200),
          category <- member_of(["Security", "Files", "OSINT", "Development"]),
          template <- google_dork_template(),
          tags <- list_of(string(:alphanumeric, min_length: 1, max_length: 10), max_length: 5),
          difficulty <- member_of(["beginner", "intermediate", "advanced", "expert"]),
          score <- integer(0..100)
        ) do
      %{
        name: name,
        description: description,
        category: category,
        query_template: template,
        tags: tags,
        difficulty: difficulty,
        popularity_score: score
      }
    end
  end

  defp google_dork_template do
    gen all(
          parts <- list_of(string(:printable, max_length: 20), min_length: 1, max_length: 4),
          variables <-
            list_of(string(:alphanumeric, min_length: 1, max_length: 10), max_length: 3)
        ) do
      # Interleave parts with variables
      variables
      |> Enum.with_index()
      |> Enum.reduce(Enum.at(parts, 0, ""), fn {var, i}, acc ->
        acc <> "{{#{var}}}" <> Enum.at(parts, i + 1, "")
      end)
    end
  end
end
