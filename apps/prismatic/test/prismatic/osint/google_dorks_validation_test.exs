defmodule Prismatic.OSINT.GoogleDorksValidationTest do
  use Prismatic.DataCase, async: false
  
  alias Prismatic.OSINT.{GoogleDorks, GoogleDork}
  
  @moduletag :validation
  @moduletag :google_dorks
  
  describe "Google Dorks Validation Tests" do
    test "validates all required fields are present" do
      # Test missing required fields
      attrs = %{
        name: "Test Dork"
        # Missing query_template and other required fields
      }
      
      {:error, changeset} = GoogleDorks.create_google_dork(attrs)
      
      assert %{query_template: ["can't be blank"]} = errors_on(changeset)
      assert %{category: ["can't be blank"]} = errors_on(changeset)
    end
    
    test "validates query template format" do
      attrs = %{
        name: "Invalid Template Dork",
        description: "Test invalid template",
        category: "Testing",
        query_template: "invalid template without variables",  # No {{variables}}
        variables: [%{
          "name" => "domain",
          "type" => "text",
          "description" => "Domain",
          "required" => true
        }]
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(attrs)
      
      # Should validate that template contains referenced variables
      assert validate_template_variables(dork.query_template, dork.variables) == 
             {:error, "Template references variables not defined in variables list"}
    end
    
    test "validates variable definitions" do
      attrs = %{
        name: "Invalid Variables Dork",
        description: "Test invalid variables",
        category: "Testing",
        query_template: "site:{{domain}} test",
        variables: [%{
          # Missing required fields in variable definition
          "name" => "domain"
          # Missing type, description, required
        }]
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(attrs)
      
      assert validate_variable_definitions(dork.variables) == 
             {:error, "Variable definition missing required fields"}
    end
    
    test "validates domain variable format" do
      dork = %GoogleDork{
        query_template: "site:{{domain}} test",
        variables: [%{
          "name" => "domain",
          "type" => "domain",
          "description" => "Target domain",
          "validation" => "^[a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\\.[a-zA-Z]{2,}$"
        }]
      }
      
      # Valid domains
      assert validate_domain("example.com", dork.variables) == :ok
      assert validate_domain("sub.example.co.uk", dork.variables) == :ok
      
      # Invalid domains
      assert validate_domain("invalid", dork.variables) == {:error, "Invalid domain format"}
      assert validate_domain("-invalid.com", dork.variables) == {:error, "Invalid domain format"}
      assert validate_domain("invalid-.com", dork.variables) == {:error, "Invalid domain format"}
    end
    
    test "validates select variable options" do
      dork = %GoogleDork{
        query_template: "site:{{domain}} {{file_type}}",
        variables: [
          %{
            "name" => "file_type",
            "type" => "select",
            "description" => "File type",
            "options" => ["filetype:pdf", "filetype:doc", "filetype:txt"]
          }
        ]
      }
      
      # Valid options
      assert validate_select_option("file_type", "filetype:pdf", dork.variables) == :ok
      assert validate_select_option("file_type", "filetype:doc", dork.variables) == :ok
      
      # Invalid options
      assert validate_select_option("file_type", "filetype:exe", dork.variables) == 
             {:error, "Invalid option for file_type"}
    end
    
    test "validates risk and difficulty levels" do
      valid_risks = ["low", "medium", "high", "critical"]
      valid_difficulties = ["beginner", "intermediate", "advanced", "expert"]
      
      Enum.each(valid_risks, fn risk ->
        attrs = %{
          name: "Risk Test #{risk}",
          description: "Test risk level",
          category: "Testing",
          query_template: "test query",
          risk_level: risk
        }
        
        {:ok, dork} = GoogleDorks.create_google_dork(attrs)
        assert dork.risk_level == risk
      end)
      
      Enum.each(valid_difficulties, fn difficulty ->
        attrs = %{
          name: "Difficulty Test #{difficulty}",
          description: "Test difficulty level",
          category: "Testing",
          query_template: "test query",
          difficulty: difficulty
        }
        
        {:ok, dork} = GoogleDorks.create_google_dork(attrs)
        assert dork.difficulty == difficulty
      end)
    end
    
    test "validates legal status" do
      valid_statuses = ["legal", "gray-area", "potentially-illegal"]
      
      Enum.each(valid_statuses, fn status ->
        attrs = %{
          name: "Legal Test #{status}",
          description: "Test legal status",
          category: "Testing",
          query_template: "test query",
          legal_status: status
        }
        
        {:ok, dork} = GoogleDorks.create_google_dork(attrs)
        assert dork.legal_status == status
      end)
    end
    
    test "validates tags format" do
      attrs = %{
        name: "Tags Test",
        description: "Test tags",
        category: "Testing",
        query_template: "test query",
        tags: ["valid", "tags", "here"]
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(attrs)
      assert is_list(dork.tags)
      assert length(dork.tags) == 3
      
      # Test empty tags
      attrs_empty = Map.put(attrs, :tags, [])
      {:ok, dork_empty} = GoogleDorks.create_google_dork(attrs_empty)
      assert dork_empty.tags == []
    end
    
    test "validates popularity score range" do
      # Test valid scores
      valid_scores = [0, 50, 100]
      
      Enum.each(valid_scores, fn score ->
        attrs = %{
          name: "Popularity Test #{score}",
          description: "Test popularity",
          category: "Testing",
          query_template: "test query",
          popularity_score: score
        }
        
        {:ok, dork} = GoogleDorks.create_google_dork(attrs)
        assert dork.popularity_score == score
      end)
    end
    
    test "validates success rate range" do
      # Test valid success rates (0.0 to 1.0)
      valid_rates = [0.0, 0.5, 0.89, 1.0]
      
      Enum.each(valid_rates, fn rate ->
        attrs = %{
          name: "Success Rate Test #{rate}",
          description: "Test success rate",
          category: "Testing",
          query_template: "test query",
          success_rate: rate
        }
        
        {:ok, dork} = GoogleDorks.create_google_dork(attrs)
        assert dork.success_rate == rate
      end)
    end
  end
  
  describe "Template Variable Interpolation Tests" do
    test "interpolates single variable" do
      template = "site:{{domain}} test"
      variables = %{"domain" => "example.com"}
      
      result = interpolate_template(template, variables)
      assert result == "site:example.com test"
    end
    
    test "interpolates multiple variables" do
      template = "site:{{domain}} filetype:{{file_type}} {{terms}}"
      variables = %{
        "domain" => "example.com",
        "file_type" => "pdf",
        "terms" => "confidential"
      }
      
      result = interpolate_template(template, variables)
      assert result == "site:example.com filetype:pdf confidential"
    end
    
    test "handles missing variables" do
      template = "site:{{domain}} filetype:{{file_type}}"
      variables = %{"domain" => "example.com"}  # Missing file_type
      
      result = interpolate_template(template, variables)
      assert result == "site:example.com filetype:"  # Should leave empty
    end
    
    test "handles empty variables map" do
      template = "site:{{domain}} test"
      variables = %{}
      
      result = interpolate_template(template, variables)
      assert result == "site: test"
    end
    
    test "handles repeated variables" do
      template = "site:{{domain}} -site:{{domain}} {{domain}}"
      variables = %{"domain" => "example.com"}
      
      result = interpolate_template(template, variables)
      assert result == "site:example.com -site:example.com example.com"
    end
  end
  
  describe "Query Syntax Validation Tests" do
    test "validates Google search operators" do
      valid_operators = ["site:", "inurl:", "intitle:", "filetype:", "intext:", "ext:", "allintitle:", "allinurl:"]
      
      Enum.each(valid_operators, fn operator ->
        query = "#{operator}example.com test"
        assert validate_google_operators(query) == :ok
      end)
    end
    
    test "detects invalid operators" do
      invalid_queries = [
        "invalid:example.com test",
        "site:example.com invalid:test",
        "broken_operator test"
      ]
      
      Enum.each(invalid_queries, fn query ->
        assert validate_google_operators(query) == {:error, "Invalid Google search operators detected"}
      end)
    end
    
    test "validates operator syntax" do
      valid_queries = [
        "site:example.com",
        "site:example.com filetype:pdf",
        "inurl:admin intitle:login"
      ]
      
      Enum.each(valid_queries, fn query ->
        assert validate_operator_syntax(query) == :ok
      end)
      
      invalid_queries = [
        "site:",  # Missing domain
        "filetype:",  # Missing file type
        "site:example.com filetype:"  # Missing file type after operator
      ]
      
      Enum.each(invalid_queries, fn query ->
        assert validate_operator_syntax(query) == {:error, "Invalid operator syntax"}
      end)
    end
  end
  
  # Helper validation functions
  defp validate_template_variables(template, variables) do
    variable_names = Enum.map(variables, & &1["name"])
    
    template_variables = 
      Regex.scan(~r/\{\{([^}]+)\}\}/, template)
      |> Enum.map(fn [_, var_name] -> var_name end)
      |> Enum.uniq()
    
    case Enum.all?(template_variables, fn var -> var in variable_names end) do
      true -> :ok
      false -> {:error, "Template references variables not defined in variables list"}
    end
  end
  
  defp validate_variable_definitions(variables) do
    required_fields = ["name", "type", "description"]
    
    Enum.reduce_while(variables, :ok, fn variable, _acc ->
      missing_fields = Enum.filter(required_fields, fn field -> 
        is_nil(Map.get(variable, field)) or Map.get(variable, field) == ""
      end)
      
      case missing_fields do
        [] -> {:cont, :ok}
        _ -> {:halt, {:error, "Variable definition missing required fields"}}
      end
    end)
  end
  
  defp validate_domain(domain, variables) do
    domain_var = Enum.find(variables, fn var -> var["name"] == "domain" end)
    
    if domain_var && Map.has_key?(domain_var, "validation") do
      case Regex.match?(~r/#{domain_var["validation"]}/, domain) do
        true -> :ok
        false -> {:error, "Invalid domain format"}
      end
    else
      :ok
    end
  end
  
  defp validate_select_option(var_name, value, variables) do
    var_def = Enum.find(variables, fn var -> var["name"] == var_name end)
    
    if var_def && var_def["type"] == "select" do
      options = Map.get(var_def, "options", [])
      
      case value in options do
        true -> :ok
        false -> {:error, "Invalid option for #{var_name}"}
      end
    else
      :ok
    end
  end
  
  defp interpolate_template(template, variables) do
    Enum.reduce(variables, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end
  
  defp validate_google_operators(query) do
    valid_operators = ["site:", "inurl:", "intitle:", "filetype:", "intext:", "ext:", "allintitle:", "allinurl:"]
    
    operators_in_query = 
      Regex.scan(~r/\b\w+:/, query)
      |> Enum.map(fn [op] -> op end)
    
    invalid_operators = Enum.filter(operators_in_query, fn op -> 
      op not in valid_operators
    end)
    
    case invalid_operators do
      [] -> :ok
      _ -> {:error, "Invalid Google search operators detected"}
    end
  end
  
  defp validate_operator_syntax(query) do
    # Check for operators without values
    invalid_patterns = [
      ~r/\bsite:\s*$/,           # site: without domain
      ~r/\bfiletype:\s*$/,      # filetype: without type
      ~r/\binurl:\s*$/,         # inurl: without path
      ~r/\bintitle:\s*$/,       # intitle: without title
      ~r/\bintext:\s*$/         # intext: without text
    ]
    
    case Enum.any?(invalid_patterns, fn pattern -> Regex.match?(pattern, query) end) do
      true -> {:error, "Invalid operator syntax"}
      false -> :ok
    end
  end
end
