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
        query_template:
          "site:{{domain}} (inurl:login OR inurl:signin OR inurl:auth OR intitle:login)",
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

      assert validate_variables(dork.variables, invalid_vars) ==
               {:error, "Invalid format for domain"}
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
            "validation" =>
              "^([a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\\.[a-zA-Z]{2,}|\\*\\.[a-zA-Z]{2,})$"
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
            "options" => [
              "leaked",
              "dump",
              "breach",
              "exposed",
              "database",
              "backup",
              "passwords",
              "credentials"
            ]
          },
          %{
            "name" => "file_type",
            "type" => "select",
            "description" => "File type to focus search",
            "example" => "filetype:txt",
            "required" => false,
            "default" => "",
            "options" => [
              "",
              "filetype:txt",
              "filetype:sql",
              "filetype:csv",
              "filetype:log",
              "filetype:xml",
              "filetype:json"
            ]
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

      expected =
        "site:company.com filetype:pdf (confidential OR internal) -(public OR sample OR demo)"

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
        query_template:
          "site:{{academic_domain}} filetype:pdf ({{research_terms}}) {{publication_types}}",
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
        query_template:
          "site:{{company_domain}} filetype:pdf ({{presentation_terms}}) -{{exclusions}}",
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

      expected =
        "site:apple.com filetype:pdf (presentation OR investor) -(job OR career OR press-release)"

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

    test "vulnerabilities - expert sql error discovery" do
      dork_attrs = %{
        name: "Expert SQL Error Discovery",
        description: "Finds SQL error messages and database vulnerabilities",
        category: "Vulnerabilities",
        subcategory: "SQL Injection",
        query_template: "site:{{domain}} ({{sql_errors}}) ({{db_types}}) -{{exclusions}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "example" => "example.com",
            "required" => true,
            "validation" => "^[a-zA-Z0-9][a-zA-Z0-9-]{1,61}[a-zA-Z0-9]\\.[a-zA-Z]{2,}$"
          },
          %{
            "name" => "sql_errors",
            "type" => "text",
            "description" => "SQL error patterns",
            "example" => "sql syntax OR mysql_fetch OR ora-00906",
            "required" => true
          },
          %{
            "name" => "db_types",
            "type" => "text",
            "description" => "Database type indicators",
            "example" => "mysql OR oracle OR postgresql",
            "required" => false,
            "default" => "mysql OR oracle"
          },
          %{
            "name" => "exclusions",
            "type" => "text",
            "description" => "Terms to exclude",
            "example" => "documentation OR tutorial",
            "required" => false,
            "default" => "documentation"
          }
        ],
        tags: ["sql", "injection", "vulnerability", "database", "error"],
        difficulty: "expert",
        risk_level: "critical",
        legal_status: "gray-area",
        ethical_considerations: [
          "Report vulnerabilities responsibly",
          "Do not exploit found vulnerabilities"
        ],
        effectiveness: "high",
        false_positive_rate: "low"
      }

      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)

      variables = %{
        "domain" => "testapp.com",
        "sql_errors" => "sql syntax OR mysql_fetch",
        "db_types" => "mysql OR postgresql",
        "exclusions" => "documentation OR tutorial"
      }

      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)

      expected =
        "site:testapp.com (sql syntax OR mysql_fetch) (mysql OR postgresql) -(documentation OR tutorial)"

      assert interpolated_query == expected

      # Test validation
      assert validate_variables(dork.variables, variables) == :ok

      # Test invalid domain
      invalid_vars = %{"domain" => "invalid..domain", "sql_errors" => "sql syntax"}

      assert validate_variables(dork.variables, invalid_vars) ==
               {:error, "Invalid format for domain"}

      # Test missing required variable
      missing_vars = %{"domain" => "testapp.com"}

      assert validate_variables(dork.variables, missing_vars) ==
               {:error, "Required variable sql_errors is missing"}
    end

    test "exposed credentials - expert password file discovery" do
      dork_attrs = %{
        name: "Expert Password File Discovery",
        description: "Finds exposed password files and credentials",
        category: "Exposed Credentials",
        subcategory: "Password Files",
        query_template:
          "site:{{domain}} ({{file_patterns}}) ({{password_indicators}}) {{file_types}}",
        variables: [
          %{
            "name" => "domain",
            "type" => "domain",
            "description" => "Target domain",
            "example" => "example.com",
            "required" => true
          },
          %{
            "name" => "file_patterns",
            "type" => "select",
            "description" => "File patterns indicating credentials",
            "example" => "passwords OR credentials OR secrets",
            "required" => true,
            "options" => ["passwords", "credentials", "secrets", "keys", "config", "auth"]
          },
          %{
            "name" => "password_indicators",
            "type" => "text",
            "description" => "Indicators of password files",
            "example" => "passwd OR .htpasswd OR shadow",
            "required" => false,
            "default" => "passwd OR .htpasswd"
          },
          %{
            "name" => "file_types",
            "type" => "select",
            "description" => "File types to search",
            "example" => "filetype:txt OR filetype:conf",
            "required" => false,
            "default" => "",
            "options" => [
              "",
              "filetype:txt",
              "filetype:conf",
              "filetype:cfg",
              "filetype:ini",
              "filetype:env"
            ]
          }
        ],
        tags: ["passwords", "credentials", "exposed", "security", "files"],
        difficulty: "expert",
        risk_level: "critical",
        legal_status: "illegal",
        ethical_considerations: [
          "CRITICAL: Do not access exposed credentials",
          "Report immediately"
        ],
        legal_notes: "Accessing exposed credentials is illegal",
        privacy_impact: "CRITICAL",
        effectiveness: "high",
        false_positive_rate: "low"
      }

      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)

      variables = %{
        "domain" => "github.com",
        "file_patterns" => "passwords OR secrets",
        "password_indicators" => "passwd OR .htpasswd OR shadow",
        "file_types" => "filetype:txt OR filetype:conf"
      }

      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)

      expected =
        "site:github.com (passwords OR secrets) (passwd OR .htpasswd OR shadow) filetype:txt OR filetype:conf"

      assert interpolated_query == expected

      # Test with defaults
      minimal_vars = %{
        "domain" => "github.com",
        "file_patterns" => "credentials"
      }

      interpolated_minimal = interpolate_query(dork.query_template, minimal_vars, dork.variables)
      expected_minimal = "site:github.com (credentials) (passwd OR .htpasswd) "
      assert interpolated_minimal == expected_minimal
    end

    test "network infrastructure - advanced port scanner discovery" do
      dork_attrs = %{
        name: "Advanced Port Scanner Discovery",
        description: "Finds exposed port scanning services and network tools",
        category: "Network Infrastructure",
        subcategory: "Scanning Tools",
        query_template: "({{scanner_types}}) ({{interface_indicators}}) -{{exclusions}}",
        variables: [
          %{
            "name" => "scanner_types",
            "type" => "select",
            "description" => "Types of port scanners",
            "example" => "nmap OR masscan OR zmap",
            "required" => true,
            "options" => ["nmap", "masscan", "zmap", "unicornscan", "angry IP scanner"]
          },
          %{
            "name" => "interface_indicators",
            "type" => "text",
            "description" => "Web interface indicators",
            "example" => "web interface OR online OR browser",
            "required" => false,
            "default" => "web interface"
          },
          %{
            "name" => "exclusions",
            "type" => "text",
            "description" => "Terms to exclude",
            "example" => "download OR tutorial OR documentation",
            "required" => false,
            "default" => "download OR tutorial"
          }
        ],
        tags: ["network", "scanning", "ports", "infrastructure", "tools"],
        difficulty: "advanced",
        risk_level: "medium",
        legal_status: "gray-area",
        effectiveness: "medium",
        false_positive_rate: "medium"
      }

      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)

      variables = %{
        "scanner_types" => "nmap OR masscan",
        "interface_indicators" => "online OR browser",
        "exclusions" => "download OR tutorial OR documentation"
      }

      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)
      expected = "(nmap OR masscan) (online OR browser) -(download OR tutorial OR documentation)"
      assert interpolated_query == expected
    end

    test "cloud storage - expert aws s3 bucket discovery" do
      dork_attrs = %{
        name: "Expert AWS S3 Bucket Discovery",
        description: "Finds exposed AWS S3 buckets and cloud storage",
        category: "Cloud Storage",
        subcategory: "AWS S3",
        query_template:
          "site:s3.amazonaws.com ({{bucket_patterns}}) ({{content_indicators}}) -{{exclusions}}",
        variables: [
          %{
            "name" => "bucket_patterns",
            "type" => "text",
            "description" => "S3 bucket naming patterns",
            "example" => "{{company}} OR {{company}}-backup OR {{company}}-files",
            "required" => true
          },
          %{
            "name" => "content_indicators",
            "type" => "text",
            "description" => "Indicators of bucket contents",
            "example" => "backup OR database OR logs OR assets",
            "required" => false,
            "default" => "backup OR database"
          },
          %{
            "name" => "exclusions",
            "type" => "text",
            "description" => "Terms to exclude",
            "example" => "private OR internal OR restricted",
            "required" => false,
            "default" => "private"
          }
        ],
        tags: ["aws", "s3", "cloud", "storage", "buckets"],
        difficulty: "expert",
        risk_level: "high",
        legal_status: "gray-area",
        ethical_considerations: ["Only access publicly available buckets"],
        effectiveness: "high",
        false_positive_rate: "low"
      }

      {:ok, dork} = GoogleDorks.create_google_dork(dork_attrs)

      variables = %{
        "bucket_patterns" => "acme-corp OR acme-backup",
        "content_indicators" => "backup OR logs OR assets",
        "exclusions" => "private OR internal OR restricted"
      }

      interpolated_query = interpolate_query(dork.query_template, variables, dork.variables)

      expected =
        "site:s3.amazonaws.com (acme-corp OR acme-backup) (backup OR logs OR assets) -(private OR internal OR restricted)"

      assert interpolated_query == expected
    end
  end

  # CRUD Operations Tests
  describe "CRUD Operations" do
    test "list_google_dorks/1 without pagination" do
      # Create test dorks
      dork_attrs1 = %{name: "Test Dork 1", query_template: "site:example.com"}
      dork_attrs2 = %{name: "Test Dork 2", query_template: "filetype:pdf"}

      {:ok, _dork1} = GoogleDorks.create_google_dork(dork_attrs1)
      {:ok, _dork2} = GoogleDorks.create_google_dork(dork_attrs2)

      dorks = GoogleDorks.list_google_dorks()
      assert length(dorks) >= 2

      assert Enum.all?(dorks, fn d ->
               d.name in ["Test Dork 1", "Test Dork 2"] or d.name != nil
             end)
    end

    test "list_google_dorks/1 with pagination" do
      # Create test dorks
      for i <- 1..25 do
        GoogleDorks.create_google_dork(%{
          name: "Paginated Test #{i}",
          query_template: "test #{i}"
        })
      end

      {results, meta} = GoogleDorks.list_google_dorks(page: 1, per_page: 10)

      assert length(results) == 10
      assert meta.page == 1
      assert meta.per_page == 10
      assert meta.total >= 25
      assert meta.total_pages >= 3
    end

    test "list_google_dorks/1 with filters" do
      # Create categorized dorks
      {:ok, _dork1} =
        GoogleDorks.create_google_dork(%{
          name: "Security Test",
          query_template: "site:example.com",
          category: "Security",
          difficulty: "advanced",
          tags: ["security", "test"]
        })

      {:ok, _dork2} =
        GoogleDorks.create_google_dork(%{
          name: "Files Test",
          query_template: "filetype:pdf",
          category: "Files",
          difficulty: "beginner",
          tags: ["files", "documents"]
        })

      # Test category filter
      security_dorks = GoogleDorks.list_google_dorks(category: "Security")
      assert Enum.all?(security_dorks, fn d -> d.category == "Security" end)

      # Test difficulty filter
      advanced_dorks = GoogleDorks.list_google_dorks(difficulty: "advanced")
      assert Enum.all?(advanced_dorks, fn d -> d.difficulty == "advanced" end)

      # Test tag filter
      security_tag_dorks = GoogleDorks.list_google_dorks(tag: "security")
      assert Enum.all?(security_tag_dorks, fn d -> "security" in d.tags end)

      # Test search filter
      search_dorks = GoogleDorks.list_google_dorks(search: "Test")

      assert Enum.all?(search_dorks, fn d ->
               String.contains?(String.downcase(d.name), "test") or
                 String.contains?(String.downcase(d.description || ""), "test") or
                 String.contains?(String.downcase(d.query_template), "test")
             end)
    end

    test "get_google_dork!/1" do
      {:ok, dork} = GoogleDorks.create_google_dork(%{name: "Get Test", query_template: "test"})

      found_dork = GoogleDorks.get_google_dork!(dork.id)
      assert found_dork.id == dork.id
      assert found_dork.name == "Get Test"

      assert_raise Ecto.NoResultsError, fn ->
        GoogleDorks.get_google_dork!(Ecto.UUID.generate())
      end
    end

    test "get_google_dork_by_slug/1" do
      {:ok, dork} =
        GoogleDorks.create_google_dork(%{name: "Slug Test Name", query_template: "test"})

      found_dork = GoogleDorks.get_google_dork_by_slug("slug-test-name")
      assert found_dork.id == dork.id

      assert GoogleDorks.get_google_dork_by_slug("non-existent-slug") == nil
    end

    test "create_google_dork/1 with valid data" do
      attrs = %{
        name: "Create Test",
        description: "Test dork for creation",
        query_template: "site:{{domain}}",
        category: "Test",
        difficulty: "beginner",
        tags: ["test", "creation"],
        popularity_score: 10
      }

      {:ok, dork} = GoogleDorks.create_google_dork(attrs)
      assert dork.name == "Create Test"
      assert dork.description == "Test dork for creation"
      assert dork.category == "Test"
      assert dork.difficulty == "beginner"
      assert dork.tags == ["test", "creation"]
      assert dork.popularity_score == 10
    end

    test "create_google_dork/1 with invalid data" do
      # Missing required fields
      {:error, changeset} = GoogleDorks.create_google_dork(%{})
      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).query_template

      # Invalid difficulty
      {:error, changeset} =
        GoogleDorks.create_google_dork(%{
          name: "Invalid Test",
          query_template: "test",
          difficulty: "invalid"
        })

      assert "must be beginner, intermediate, advanced, or expert" in errors_on(changeset).difficulty

      # Name too short
      {:error, changeset} =
        GoogleDorks.create_google_dork(%{
          name: "X",
          query_template: "test"
        })

      assert "should be at least 3 character(s)" in errors_on(changeset).name
    end

    test "update_google_dork/2" do
      {:ok, dork} =
        GoogleDorks.create_google_dork(%{
          name: "Update Test",
          query_template: "original",
          popularity_score: 5
        })

      attrs = %{
        name: "Updated Test",
        description: "Updated description",
        popularity_score: 15
      }

      {:ok, updated_dork} = GoogleDorks.update_google_dork(dork, attrs)
      assert updated_dork.name == "Updated Test"
      assert updated_dork.description == "Updated description"
      assert updated_dork.popularity_score == 15
      # Unchanged
      assert updated_dork.query_template == "original"
    end

    test "delete_google_dork/1" do
      {:ok, dork} = GoogleDorks.create_google_dork(%{name: "Delete Test", query_template: "test"})

      {:ok, deleted_dork} = GoogleDorks.delete_google_dork(dork)
      assert deleted_dork.id == dork.id

      assert_raise Ecto.NoResultsError, fn ->
        GoogleDorks.get_google_dork!(dork.id)
      end
    end

    test "change_google_dork/2" do
      dork = %GoogleDork{name: "Change Test", query_template: "test"}
      attrs = %{name: "Changed Test"}

      changeset = GoogleDorks.change_google_dork(dork, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :name) == "Changed Test"
    end

    test "list_categories/0" do
      # Create dorks in different categories
      GoogleDorks.create_google_dork(%{
        name: "Cat1",
        query_template: "test1",
        category: "Security"
      })

      GoogleDorks.create_google_dork(%{name: "Cat2", query_template: "test2", category: "Files"})

      GoogleDorks.create_google_dork(%{
        name: "Cat3",
        query_template: "test3",
        category: "Security"
      })

      categories = GoogleDorks.list_categories()
      assert "Security" in categories
      assert "Files" in categories
      assert is_list(categories)
    end

    test "list_tags/0" do
      # Create dorks with different tags
      GoogleDorks.create_google_dork(%{
        name: "Tag1",
        query_template: "test1",
        tags: ["security", "test"]
      })

      GoogleDorks.create_google_dork(%{
        name: "Tag2",
        query_template: "test2",
        tags: ["files", "documents"]
      })

      GoogleDorks.create_google_dork(%{
        name: "Tag3",
        query_template: "test3",
        tags: ["security", "advanced"]
      })

      tags = GoogleDorks.list_tags()
      assert "security" in tags
      assert "test" in tags
      assert "files" in tags
      assert "documents" in tags
      assert "advanced" in tags
      assert is_list(tags)
    end

    test "increment_popularity/1" do
      {:ok, dork} =
        GoogleDorks.create_google_dork(%{
          name: "Pop Test",
          query_template: "test",
          popularity_score: 10
        })

      {:ok, updated_dork} = GoogleDorks.increment_popularity(dork)
      assert updated_dork.popularity_score == 11
      assert updated_dork.id == dork.id
    end
  end

  # Schema Function Tests
  describe "GoogleDork Schema Functions" do
    test "slug_from_name/1" do
      assert GoogleDork.slug_from_name("Find PDF Files") == "find-pdf-files"

      assert GoogleDork.slug_from_name("Advanced SQL Injection Test") ==
               "advanced-sql-injection-test"

      assert GoogleDork.slug_from_name("Simple Test!") == "simple-test"
      assert GoogleDork.slug_from_name("Multiple   Spaces") == "multiple-spaces"
      assert GoogleDork.slug_from_name("--Leading and Trailing--") == "leading-and-trailing"
    end

    test "build_query/2" do
      template = "site:{{domain}} filetype:{{extension}} -{{exclude}}"
      variables = %{"domain" => "example.com", "extension" => "pdf", "exclude" => "public"}

      result = GoogleDork.build_query(template, variables)
      assert result == "site:example.com filetype:pdf -public"
    end

    test "extract_variables/1" do
      template = "site:{{domain}} filetype:{{extension}} -{{exclude}} {{other_var}}"

      variables = GoogleDork.extract_variables(template)
      assert "domain" in variables
      assert "extension" in variables
      assert "exclude" in variables
      assert "other_var" in variables
      assert length(variables) == 4

      # Test with no variables
      assert GoogleDork.extract_variables("site:example.com filetype:pdf") == []

      # Test with duplicate variables
      dup_template = "site:{{domain}} AND {{domain}}"
      dup_variables = GoogleDork.extract_variables(dup_template)
      assert dup_variables == ["domain"]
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
