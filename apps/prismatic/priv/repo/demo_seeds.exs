# Demo Seeds for Prismatic Platform
#
# Run with: MIX_ENV=dev mix run apps/prismatic/priv/repo/demo_seeds.exs

require Logger

Logger.info("🌱 Starting Prismatic Platform demo seeds...")

# Demo Scene 1: Czech Courts OSINT Case
Logger.info("📋 Creating Czech Courts OSINT demo case...")
czech_court_case = %{
  id: "demo_czech_courts_001",
  title: "Czech Courts: IČO Analysis",
  description: "OSINT investigation of company IČO 12345678",
  data: %{
    ico: "12345678",
    company_name: "Demo s.r.o.",
    court_proceedings: [
      %{
        date: "2024-01-15",
        case_number: "24 C 123/2024",
        court: "Okresní soud Praha-východ",
        status: "Probíhající"
      }
    ],
    last_ruling: %{
      date: "2024-03-20",
      type: "Usnesení",
      summary: "Nařízeno jednání na 15.5.2024"
    }
  },
  created_at: DateTime.utc_now(),
  case_type: "czech_courts"
}

Logger.info("✅ Czech Courts demo case: #{czech_court_case.title}")

# Demo Scene 2: Google Dorks OSINT Case
Logger.info("📋 Creating Google Dorks OSINT demo case...")
google_dorks_case = %{
  id: "demo_google_dorks_001",
  title: "Google Dorks: Corporate Intelligence",
  description: "Advanced search for company intelligence gathering",
  data: %{
    target_company: "Demo Corporation s.r.o.",
    search_queries: [
      "site:justice.cz \"Demo Corporation\"",
      "site:ares.gov.cz \"12345678\"",
      "filetype:pdf \"Demo Corporation\" živnostenský",
      "inurl:zivnostensky-rejstrik \"Demo Corporation\""
    ],
    findings: [
      %{
        source: "justice.cz",
        url: "https://justice.cz/...",
        content: "Zápis do OR dne 15.1.2023"
      },
      %{
        source: "ares.gov.cz",
        url: "https://ares.gov.cz/...",
        content: "Aktuální zápis ARES"
      }
    ]
  },
  created_at: DateTime.utc_now(),
  case_type: "google_dorks"
}

Logger.info("✅ Google Dorks demo case: #{google_dorks_case.title}")

# Demo Scene 3: Prompt IDE Case
Logger.info("📋 Creating Prompt IDE demo case...")
prompt_ide_case = %{
  id: "demo_prompt_ide_001",
  title: "PromptIDE: AI Request-Response Demo",
  description: "Simple AI interaction with Blackboard logging",
  data: %{
    prompt: "Analyze the sentiment of this text: 'Great product, highly recommended!'",
    response: "Sentiment: POSITIVE (confidence: 0.92). Key indicators: 'Great', 'highly recommended' suggest strong positive sentiment.",
    model: "claude-3-sonnet",
    tokens_used: 45,
    response_time_ms: 850,
    blackboard_entry: %{
      session_id: "demo_session_001",
      timestamp: DateTime.utc_now(),
      logged_at: "blackboard.ai_interactions"
    }
  },
  created_at: DateTime.utc_now(),
  case_type: "prompt_ide"
}

Logger.info("✅ Prompt IDE demo case: #{prompt_ide_case.title}")

# Store demo cases (in-memory for now, later we'll integrate with actual storage)
demo_cases = [czech_court_case, google_dorks_case, prompt_ide_case]

Logger.info("💾 Demo cases created: #{length(demo_cases)} total")
Logger.info("🎯 Demo scenes ready for: /dashboard, /osint, /prompt-ide")
Logger.info("🚀 Run 'just screenshots' to generate golden screenshots")

# Mock storage simulation (will be replaced with actual Prismatic Storage later)
Logger.info("📊 Demo storage simulation:")
Enum.each(demo_cases, fn case ->
  Logger.info("  - #{case.case_type}: #{case.id}")
end)

Logger.info("✅ Demo seeds completed successfully!")
