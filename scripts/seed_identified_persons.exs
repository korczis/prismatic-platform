# Seed script for Recent Identified Persons test data
# Run with: mix run scripts/seed_identified_persons.exs

alias Prismatic.VisitorIntelligence
alias Prismatic.VisitorIntelligence.VisitorSession

IO.puts("🏹 ARCHER SUPREME - Seeding identified persons data...")

workspace_id = "workspace-default"
now = DateTime.utc_now() |> DateTime.truncate(:second)

# Create test persons with varying confidence levels
test_persons = [
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-ceo-1",
    ip_address: "192.168.1.100",
    first_seen_at: DateTime.add(now, -7200, :second),
    last_activity_at: DateTime.add(now, -300, :second),
    person_name: "Sarah Chen",
    person_email: "sarah.chen@techcorp.com",
    person_role: "CEO",
    person_department: "Executive",
    person_seniority: "C-Level",
    person_linkedin_url: "https://linkedin.com/in/sarahchen",
    person_confidence: 0.95,
    person_source: "rb2b",
    person_verified: true,
    person_enriched_at: DateTime.add(now, -280, :second),
    person_enrichment_provider: "rb2b",
    company_name: "TechCorp Solutions",
    company_domain: "techcorp.com",
    company_industry: "Software",
    company_size: "500-1000",
    engagement_score: 0.88,
    intent_score: 0.92,
    page_views: 12,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-vp-sales",
    ip_address: "192.168.1.101",
    first_seen_at: DateTime.add(now, -3600, :second),
    last_activity_at: DateTime.add(now, -600, :second),
    person_name: "Michael Rodriguez",
    person_email: "mrodriguez@enterprise.io",
    person_role: "VP Sales",
    person_department: "Sales",
    person_seniority: "VP",
    person_confidence: 0.82,
    person_source: "clearbit",
    person_verified: false,
    person_enriched_at: DateTime.add(now, -580, :second),
    person_enrichment_provider: "clearbit",
    company_name: "Enterprise.io",
    company_domain: "enterprise.io",
    company_industry: "Enterprise Software",
    company_size: "1000-5000",
    engagement_score: 0.75,
    intent_score: 0.80,
    page_views: 8,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-engineer",
    ip_address: "192.168.1.102",
    first_seen_at: DateTime.add(now, -1800, :second),
    last_activity_at: DateTime.add(now, -900, :second),
    person_name: "Jessica Park",
    person_email: "jpark@devtools.com",
    person_role: "Senior Engineering Manager",
    person_department: "Engineering",
    person_seniority: "Manager",
    person_phone: "+1-555-0123",
    person_confidence: 0.78,
    person_source: "apollo",
    person_verified: true,
    person_verification_method: "email_verified",
    person_enriched_at: DateTime.add(now, -880, :second),
    person_enrichment_provider: "apollo",
    company_name: "DevTools Inc",
    company_domain: "devtools.com",
    company_industry: "Developer Tools",
    engagement_score: 0.65,
    intent_score: 0.70,
    page_views: 6,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-product",
    ip_address: "192.168.1.103",
    first_seen_at: DateTime.add(now, -5400, :second),
    last_activity_at: DateTime.add(now, -1200, :second),
    person_name: "David Thompson",
    person_role: "Product Manager",
    person_department: "Product",
    person_seniority: "Manager",
    person_confidence: 0.68,
    person_source: "inferred",
    person_verified: false,
    person_enriched_at: DateTime.add(now, -1180, :second),
    company_name: "CloudBase Systems",
    company_domain: "cloudbase.com",
    company_industry: "Cloud Infrastructure",
    engagement_score: 0.55,
    intent_score: 0.60,
    page_views: 4,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-cto",
    ip_address: "192.168.1.104",
    first_seen_at: DateTime.add(now, -10800, :second),
    last_activity_at: DateTime.add(now, -120, :second),
    person_name: "Emma Wilson",
    person_email: "emma@aiplatform.com",
    person_role: "CTO",
    person_department: "Technology",
    person_seniority: "C-Level",
    person_linkedin_url: "https://linkedin.com/in/emmawilson",
    person_confidence: 0.91,
    person_source: "rb2b",
    person_verified: true,
    person_verification_method: "domain_match",
    person_enriched_at: DateTime.add(now, -100, :second),
    person_enrichment_provider: "rb2b",
    company_name: "AI Platform Co",
    company_domain: "aiplatform.com",
    company_industry: "Artificial Intelligence",
    company_revenue_range: "$10M-$50M",
    engagement_score: 0.92,
    intent_score: 0.95,
    page_views: 18,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-marketing",
    ip_address: "192.168.1.105",
    first_seen_at: DateTime.add(now, -2700, :second),
    last_activity_at: DateTime.add(now, -1800, :second),
    person_name: "Robert Chang",
    person_email: "rchang@martech.io",
    person_role: "Director of Marketing",
    person_department: "Marketing",
    person_seniority: "Director",
    person_confidence: 0.73,
    person_source: "form",
    person_verified: false,
    person_enriched_at: DateTime.add(now, -1750, :second),
    company_name: "MarTech Solutions",
    company_domain: "martech.io",
    company_industry: "Marketing Technology",
    engagement_score: 0.60,
    intent_score: 0.65,
    page_views: 5,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-analyst",
    ip_address: "192.168.1.106",
    first_seen_at: DateTime.add(now, -4500, :second),
    last_activity_at: DateTime.add(now, -2100, :second),
    person_name: "Lisa Martinez",
    person_role: "Senior Analyst",
    person_department: "Research",
    person_seniority: "Individual Contributor",
    person_confidence: 0.45,
    person_source: "inferred",
    person_verified: false,
    person_enriched_at: DateTime.add(now, -2050, :second),
    company_name: "Research Corp",
    company_domain: "researchcorp.com",
    engagement_score: 0.42,
    intent_score: 0.48,
    page_views: 3,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-founder",
    ip_address: "192.168.1.107",
    first_seen_at: DateTime.add(now, -600, :second),
    last_activity_at: DateTime.add(now, -60, :second),
    person_name: "Alex Kim",
    person_email: "alex@startup.tech",
    person_role: "Founder & CEO",
    person_department: "Executive",
    person_seniority: "C-Level",
    person_linkedin_url: "https://linkedin.com/in/alexkim",
    person_phone: "+1-555-0456",
    person_confidence: 0.89,
    person_source: "enrichment",
    person_verified: true,
    person_verification_method: "multi_source",
    person_enriched_at: DateTime.add(now, -45, :second),
    person_enrichment_provider: "combined",
    company_name: "Innovative Startup",
    company_domain: "startup.tech",
    company_industry: "Technology",
    company_size: "10-50",
    engagement_score: 0.95,
    intent_score: 0.98,
    page_views: 22,
    metadata: %{workspace_id: workspace_id}
  }
]

# Insert all test persons
Enum.each(test_persons, fn person_attrs ->
  case VisitorIntelligence.upsert_session(person_attrs) do
    {:ok, session} ->
      IO.puts("✅ Created person: #{person_attrs.person_name} (#{person_attrs.person_role}) - #{person_attrs.company_name}")
    {:error, changeset} ->
      IO.puts("❌ Failed to create person: #{person_attrs.person_name}")
      IO.inspect(changeset.errors)
  end
end)

# Also create some company-only sessions (no person data) for contrast
company_only_sessions = [
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-company-1",
    ip_address: "192.168.1.200",
    first_seen_at: DateTime.add(now, -1500, :second),
    last_activity_at: DateTime.add(now, -500, :second),
    company_name: "Anonymous Corp",
    company_domain: "anonymous.com",
    engagement_score: 0.50,
    intent_score: 0.55,
    page_views: 4,
    metadata: %{workspace_id: workspace_id}
  },
  %{
    session_id: Ecto.UUID.generate(),
    fingerprint: "fp-company-2",
    ip_address: "192.168.1.201",
    first_seen_at: DateTime.add(now, -2500, :second),
    last_activity_at: DateTime.add(now, -800, :second),
    company_name: "Unknown Enterprises",
    company_domain: "unknown-ent.com",
    engagement_score: 0.40,
    intent_score: 0.45,
    page_views: 2,
    metadata: %{workspace_id: workspace_id}
  }
]

Enum.each(company_only_sessions, fn session_attrs ->
  case VisitorIntelligence.upsert_session(session_attrs) do
    {:ok, _} ->
      IO.puts("✅ Created company-only session: #{session_attrs.company_name}")
    {:error, changeset} ->
      IO.puts("❌ Failed to create company session: #{session_attrs.company_name}")
      IO.inspect(changeset.errors)
  end
end)

IO.puts("\n🎯 ARCHER SUPREME - Data seeding complete!")
IO.puts("\nTesting queries...")

# Test the list_recent_identified_persons function
IO.puts("\n📊 Recent Identified Persons (default confidence ≥ 0.3):")
persons = VisitorIntelligence.list_recent_identified_persons(workspace_id, limit: 10)

Enum.each(persons, fn person ->
  IO.puts("  • #{person.person_name} - #{person.person_role || "No Role"} at #{person.company_name || "Unknown"}")
  IO.puts("    Confidence: #{person.confidence_percent}% | Source: #{person.source} | #{person.time_ago}")
end)

IO.puts("\n📊 High confidence persons only (≥ 0.8):")
high_conf = VisitorIntelligence.list_recent_identified_persons(workspace_id, min_confidence: 0.8)
IO.puts("Found #{length(high_conf)} high-confidence persons")

IO.puts("\n📊 Recent Company Visitors:")
companies = VisitorIntelligence.list_recent_company_visits(workspace_id, limit: 5)

Enum.each(companies, fn company ->
  IO.puts("  • #{company.company_name} - Intent: #{company.intent_label} (#{company.engagement_percent}% engaged)")
end)

IO.puts("\n✨ Mission complete! Navigate to /visitor-intelligence to see the dashboard."