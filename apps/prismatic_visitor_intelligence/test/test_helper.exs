# Test helper for PrismaticVisitorIntelligence

ExUnit.start(capture_log: true)

# Configure test environment
Application.put_env(:prismatic_visitor_intelligence, :test_mode, true)
Application.put_env(:prismatic_visitor_intelligence, :enable_enrichment, false)