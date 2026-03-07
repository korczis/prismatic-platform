#!/usr/bin/env bash
set -euo pipefail
# M&A Platform Setup Script
# ECHO SQUAD DEPLOYMENT - 2025-12-13

set -Eeuo pipefail

echo "🚀 M&A PLATFORM SETUP"
echo ""

# Phase 1: Directory Structure
echo "Phase 1: Directory Structure"
mkdir -p data/presales/ma/deals
echo "  ✅ Created: data/presales/ma/deals/"
mkdir -p data/presales/ma/templates
echo "  ✅ Created: data/presales/ma/templates/"
mkdir -p data/presales/ma/reports
echo "  ✅ Created: data/presales/ma/reports/"
echo ""

# Phase 2: External Integrations
echo "Phase 2: External Integrations"
echo "  ℹ️  SEC EDGAR API: Configure in .env (EDGAR_API_KEY)"
echo "  ℹ️  Shodan API: Configure in .env (SHODAN_API_KEY)"
echo "  ℹ️  GitHub API: Configure in .env (GITHUB_TOKEN)"
echo "  ⚠️  Capital IQ: Optional (premium data provider)"
echo "  ⚠️  FactSet: Optional (premium data provider)"
echo ""

# Phase 3: Database Schemas
echo "Phase 3: Database Schemas"
echo "  ℹ️  Run: mix run -e 'PrismaticPresales.MA.setup()'"
echo "  ℹ️  Schemas: DealManager, FinancialAnalysis, TechAssessment,"
echo "             MarketIntelligence, RiskAssessment, IntegrationPlanning"
echo ""

# Phase 4: Report Templates
echo "Phase 4: Report Templates"
if [[ -d ".aiad/templates/ma" ]]; then
  cp .aiad/templates/ma/*.md data/presales/ma/templates/ 2>/dev/null || true
  echo "  ✅ Report templates copied"
else
  echo "  ℹ️  Templates will be created during first report generation"
fi
echo ""

# Phase 5: MCP Tools Registration
echo "Phase 5: MCP Tools Registration"
echo "  ℹ️  Run: mix mcp.register ma_tools"
echo "  ℹ️  34 MCP tools will be registered across 6 agents"
echo ""

# Phase 6: Compliance Monitoring
echo "Phase 6: Compliance Monitoring"
echo "  ℹ️  GenServer: Prismatic.MA.ComplianceMonitor"
echo "  ℹ️  Will start automatically with platform"
echo ""

echo "✅ M&A PLATFORM SETUP COMPLETE"
echo ""
echo "Next Steps:"
echo "  1. Configure API keys in .env file"
echo "  2. Run database setup: mix run -e 'PrismaticPresales.MA.setup()'"
echo "  3. Register MCP tools: mix mcp.register ma_tools"
echo "  4. Create your first deal: /ma-create --target 'CompanyName' --value 100000000"
echo ""
echo "Documentation:"
echo "  - Policy: .aiad/policies/ma-enforcement.md"
echo "  - Agent: .aiad/agents/ma-enforcement-commander.agent.md"
echo "  - Command: .aiad/commands/ma-enforce.cmd.md"
