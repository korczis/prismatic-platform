defmodule Prismatic.OSINT.GoogleDorksIntegrationTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.OSINT.{GoogleDorks, GoogleDork}

  @moduletag :integration
  @moduletag :google_dorks

  describe "Google Dorks Integration Tests" do
    test "complete workflow - create, interpolate, validate, execute" do
      # 1. Create a comprehensive dork
      dork_attrs = %{
        name: "Complete Integration Test Dork",
        description: "Comprehensive test covering all functionality",
        category: "Security",
        subcategory: "Authentication",
        query_template: "site:{{domain}} (inurl:{{path}} OR intitle:{{title}}) {{file_type}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "example" => "example.com",
            "required" => true,
            "validation" => ~S"^[a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\.[a-zA-Z]{2,}$"
          },
          %{
            "name" => "path",
            "type" => "select",
            "description" => "URL path patterns",
            "example" => "login",
            "required" => true,
            "options" => ["login", "admin", "signin", "auth"]
          },
          %{
            "name" => "title",
            "type" => "text",
            "description" => "Page title patterns",
            "example" => "login",
            "required" => true
          },
          %{
            "name" => "file_type",
            "type" => "select",
            "description" => "File type restriction",
            "example" => "filetype:php",
            "required" => false,
            "default" => "",
            "options" => ["", "filetype:php", "filetype:html", "filetype:asp"]
          }
        ],
        tags: ["integration", "test", "authentication", "comprehensive"],
        difficulty: "intermediate",
        risk_level: "medium",
        legal_status: "legal",
        use_cases: ["Integration testing", "Workflow validation"],
        target_types: ["web applications", "corporate sites"],
        effectiveness: "high",
        false_positive_rate: "medium",
        intelligence_value: "medium",
        data_sensitivity: "public",
        collection_method: "passive",
        attribution_risk: "low",
        ethical_considerations: ["Test only on authorized targets"],
        legal_notes: "For testing purposes only",
        privacy_impact: "Low",
        author: "Integration Test Suite",
        popularity_score: 75,
        success_rate: 0.85
      }

      # 2. Create the dork
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      assert dork.name == "Complete Integration Test Dork"
      assert length(dork.variables) == 4

      # 3. Test variable validation
      valid_variables = %{
        "domain" => "example.com",
        "path" => "login",
        "title" => "secure login",
        "file_type" => "filetype:php"
      }

      assert validate_all_variables(dork.variables, valid_variables) == :ok

      # 4. Test query interpolation
      interpolated = interpolate_complete_query(dork.query_template, valid_variables)
      expected = "site:example.com (inurl:login OR intitle:secure login) filetype:php"
      assert interpolated == expected

      # 5. Test with defaults (file_type empty)
      minimal_variables = %{
        "domain" => "test.org",
        "path" => "admin",
        "title" => "admin panel"
      }

      interpolated_minimal = interpolate_complete_query(dork.query_template, minimal_variables)
      expected_minimal = "site:test.org (inurl:admin OR intitle:admin panel) "
      assert interpolated_minimal == expected_minimal

      # 6. Test invalid scenarios
      invalid_variables = %{
        # Invalid format
        "domain" => "invalid-domain",
        # Not in options
        "path" => "invalid-option",
        "title" => "test"
      }

      assert validate_all_variables(dork.variables, invalid_variables) ==
               {:error, "Invalid domain format"}

      # 7. Test database operations
      {dorks, pagination} = GoogleDorks.list_google_dorks(page: 1, per_page: 10)
      assert length(dorks) >= 1
      assert pagination.total >= 1

      # 8. Test search functionality
      {search_results, _search_pagination} =
        GoogleDorks.list_google_dorks(search: "Integration Test")

      assert length(search_results) >= 1

      # 9. Test category filtering
      {security_dorks, _security_pagination} =
        GoogleDorks.list_google_dorks(category: "Security")

      assert length(security_dorks) >= 1

      # 10. Test cleanup
      assert {:ok, _deleted} = GoogleDorks.delete_google_dork(dork)

      assert_raise Ecto.NoResultsError, fn ->
        GoogleDorks.get_google_dork!(dork.id)
      end
    end

    test "batch operations - multiple dorks workflow" do
      # Create multiple dorks for batch testing
      dorks_data = [
        %{
          name: "Batch Test Dork 1 - Security",
          description: "First batch test dork",
          category: "Security",
          query_template: "site:{{domain}} inurl:admin",
          variables: [
            %{
              "name" => "domain",
              "type" => "domain",
              "description" => "Target domain",
              "required" => true
            }
          ],
          tags: ["batch", "security", "admin"],
          difficulty: "beginner",
          risk_level: "medium"
        },
        %{
          name: "Batch Test Dork 2 - Files",
          description: "Second batch test dork",
          category: "Files",
          query_template: "site:{{domain}} filetype:pdf {{terms}}",
          variables: [
            %{
              "name" => "domain",
              "type" => "domain",
              "description" => "Target domain",
              "required" => true
            },
            %{
              "name" => "terms",
              "type" => "text",
              "description" => "Search terms",
              "required" => true
            }
          ],
          tags: ["batch", "files", "pdf"],
          difficulty: "intermediate",
          risk_level: "low"
        },
        %{
          name: "Batch Test Dork 3 - OSINT",
          description: "Third batch test dork",
          category: "OSINT",
          query_template: "site:linkedin.com/in {{company}}",
          variables: [
            %{
              "name" => "company",
              "type" => "text",
              "description" => "Company name",
              "required" => true
            }
          ],
          tags: ["batch", "osint", "linkedin"],
          difficulty: "beginner",
          risk_level: "low"
        }
      ]

      # Create all dorks
      created_dorks =
        Enum.map(dorks_data, fn dork_data ->
          {:ok, dork} = GoogleDorks.create_google_dork(dork_data)
          dork
        end)

      assert length(created_dorks) == 3

      # Test batch listing
      {all_dorks, pagination} = GoogleDorks.list_google_dorks(page: 1, per_page: 5)
      assert length(all_dorks) >= 3

      # Test category filtering
      {security_dorks, _} = GoogleDorks.list_google_dorks(category: "Security")
      assert length(security_dorks) >= 1

      {files_dorks, _} = GoogleDorks.list_google_dorks(category: "Files")
      assert length(files_dorks) >= 1

      {osint_dorks, _} = GoogleDorks.list_google_dorks(category: "OSINT")
      assert length(osint_dorks) >= 1

      # Test tag filtering
      {batch_dorks, _} = GoogleDorks.list_google_dorks(tag: "batch")
      assert length(batch_dorks) == 3

      # Test difficulty filtering
      {beginner_dorks, _} = GoogleDorks.list_google_dorks(difficulty: "beginner")
      assert length(beginner_dorks) >= 2

      # Test combined filters
      {filtered_dorks, _} =
        GoogleDorks.list_google_dorks(
          category: "Security",
          difficulty: "beginner",
          tag: "batch"
        )

      assert length(filtered_dorks) >= 1

      # Test batch interpolation
      test_variables = [
        %{"domain" => "example.com"},
        %{"domain" => "files.com", "terms" => "confidential"},
        %{"company" => "Microsoft"}
      ]

      interpolated_queries =
        Enum.zip(created_dorks, test_variables)
        |> Enum.map(fn {dork, vars} ->
          interpolate_complete_query(dork.query_template, vars)
        end)

      expected_queries = [
        "site:example.com inurl:admin",
        "site:files.com filetype:pdf confidential",
        "site:linkedin.com/in Microsoft"
      ]

      assert interpolated_queries == expected_queries

      # Test batch popularity increment
      Enum.each(created_dorks, fn dork ->
        {:ok, updated} = GoogleDorks.increment_popularity(dork)
        assert updated.popularity_score >= dork.popularity_score + 1
      end)

      # Cleanup
      Enum.each(created_dorks, fn dork ->
        GoogleDorks.delete_google_dork(dork)
      end)
    end

    test "edge cases and error handling" do
      # Test empty template
      attrs = %{
        name: "Empty Template Test",
        description: "Test empty query template",
        category: "Testing",
        query_template: "",
        variables: []
      }

      {:ok, dork} = GoogleDorks.create_google_dork(attrs)
      assert dork.query_template == ""

      # Test template with no variables
      attrs_no_vars = %{
        name: "No Variables Test",
        description: "Test template without variables",
        category: "Testing",
        query_template: "site:example.com static query",
        variables: []
      }

      {:ok, dork_static} = GoogleDorks.create_google_dork(attrs_no_vars)

      # Interpolation should return the same template
      interpolated_static = interpolate_complete_query(dork_static.query_template, %{})
      assert interpolated_static == dork_static.query_template

      # Test variable with complex validation
      attrs_complex = %{
        name: "Complex Validation Test",
        description: "Test complex variable validation",
        category: "Testing",
        query_template: "site:{{email_domain}} {{pattern}}",
        variables: [
          %{
            "name" => "email_domain",
            "type" => "email",
            "description" => "Email domain",
            "validation" => "^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$"
          },
          %{
            "name" => "pattern",
            "type" => "text",
            "description" => "Search pattern",
            # Alphanumeric and spaces only
            "validation" => "^[a-zA-Z0-9\\s]+$"
          }
        ]
      }

      {:ok, dork_complex} = GoogleDorks.create_google_dork(attrs_complex)

      # Valid email and pattern
      valid_complex_vars = %{
        "email_domain" => "test@example.com",
        "pattern" => "login page"
      }

      assert validate_all_variables(dork_complex.variables, valid_complex_vars) == :ok

      # Invalid email
      invalid_email_vars = %{
        "email_domain" => "invalid-email",
        "pattern" => "login page"
      }

      assert validate_all_variables(dork_complex.variables, invalid_email_vars) ==
               {:error, "Invalid format for email_domain"}

      # Invalid pattern (special characters)
      invalid_pattern_vars = %{
        "email_domain" => "test@example.com",
        "pattern" => "login@page#test"
      }

      assert validate_all_variables(dork_complex.variables, invalid_pattern_vars) ==
               {:error, "Invalid format for pattern"}

      # Cleanup
      GoogleDorks.delete_google_dork(dork)
      GoogleDorks.delete_google_dork(dork_static)
      GoogleDorks.delete_google_dork(dork_complex)
    end

    test "performance and stress testing" do
      # Create many dorks for performance testing
      large_batch =
        Enum.map(1..50, fn i ->
          %{
            name: "Performance Test Dork #{i}",
            description: "Performance testing dork #{i}",
            category: Enum.random(["Security", "Files", "OSINT", "Development"]),
            query_template: "site:domain#{i}.com test{{i}}",
            variables: [
              %{
                "name" => "i",
                "type" => "text",
                "description" => "Test variable",
                "required" => false
              }
            ],
            tags: ["performance", "test", "batch#{i}"],
            difficulty: "beginner",
            risk_level: "low"
          }
        end)

      # Batch create
      created_dorks =
        Enum.map(large_batch, fn attrs ->
          {:ok, dork} = GoogleDorks.create_google_dork(attrs)
          dork
        end)

      assert length(created_dorks) == 50

      # Test pagination performance
      {paginated_dorks, pagination} = GoogleDorks.list_google_dorks(page: 1, per_page: 20)
      assert length(paginated_dorks) == 20
      assert pagination.total_pages == ceil(50 / 20)

      # Test search performance
      start_time = System.monotonic_time(:millisecond)
      {search_results, _} = GoogleDorks.list_google_dorks(search: "Performance")
      end_time = System.monotonic_time(:millisecond)

      assert length(search_results) >= 1
      # Should complete within 1 second
      assert end_time - start_time < 1000

      # Test category filtering performance
      start = System.monotonic_time(:millisecond)
      {category_results, _} = GoogleDorks.list_google_dorks(category: "Security")
      end_time = System.monotonic_time(:millisecond)

      # Should complete within 500ms
      assert end_time - start < 500

      # Cleanup
      Enum.each(created_dorks, &GoogleDorks.delete_google_dork/1)
    end
  end

  # Helper functions
  defp validate_all_variables(variable_specs, variables) do
    Enum.reduce_while(variable_specs, :ok, fn var_spec, _acc ->
      name = var_spec["name"]
      value = Map.get(variables, name)

      cond do
        var_spec["required"] && is_nil(value) ->
          {:halt, {:error, "Required variable #{name} is missing"}}

        !is_nil(value) && Map.has_key?(var_spec, "validation") ->
          case Regex.match?(~r/#{var_spec["validation"]}/, to_string(value)) do
            true -> {:cont, :ok}
            false -> {:halt, {:error, "Invalid format for #{name}"}}
          end

        var_spec["type"] == "select" && !is_nil(value) ->
          options = Map.get(var_spec, "options", [])

          case value in options do
            true -> {:cont, :ok}
            false -> {:halt, {:error, "Invalid option for #{name}"}}
          end

        true ->
          {:cont, :ok}
      end
    end)
  end

  defp interpolate_complete_query(template, variables) do
    Enum.reduce(variables, template, fn {key, value}, acc ->
      replacement = value || ""
      String.replace(acc, "{{#{key}}}", to_string(replacement))
    end)
  end
end
