# Script for populating the database with Google Dorks. You can run it as:
#
#     mix run apps/prismatic/priv/repo/seeds/google_dorks.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     Prismatic.Repo.insert!(%Prismatic.OSINT.GoogleDork{})

alias Prismatic.OSINT.GoogleDork
alias Prismatic.Repo

# Sample Google Dorks collection
google_dorks = [
  %{
    name: "Find PDF Files on Domain",
    description: "Searches for PDF files on a specific domain",
    category: "Files",
    query_template: "site:{{domain}} filetype:pdf",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["pdf", "files", "documents"],
    difficulty: "beginner",
    use_case: "Finding publicly accessible PDF documents on a target domain",
    example_results: "Annual reports, whitepapers, presentations",
    author: "OSINT Community",
    popularity_score: 100
  },
  %{
    name: "Find Login Pages",
    description: "Discovers login and authentication pages on a domain",
    category: "Security",
    query_template: "site:{{domain}} inurl:login OR inurl:signin OR inurl:auth",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["login", "authentication", "security"],
    difficulty: "beginner",
    use_case: "Identifying authentication endpoints for security testing",
    example_results: "Login pages, admin panels, authentication forms",
    author: "Security Researchers",
    popularity_score: 85
  },
  %{
    name: "Find Admin Panels",
    description: "Searches for administrative interfaces and control panels",
    category: "Security",
    query_template: "site:{{domain}} (inurl:admin OR inurl:administrator OR inurl:dashboard)",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["admin", "panel", "dashboard", "security"],
    difficulty: "intermediate",
    use_case: "Discovering administrative interfaces for security assessment",
    example_results: "Admin dashboards, control panels, management interfaces",
    author: "Penetration Testers",
    popularity_score: 90
  },
  %{
    name: "Find Exposed Configuration Files",
    description: "Locates potentially sensitive configuration files",
    category: "Security",
    query_template: "site:{{domain}} ext:{{extension}} (password OR apikey OR secret OR token)",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"},
      %{"name" => "extension", "type" => "select", "options" => ["xml", "conf", "cnf", "reg", "inf", "rdp", "cfg", "txt", "ora", "ini", "env"], "description" => "File extension", "example" => "xml"}
    ],
    tags: ["configuration", "secrets", "security", "exposure"],
    difficulty: "advanced",
    use_case: "Identifying exposed sensitive configuration data",
    example_results: "Config files with credentials, API keys, secrets",
    author: "Security Researchers",
    popularity_score: 95
  },
  %{
    name: "Find SQL Dumps",
    description: "Searches for exposed SQL database dumps",
    category: "Database",
    query_template: "site:{{domain}} ext:sql (intext:dump OR intext:backup)",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["sql", "database", "backup", "dump"],
    difficulty: "advanced",
    use_case: "Finding accidentally exposed database backups",
    example_results: "SQL dump files, database backups",
    author: "Data Security Specialists",
    popularity_score: 80
  },
  %{
    name: "Find Spreadsheets",
    description: "Locates Excel and CSV spreadsheet files",
    category: "Files",
    query_template: "site:{{domain}} (ext:xls OR ext:xlsx OR ext:csv)",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["excel", "csv", "spreadsheet", "data"],
    difficulty: "beginner",
    use_case: "Finding publicly accessible spreadsheet data",
    example_results: "Financial data, contact lists, reports",
    author: "OSINT Community",
    popularity_score: 70
  },
  %{
    name: "Find Email Addresses",
    description: "Extracts email addresses from a specific domain",
    category: "Contact Information",
    query_template: "site:{{domain}} (intext:email OR intext:@{{domain}})",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["email", "contact", "osint"],
    difficulty: "beginner",
    use_case: "Gathering contact information for OSINT investigations",
    example_results: "Email addresses, contact pages",
    author: "OSINT Practitioners",
    popularity_score: 75
  },
  %{
    name: "Find Directory Listings",
    description: "Discovers open directory listings",
    category: "Files",
    query_template: "site:{{domain}} intitle:\"index of\" {{keyword}}",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"},
      %{"name" => "keyword", "type" => "text", "description" => "Optional keyword to filter results", "example" => "backup"}
    ],
    tags: ["directory", "index", "files", "exposure"],
    difficulty: "intermediate",
    use_case: "Finding misconfigured web servers with directory browsing enabled",
    example_results: "Open directories with file listings",
    author: "Security Auditors",
    popularity_score: 88
  },
  %{
    name: "Find Git Repositories",
    description: "Locates exposed .git directories",
    category: "Source Code",
    query_template: "site:{{domain}} inurl:.git",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["git", "source", "code", "security"],
    difficulty: "advanced",
    use_case: "Identifying exposed Git repositories for security review",
    example_results: "Exposed .git directories with source code",
    author: "DevSecOps Teams",
    popularity_score: 92
  },
  %{
    name: "Find WordPress Sites",
    description: "Identifies WordPress installations on a domain",
    category: "CMS",
    query_template: "site:{{domain}} (inurl:wp-content OR inurl:wp-includes)",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["wordpress", "cms", "web"],
    difficulty: "beginner",
    use_case: "Finding WordPress sites for CMS enumeration",
    example_results: "WordPress installations",
    author: "Web Security Researchers",
    popularity_score: 65
  },
  %{
    name: "Find Specific File Type with Keywords",
    description: "Advanced search combining file type with specific keywords",
    category: "Files",
    query_template: "site:{{domain}} filetype:{{extension}} {{keywords}}",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"},
      %{"name" => "extension", "type" => "select", "options" => ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "csv"], "description" => "File type", "example" => "pdf"},
      %{"name" => "keywords", "type" => "text", "description" => "Keywords to search within files", "example" => "confidential"}
    ],
    tags: ["files", "keywords", "search"],
    difficulty: "intermediate",
    use_case: "Finding specific documents containing particular keywords",
    example_results: "Documents matching both file type and keyword criteria",
    author: "OSINT Analysts",
    popularity_score: 78
  },
  %{
    name: "Find Subdomains",
    description: "Enumerate subdomains of a target domain",
    category: "Reconnaissance",
    query_template: "site:*.{{domain}} -www",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["subdomain", "reconnaissance", "enumeration"],
    difficulty: "intermediate",
    use_case: "Discovering subdomains for attack surface mapping",
    example_results: "List of subdomains",
    author: "Recon Specialists",
    popularity_score: 82
  },
  %{
    name: "Find Social Media Profiles",
    description: "Locates social media profiles associated with a person or organization",
    category: "Social Media",
    query_template: "({{name}}) (site:linkedin.com OR site:twitter.com OR site:facebook.com OR site:instagram.com)",
    variables: [
      %{"name" => "name", "type" => "text", "description" => "Person or organization name", "example" => "John Doe"}
    ],
    tags: ["social", "osint", "profiles"],
    difficulty: "beginner",
    use_case: "Finding social media presence for OSINT investigations",
    example_results: "LinkedIn, Twitter, Facebook, Instagram profiles",
    author: "OSINT Community",
    popularity_score: 73
  }
]

# Insert Google Dorks
Enum.each(google_dorks, fn dork_attrs ->
  case Repo.get_by(GoogleDork, name: dork_attrs.name) do
    nil ->
      %GoogleDork{}
      |> GoogleDork.changeset(dork_attrs)
      |> Repo.insert!()
      IO.puts("✓ Created: #{dork_attrs.name}")

    _existing ->
      IO.puts("⊘ Skipped (exists): #{dork_attrs.name}")
  end
end)

IO.puts("\n✅ Google Dorks seeding complete!")
IO.puts("Total dorks: #{Repo.aggregate(GoogleDork, :count, :id)}")
