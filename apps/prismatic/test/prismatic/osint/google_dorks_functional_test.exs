defmodule Prismatic.OSINT.GoogleDorksFunctionalTest do
  use Prismatic.DataCase, async: false
  
  alias Prismatic.OSINT.{GoogleDorks, GoogleDork}
  
  @moduletag :functional
  @moduletag :google_dorks
  
  describe "Google Dorks Functional Tests" do
    test "security authentication - basic login page discovery" do
      # Test the beginner login page discovery dork
      dork_attrs = %{
        name: "Basic Login Page Discovery",
        description: "Discovers common login pages and authentication portals",
        category: "Security",
        subcategory: "Authentication",
        query_template: "site:{{domain}} (inurl:login OR inurl:signin OR inurl:auth OR intitle:login)",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain to search for login pages",
            "example" => "example.com",
            "required" => true,
            "validation" => "^[a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\\.[a-zA-Z]{2,}$"
          }
        ],
        tags: ["authentication", "login", "portal", "access", "security"],
        difficulty: "beginner",
        risk_level: "low",
        legal_status: "legal",
        use_cases: ["Security auditing", "Penetration testing", "OSINT investigations"],
        target_types: ["corporate websites", "web applications"],
        effectiveness: "high",
        false_positive_rate: "low",
        intelligence_value: "medium",
        data_sensitivity: "public",
        collection_method: "passive",
        attribution_risk: "low",
        ethical_considerations: ["Only search publicly accessible login pages"],
        legal_notes: "Discovers publicly indexed login pages only",
        privacy_impact: "Low",
        author: "OSINT Security Team",
        popularity_score: 95,
        success_rate: 0.89
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      # Test query interpolation
      variables = %{"domain" => "github.com"}
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:github.com (inurl:login OR inurl:signin OR inurl:auth OR intitle:login)"
      assert interpolated_query == expected
      
      # Test validation
      assert validate_variables(dork.variables, variables) == :ok
      
      # Test invalid domain
      invalid_vars = %{"domain" => "invalid-domain"}
      assert validate_variables(dork.variables, invalid_vars) == {:error, "Invalid format for domain"}
    end
    
    test "osint email harvesting - advanced email leak discovery" do
      dork_attrs = %{
        name: "Advanced Email Address Leak Discovery",
        description: "Discovers exposed email addresses in data breaches",
        category: "OSINT",
        subcategory: "Email Harvesting",
        query_template: "site:{{domain}} ({{email_pattern}} OR {{leak_indicator}}) {{file_type}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "example" => "example.com",
            "required" => true,
            "validation" => "^([a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\\.[a-zA-Z]{2,}|\\*\\.[a-zA-Z]{2,})$"
          },
          %{
            "name" => "email_pattern",
            "type" => "select",
            "description" => "Pattern to identify email addresses",
            "example" => "@",
            "required" => true,
            "default" => "@",
            "options" => ["@", "email:", "mailto:", "contact@", "admin@", "support@", "info@"]
          },
          %{
            "name" => "leak_indicator",
            "type" => "select",
            "description" => "Keywords for leaked data",
            "example" => "leaked",
            "required" => false,
            "default" => "leaked",
            "options" => ["leaked", "dump", "breach", "exposed", "database", "backup", "passwords", "credentials"]
          },
          %{
            "name" => "file_type",
            "type" => "select",
            "description" => "File type to focus search",
            "example" => "filetype:txt",
            "required" => false,
            "default" => "",
            "options" => ["", "filetype:txt", "filetype:sql", "filetype:csv", "filetype:log", "filetype:xml", "filetype:json"]
          }
        ],
        tags: ["email", "harvesting", "data-breach", "leak", "osint"],
        difficulty: "advanced",
        risk_level: "high",
        legal_status: "gray-area",
        ethical_considerations: ["CRITICAL: Do not access leaked personal data"],
        legal_notes: "Discovery triggers data protection obligations",
        privacy_impact: "CRITICAL",
        author: "OSINT Threat Intelligence Team",
        popularity_score: 85,
        success_rate: 0.72
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      # Test with all variables
      variables = %{
        "domain" => "github.com",
        "email_pattern" => "@",
        "leak_indicator" => "leaked",
        "file_type" => "filetype:txt"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:github.com (@ OR leaked) filetype:txt"
      assert interpolated_query == expected
      
      # Test with defaults
      minimal_vars = %{"domain" => "github.com"}
      interpolated_minimal = interpolate_query(dork.query_template, minimal_vars, dork.variables)
      expected_minimal = "site:github.com (@ OR leaked) "
      assert interpolated_minimal == expected_minimal
    end
    
    test "files documents - intermediate confidential pdf discovery" do
      dork_attrs = %{
        name: "Intermediate Confidential PDF Discovery",
        description: "Finds potentially confidential PDF documents",
        category: "Files",
        subcategory: "Documents",
        query_template: "site:{{domain}} filetype:pdf ({{confidential_terms}}) -{{exclusions}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "required" => true
          },
          %{
            "name" => "confidential_terms",
            "type" => "text",
            "description" => "Terms indicating confidentiality",
            "example" => "confidential OR internal OR secret",
            "required" => true
          },
          %{
            "name" => "exclusions",
            "type" => "text",
            "description" => "Terms to exclude",
            "example" => "public OR sample OR demo",
            "required" => false,
            "default" => "public OR sample"
          }
        ],
        tags: ["pdf", "documents", "confidential", "files"],
        difficulty: "intermediate",
        risk_level: "medium",
        legal_status: "gray-area",
        effectiveness: "medium",
        false_positive_rate: "medium"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "domain" => "company.com",
        "confidential_terms" => "confidential OR internal",
        "exclusions" => "public OR sample OR demo"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:company.com filetype:pdf (confidential OR internal) -(public OR sample OR demo)"
      assert interpolated_query == expected
    end
    
    test "reconnaissance network mapping - advanced subdomain enumeration" do
      dork_attrs = %{
        name: "Advanced Subdomain Enumeration",
        description: "Discovers subdomains and network infrastructure",
        category: "Reconnaissance",
        subcategory: "Network Mapping",
        query_template: "site:{{domain}} -site:www.{{domain}} ({{subdomain_patterns}})",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "required" => true
          },
          %{
            "name" => "subdomain_patterns",
            "type" => "text",
            "description" => "Common subdomain patterns",
            "example" => "api OR admin OR test OR dev OR staging",
            "required" => true
          }
        ],
        tags: ["subdomain", "reconnaissance", "network", "infrastructure"],
        difficulty: "advanced",
        risk_level: "low",
        legal_status: "legal",
        effectiveness: "high",
        false_positive_rate: "low"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "domain" => "example.com",
        "subdomain_patterns" => "api OR admin OR dev"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:example.com -site:www.example.com (api OR admin OR dev)"
      assert interpolated_query == expected
    end
    
    test "development api security - expert api keys exposure discovery" do
      dork_attrs = %{
        name: "Expert API Keys Exposure Discovery",
        description: "Finds exposed API keys and credentials",
        category: "Development",
        subcategory: "API Security",
        query_template: "site:{{domain}} ({{api_patterns}}) {{file_types}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "required" => true
          },
          %{
            "name" => "api_patterns",
            "type" => "text",
            "description" => "API key patterns",
            "example" => "api_key OR API_KEY OR secret OR token",
            "required" => true
          },
          %{
            "name" => "file_types",
            "type" => "text",
            "description" => "File types to search",
            "example" => "filetype:env OR filetype:config OR filetype:js",
            "required" => true
          }
        ],
        tags: ["api", "keys", "security", "credentials", "exposure"],
        difficulty: "expert",
        risk_level: "critical",
        legal_status: "gray-area",
        ethical_considerations: ["Report discovered vulnerabilities responsibly"],
        effectiveness: "high",
        false_positive_rate: "medium"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "domain" => "github.com",
        "api_patterns" => "api_key OR secret",
        "file_types" => "filetype:env OR filetype:config"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:github.com (api_key OR secret) filetype:env OR filetype:config"
      assert interpolated_query == expected
    end
    
    test "legal case law - expert supreme court decisions discovery" do
      dork_attrs = %{
        name: "Expert Supreme Court Decisions Discovery",
        description: "Finds supreme court and high court decisions",
        category: "Legal",
        subcategory: "Case Law",
        query_template: "site:{{court_domain}} ({{decision_patterns}}) {{file_types}}",
        variables: [
          %{
            "name" => "court_domain",
            "type" => "domain",
            "description" => "Court website domain",
            "example" => "supremecourt.gov",
            "required" => true
          },
          %{
            "name" => "decision_patterns",
            "type" => "text",
            "description" => "Decision and judgment patterns",
            "example" => "judgment OR decision OR ruling OR opinion",
            "required" => true
          },
          %{
            "name" => "file_types",
            "type" => "text",
            "description" => "Legal document file types",
            "example" => "filetype:pdf OR filetype:html",
            "required" => true
          }
        ],
        tags: ["legal", "court", "decisions", "case-law", "judgments"],
        difficulty: "expert",
        risk_level: "low",
        legal_status: "legal",
        effectiveness: "high",
        false_positive_rate: "low"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "court_domain" => "supremecourt.gov",
        "decision_patterns" => "judgment OR decision",
        "file_types" => "filetype:pdf"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:supremecourt.gov (judgment OR decision) filetype:pdf"
      assert interpolated_query == expected
    end
    
    test "academic research papers - intermediate academic paper discovery" do
      dork_attrs = %{
        name: "Intermediate Academic Paper Discovery",
        description: "Finds academic research papers and publications",
        category: "Academic",
        subcategory: "Research Papers",
        query_template: "site:{{academic_domain}} filetype:pdf ({{research_terms}}) {{publication_types}}",
        variables: [
          %{
            "name" => "academic_domain",
            "type" => "domain",
            "description" => "Academic institution domain",
            "example" => "edu",
            "required" => true
          },
          %{
            "name" => "research_terms",
            "type" => "text",
            "description" => "Research and publication terms",
            "example" => "research OR paper OR study OR publication",
            "required" => true
          },
          %{
            "name" => "publication_types",
            "type" => "text",
            "description" => "Publication type indicators",
            "example" => "journal OR conference OR thesis",
            "required" => false,
            "default" => ""
          }
        ],
        tags: ["academic", "research", "papers", "publications", "scholarly"],
        difficulty: "intermediate",
        risk_level: "low",
        legal_status: "legal",
        effectiveness: "medium",
        false_positive_rate: "medium"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "academic_domain" => "harvard.edu",
        "research_terms" => "research OR study",
        "publication_types" => "journal OR conference"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:harvard.edu filetype:pdf (research OR study) journal OR conference"
      assert interpolated_query == expected
    end
    
    test "government procurement - intermediate government contracts discovery" do
      dork_attrs = %{
        name: "Intermediate Government Contracts Discovery",
        description: "Finds government procurement and contract documents",
        category: "Government",
        subcategory: "Procurement",
        query_template: "site:{{gov_domain}} ({{procurement_terms}}) {{file_types}}",
        variables: [
          %{
            "name" => "gov_domain",
            "type" => "domain",
            "description" => "Government domain",
            "example" => "gov",
            "required" => true
          },
          %{
            "name" => "procurement_terms",
            "type" => "text",
            "description" => "Procurement and contract terms",
            "example" => "contract OR procurement OR tender OR RFP",
            "required" => true
          },
          %{
            "name" => "file_types",
            "type" => "text",
            "description" => "Document file types",
            "example" => "filetype:pdf OR filetype:doc OR filetype:xls",
            "required" => true
          }
        ],
        tags: ["government", "procurement", "contracts", "tenders", "RFP"],
        difficulty: "intermediate",
        risk_level: "low",
        legal_status: "legal",
        effectiveness: "medium",
        false_positive_rate: "low"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "gov_domain" => "usa.gov",
        "procurement_terms" => "contract OR procurement",
        "file_types" => "filetype:pdf"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:usa.gov (contract OR procurement) filetype:pdf"
      assert interpolated_query == expected
    end
    
    test "business competitive intelligence - intermediate company presentations discovery" do
      dork_attrs = %{
        name: "Intermediate Company Presentations Discovery",
        description: "Finds company presentations and investor materials",
        category: "Business",
        subcategory: "Competitive Intelligence",
        query_template: "site:{{company_domain}} filetype:pdf ({{presentation_terms}}) -{{exclusions}}",
        variables: [
          %{
            "name" => "company_domain",
            "type" => "domain",
            "description" => "Company domain",
            "required" => true
          },
          %{
            "name" => "presentation_terms",
            "type" => "text",
            "description" => "Presentation and investor terms",
            "example" => "presentation OR investor OR quarterly OR earnings",
            "required" => true
          },
          %{
            "name" => "exclusions",
            "type" => "text",
            "description" => "Terms to exclude",
            "example" => "job OR career OR press-release",
            "required" => false,
            "default" => "job OR career"
          }
        ],
        tags: ["business", "competitive", "intelligence", "presentations", "investor"],
        difficulty: "intermediate",
        risk_level: "low",
        legal_status: "legal", 
        effectiveness: "medium",
        false_positive_rate: "medium"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "company_domain" => "apple.com",
        "presentation_terms" => "presentation OR investor",
        "exclusions" => "job OR career OR press-release"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:apple.com filetype:pdf (presentation OR investor) -(job OR career OR press-release)"
      assert interpolated_query == expected
    end
    
    test "osint social media - beginner linkedin profile discovery" do
      dork_attrs = %{
        name: "Beginner LinkedIn Profile Discovery",
        description: "Finds LinkedIn profiles and professional information",
        category: "OSINT",
        subcategory: "Social Media",
        query_template: "site:linkedin.com/in {{company}} ({{role_patterns}})",
        variables: [
          %{
            "name" => "company",
            "type" => "text",
            "description" => "Company name to search for",
            "example" => "Microsoft",
            "required" => true
          },
          %{
            "name" => "role_patterns",
            "type" => "text",
            "description" => "Job role patterns",
            "example" => "engineer OR manager OR director",
            "required" => false,
            "default" => ""
          }
        ],
        tags: ["linkedin", "social-media", "professional", "osint"],
        difficulty: "beginner",
        risk_level: "low",
        legal_status: "legal",
        effectiveness: "medium",
        false_positive_rate: "medium"
      }
      
      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)
      
      variables = %{
        "company" => "Microsoft",
        "role_patterns" => "engineer OR developer"
      }
      
      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "site:linkedin.com/in Microsoft (engineer OR developer)"
      assert interpolated_query == expected
    end
  end
  
  # Helper functions for testing
  defp interpolate_query(template, variables, variable_definitions \\ []) do
    # Process all variables in one pass to handle both regular and negated patterns
    Enum.reduce(variable_definitions, template, fn var_def, acc ->
      name = var_def["name"]
      value = Map.get(variables, name, var_def["default"] || "")
      
      # Replace both {{var}} and -{{var}} patterns
      # For negated patterns, add parentheses around the value
      acc
      |> String.replace("-{{#{name}}}", "-(#{value})")
      |> String.replace("{{#{name}}}", to_string(value))
    end)
  end
  
  defp validate_variables(variable_specs, variables) do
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
        
        true ->
          {:cont, :ok}
      end
    end)
  end
end
