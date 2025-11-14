# OSINT Reports Seed Data
# This script seeds the database with sample OSINT reports for demonstration

alias PrismaticStorageCore.Canonical.OsintReport
alias PrismaticWeb.Contexts.OsintPersistent

# Ensure the storage system is available
Application.ensure_all_started(:prismatic_storage)

# Create sample OSINT reports
reports_data = [
  %{
    "title" => "Orlen Unipetrol Financial Analysis",
    "summary" => "Comprehensive financial intelligence report on Orlen Unipetrol's market position and risk assessment",
    "analyst" => "Jane Smith",
    "investigation_type" => "financial_intelligence",
    "classification" => "unclassified",
    "priority" => "high",
    "target_entities" => "Orlen Unipetrol,PKN Orlen",
    "tags" => "financial,energy,czech_republic",
    "organization" => "OSINT Team Alpha"
  },
  %{
    "title" => "Czech Energy Sector Overview",
    "summary" => "Market analysis of Czech Republic energy sector including major players and regulatory environment",
    "analyst" => "Mike Johnson",
    "investigation_type" => "market_intelligence",
    "classification" => "restricted",
    "priority" => "medium",
    "target_entities" => "ČEZ,Orlen Unipetrol,EPH",
    "tags" => "energy,market_analysis,czech_republic",
    "organization" => "Strategic Intelligence Unit"
  },
  %{
    "title" => "European Petrochemical Industry Trends",
    "summary" => "Analysis of European petrochemical industry trends and competitive landscape",
    "analyst" => "Sarah Wilson",
    "investigation_type" => "competitive_intelligence",
    "classification" => "confidential",
    "priority" => "critical",
    "target_entities" => "BASF,Shell,Total,Orlen",
    "tags" => "petrochemical,europe,competitive_analysis",
    "organization" => "Market Intelligence Division"
  },
  %{
    "title" => "ČEZ Group Strategic Assessment",
    "summary" => "Comprehensive strategic assessment of ČEZ Group's market position and future prospects",
    "analyst" => "David Brown",
    "investigation_type" => "strategic_intelligence",
    "classification" => "unclassified",
    "priority" => "high",
    "target_entities" => "ČEZ,ČEZ Distribuce,ČEZ Prodej",
    "tags" => "energy,strategic_analysis,czech_republic,cez",
    "organization" => "Strategic Analysis Team"
  },
  %{
    "title" => "Czech Banking Sector Analysis",
    "summary" => "Analysis of Czech banking sector stability and regulatory compliance",
    "analyst" => "Anna Novakova",
    "investigation_type" => "financial_intelligence",
    "classification" => "restricted",
    "priority" => "medium",
    "target_entities" => "Česká spořitelna,ČSOB,Komerční banka",
    "tags" => "banking,financial,czech_republic,regulation",
    "organization" => "Financial Intelligence Unit"
  }
]

# Create the reports
IO.puts("Creating OSINT reports...")

Enum.each(reports_data, fn report_attrs ->
  case OsintPersistent.create_report(report_attrs) do
    {:ok, report} ->
      IO.puts("✓ Created report: #{report_attrs["title"]}")

      # Add some sample findings to make reports more realistic
      sample_findings = [
        %{
          "category" => "identity",
          "title" => "Company Registration Verified",
          "description" => "Company is properly registered with valid business credentials",
          "confidence" => 0.95,
          "severity" => "low"
        },
        %{
          "category" => "financial",
          "title" => "Financial Performance Review",
          "description" => "Analysis of recent financial statements and performance indicators",
          "confidence" => 0.85,
          "severity" => "medium"
        }
      ]

      Enum.each(sample_findings, fn finding_attrs ->
        OsintPersistent.add_finding(report.id, finding_attrs)
      end)

    {:error, reason} ->
      IO.puts("✗ Failed to create report #{report_attrs["title"]}: #{reason}")
  end
end)

IO.puts("OSINT reports seeding completed!")
