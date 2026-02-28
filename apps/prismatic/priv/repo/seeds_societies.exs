# Seeds for Societies demo data
#
# This file creates sample societies, members, tasks, and investigations
# to demonstrate the Societies system functionality.

import Ecto.Query
alias Prismatic.Repo
alias Prismatic.Societies
alias Prismatic.Societies.Schema.{Society, SocietyMember, SocietyTask}

# Clear existing data (optional - uncomment if needed)
# Repo.delete_all(SocietyTask)
# Repo.delete_all(SocietyMember)
# Repo.delete_all(Society)

# Create OSINT Investigation Society
{:ok, osint_society} = Societies.create_society(%{
  name: "OSINT Alpha Team",
  type: :custom,
  status: :active,
  description: "Primary OSINT investigation unit specializing in corporate intelligence and threat analysis",
  goals: [
    "Conduct comprehensive OSINT investigations",
    "Analyze digital footprints and public records",
    "Generate actionable intelligence reports",
    "Monitor threat landscapes"
  ],
  capabilities: [
    "osint_investigation",
    "social_media_analysis",
    "corporate_intelligence",
    "threat_assessment",
    "report_generation"
  ],
  configuration: %{
    investigation_timeout_hours: 48,
    report_format: "markdown",
    quality_threshold: 0.85
  }
})

# Create Threat Analysis Society
{:ok, threat_society} = Societies.create_society(%{
  name: "Threat Analysis Unit",
  type: :security_team,
  status: :active,
  description: "Specialized society for cybersecurity threat analysis and incident response",
  goals: [
    "Identify and analyze security threats",
    "Coordinate incident response",
    "Develop threat intelligence",
    "Monitor attack patterns"
  ],
  capabilities: [
    "threat_analysis",
    "incident_response",
    "malware_analysis",
    "network_forensics",
    "threat_intelligence"
  ],
  configuration: %{
    alert_threshold: "medium",
    response_time_minutes: 15,
    escalation_enabled: true
  }
})

# Create Compliance Monitoring Society
{:ok, compliance_society} = Societies.create_society(%{
  name: "Compliance Monitor",
  type: :custom,
  status: :idle,
  description: "Automated compliance monitoring and regulatory analysis society",
  goals: [
    "Monitor regulatory compliance",
    "Track policy changes",
    "Generate compliance reports",
    "Identify compliance gaps"
  ],
  capabilities: [
    "regulatory_monitoring",
    "policy_analysis",
    "compliance_reporting",
    "risk_assessment"
  ],
  configuration: %{
    monitoring_frequency: "daily",
    jurisdictions: ["EU", "US", "UK"],
    alert_on_changes: true
  }
})

# Add members to OSINT society
{:ok, _} = Societies.add_member(osint_society, "osint-analyst-001", :leader)
{:ok, _} = Societies.add_member(osint_society, "osint-analyst-002", :specialist)
{:ok, _} = Societies.add_member(osint_society, "data-collector-001", :worker)
{:ok, _} = Societies.add_member(osint_society, "data-collector-002", :worker)
{:ok, _} = Societies.add_member(osint_society, "report-generator-001", :specialist)

# Add members to Threat Analysis society
{:ok, _} = Societies.add_member(threat_society, "threat-analyst-001", :leader)
{:ok, _} = Societies.add_member(threat_society, "malware-analyst-001", :specialist)
{:ok, _} = Societies.add_member(threat_society, "network-analyst-001", :specialist)
{:ok, _} = Societies.add_member(threat_society, "incident-responder-001", :worker)

# Add members to Compliance society
{:ok, _} = Societies.add_member(compliance_society, "compliance-officer-001", :leader)
{:ok, _} = Societies.add_member(compliance_society, "policy-analyst-001", :specialist)
{:ok, _} = Societies.add_member(compliance_society, "regulatory-monitor-001", :worker)

# Create sample tasks for OSINT society
{:ok, investigation_task} = Societies.create_task(osint_society, %{
  title: "Corporate Due Diligence - Acme Corporation",
  description: "Comprehensive investigation of Acme Corporation for M&A due diligence",
  status: :in_progress,
  priority: :high,
  requirements: %{
    type: "investigation",
    target: "Acme Corporation",
    scope: ["financial", "legal", "operational", "personnel"],
    deadline: DateTime.add(DateTime.utc_now(), 48, :hour)
  },
  assigned_members: ["osint-analyst-001", "data-collector-001", "report-generator-001"],
  progress_percentage: 65,
  estimated_duration_ms: :timer.hours(48),
  started_at: DateTime.add(DateTime.utc_now(), -6, :hour)
})

{:ok, _} = Societies.create_task(osint_society, %{
  title: "Social Media Footprint Analysis",
  description: "Analyze social media presence and digital footprint of target individuals",
  status: :pending,
  priority: :normal,
  requirements: %{
    type: "analysis",
    targets: ["john.doe@example.com", "jane.smith@example.com"],
    platforms: ["linkedin", "twitter", "facebook", "instagram"]
  },
  assigned_members: ["osint-analyst-002", "data-collector-002"]
})

{:ok, _} = Societies.create_task(osint_society, %{
  title: "Threat Landscape Assessment",
  description: "Quarterly assessment of threat landscape for financial services sector",
  status: :completed,
  priority: :normal,
  requirements: %{
    type: "assessment",
    sector: "financial_services",
    timeframe: "Q4_2024"
  },
  assigned_members: ["osint-analyst-001", "threat-analyst-001"],
  progress_percentage: 100,
  result: %{
    threats_identified: 23,
    critical_threats: 3,
    report_url: "/reports/threat-landscape-q4-2024.pdf",
    recommendations: [
      "Increase monitoring of APT groups",
      "Update incident response procedures",
      "Enhance employee security training"
    ]
  },
  completed_at: DateTime.add(DateTime.utc_now(), -2, :day)
})

# Create sample tasks for Threat Analysis society
{:ok, _} = Societies.create_task(threat_society, %{
  title: "APT Campaign Analysis",
  description: "Analysis of recent APT campaign targeting financial institutions",
  status: :in_progress,
  priority: :critical,
  requirements: %{
    type: "threat_analysis",
    campaign_id: "APT-2024-001",
    indicators: ["malware_samples", "network_indicators", "ttps"]
  },
  assigned_members: ["threat-analyst-001", "malware-analyst-001"],
  progress_percentage: 30,
  started_at: DateTime.add(DateTime.utc_now(), -2, :hour)
})

# Create sample tasks for Compliance society
{:ok, _} = Societies.create_task(compliance_society, %{
  title: "GDPR Compliance Review",
  description: "Quarterly review of GDPR compliance across all data processing activities",
  status: :pending,
  priority: :normal,
  requirements: %{
    type: "compliance_review",
    regulation: "GDPR",
    scope: ["data_processing", "consent_management", "breach_procedures"]
  },
  assigned_members: ["compliance-officer-001", "policy-analyst-001"]
})

# Update society metrics based on tasks
osint_tasks = Societies.list_tasks(osint_society)
osint_completed = Enum.count(osint_tasks, &(&1.status == :completed))
osint_failed = Enum.count(osint_tasks, &(&1.status == :failed))

Societies.update_society(osint_society, %{
  total_tasks: length(osint_tasks),
  completed_tasks: osint_completed,
  failed_tasks: osint_failed,
  last_active_at: DateTime.utc_now()
})

threat_tasks = Societies.list_tasks(threat_society)
threat_completed = Enum.count(threat_tasks, &(&1.status == :completed))
threat_failed = Enum.count(threat_tasks, &(&1.status == :failed))

Societies.update_society(threat_society, %{
  total_tasks: length(threat_tasks),
  completed_tasks: threat_completed,
  failed_tasks: threat_failed,
  last_active_at: DateTime.utc_now()
})

compliance_tasks = Societies.list_tasks(compliance_society)
compliance_completed = Enum.count(compliance_tasks, &(&1.status == :completed))
compliance_failed = Enum.count(compliance_tasks, &(&1.status == :failed))

Societies.update_society(compliance_society, %{
  total_tasks: length(compliance_tasks),
  completed_tasks: compliance_completed,
  failed_tasks: compliance_failed,
  last_active_at: DateTime.add(DateTime.utc_now(), -1, :day)
})

IO.puts """

🤝 Societies Demo Data Created Successfully!

Created Societies:
- #{osint_society.name} (#{osint_society.type}) - #{length(Societies.list_members(osint_society))} members, #{length(osint_tasks)} tasks
- #{threat_society.name} (#{threat_society.type}) - #{length(Societies.list_members(threat_society))} members, #{length(threat_tasks)} tasks
- #{compliance_society.name} (#{compliance_society.type}) - #{length(Societies.list_members(compliance_society))} members, #{length(compliance_tasks)} tasks

Demo Flow:
1. Visit /societies to see the societies dashboard
2. Click on "OSINT Alpha Team" to view details
3. Start the runtime to see live coordination
4. Monitor investigation progress in real-time

"""
