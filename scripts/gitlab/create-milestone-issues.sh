#!/bin/bash
set -euo pipefail

# =============================================================================
# Prismatic Platform - GitLab Issue Creation Script
# =============================================================================
#
# This script creates GitLab issues for milestone tracking based on the
# platform's plans and roadmaps.
#
# Usage: ./scripts/gitlab/create-milestone-issues.sh [--dry-run] [--milestone MVP]
#
# Requirements:
#   - GITLAB_TOKEN environment variable set
#   - jq installed
#   - curl installed
#
# =============================================================================

set -Eeuo pipefail

# Configuration
GITLAB_API="https://gitlab.com/api/v4"
PROJECT_ID="korczis%2Fprismatic-platform"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Parse arguments
DRY_RUN=false
TARGET_MILESTONE="MVP"

while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --milestone)
            TARGET_MILESTONE="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Check requirements
check_requirements() {
    if [ -z "$GITLAB_TOKEN" ]; then
        echo -e "${RED}ERROR: GITLAB_TOKEN environment variable not set${NC}"
        exit 1
    fi
}

# Get milestone ID by title
get_milestone_id() {
    TITLE="$1"
    ENCODED_TITLE=$(echo "$TITLE" | jq -Rr @uri)

    RESPONSE=$(curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        "$GITLAB_API/projects/$PROJECT_ID/milestones?title=$ENCODED_TITLE")

    echo "$RESPONSE" | jq -r '.[0].id // empty'
}

# Create issue
create_issue() {
    TITLE="$1"
    DESCRIPTION="$2"
    LABELS="$3"
    MILESTONE_ID="$4"

    DESCRIPTION_ESCAPED=$(echo "$DESCRIPTION" | jq -Rs .)

    if [ "$DRY_RUN" = true ]; then
        echo -e "${YELLOW}[DRY RUN] Would create issue: $TITLE${NC}"
        return
    fi

    RESPONSE=$(curl -s --request POST \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        --header "Content-Type: application/json" \
        --data "{\"title\":\"$TITLE\",\"description\":$DESCRIPTION_ESCAPED,\"labels\":\"$LABELS\",\"milestone_id\":$MILESTONE_ID}" \
        "$GITLAB_API/projects/$PROJECT_ID/issues")

    IID=$(echo "$RESPONSE" | jq -r '.iid // empty')

    if [ -z "$IID" ]; then
        ERROR=$(echo "$RESPONSE" | jq -r '.message // "Unknown error"')
        echo -e "${RED}ERROR: Failed to create issue '$TITLE': $ERROR${NC}"
    else
        echo -e "${GREEN}Created issue #$IID: $TITLE${NC}"
    fi
}

# Create OSINT MVP issues
create_osint_issues() {
    MILESTONE_ID=$(get_milestone_id "MVP")

    if [ -z "$MILESTONE_ID" ]; then
        echo -e "${RED}ERROR: MVP milestone not found${NC}"
        return
    fi

    echo -e "${BLUE}Creating OSINT MVP issues (milestone ID: $MILESTONE_ID)...${NC}"
    echo ""

    # Issue 1: RunCoordinator
    create_issue \
        "[OSINT] Implement RunCoordinator Module" \
        "## Overview

Create the RunCoordinator module to wire the Modern Epistemic system to MCP Blackboard for real-time multi-instance coordination.

## Requirements

- Create \`apps/prismatic/lib/prismatic/run_coordinator.ex\`
- Estimated LOC: ~200 lines
- Priority: P1 - CRITICAL

## Public API

\`\`\`elixir
def start_run(case_id, run_id, opts \\\\\\ [])
def handle_progress(run_id, progress_data)
def complete_run(run_id, results)
def cancel_run(run_id)
\`\`\`

## Integration Points

- \`Prismatic.Investigations\` context
- \`Prismatic.OSINT.InvestigationOrchestrator\`
- \`PrismaticBlackboard\`
- \`Phoenix.PubSub\`

## Definition of Done

- [ ] Module compiles with zero warnings
- [ ] All 4 public functions implemented
- [ ] Unit tests for each function
- [ ] Integration test: start_run -> progress -> complete
- [ ] MCP Blackboard frames verified
- [ ] PubSub events broadcasted correctly
- [ ] Documentation complete

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step2.Task1" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 2: Investigation Form Component
    create_issue \
        "[OSINT] Create Investigation Form Component" \
        "## Overview

Create a reusable form component for creating OSINT investigations.

## Requirements

- Create \`apps/prismatic_web/lib/prismatic_web/components/osint_investigation_form.ex\`
- Estimated LOC: ~100 lines
- Priority: P1 - CRITICAL

## Form Fields

- Identifier (text input) - email, URL, ICO, etc.
- Identifier Type (select) - :email, :url, :ico, :person, :organization
- Title (optional text input)
- Priority (select) - :low, :normal, :high, :critical
- Operation Profile (select)

## Definition of Done

- [ ] Form renders with TailwindCSS + Flowbite styling
- [ ] Client-side validation
- [ ] Server-side validation via changeset
- [ ] Submit triggers parent LiveView callback
- [ ] Accessible (ARIA labels, keyboard navigation)
- [ ] Component test covering render + submit

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step0.Task1" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 3: Cases List LiveView
    create_issue \
        "[OSINT] Create Cases List LiveView" \
        "## Overview

Main dashboard listing all investigation cases with filters.

## Requirements

- Create \`apps/prismatic_web/lib/prismatic_web/live/osint_cases_live.ex\`
- Route: \`/osint/cases\`
- Estimated LOC: ~150 lines
- Priority: P1 - CRITICAL

## UI Components

- Header with 'New Investigation' button
- Filter bar (status, priority, identifier type)
- Table with columns: Identifier, Type, Status, Priority, Created At, Actions
- Pagination (25 per page)
- Modal for creating new case

## Real-Time Features

- Subscribe to Phoenix.PubSub topic
- Auto-update when cases created/updated
- Flash messages for user actions

## Definition of Done

- [ ] Page renders with Flowbite components
- [ ] Filter functionality works
- [ ] Create case modal opens/closes
- [ ] Delete case with confirmation
- [ ] Real-time updates via PubSub
- [ ] Pagination works
- [ ] LiveView test covering all events
- [ ] Route configured

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step7.Task1" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 4: Case Detail LiveView
    create_issue \
        "[OSINT] Create Case Detail LiveView" \
        "## Overview

Display case details and all associated runs.

## Requirements

- Create \`apps/prismatic_web/lib/prismatic_web/live/osint_case_detail_live.ex\`
- Route: \`/osint/cases/:id\`
- Estimated LOC: ~180 lines
- Priority: P1 - CRITICAL

## UI Sections

1. Case Header - Identifier, Type, Status, Priority, timestamps
2. Runs Table - Run ID, Status, Progress %, Started At, Duration, Actions
3. Real-Time Progress - WebSocket subscription
4. Results Preview - Click to navigate or inline preview

## Definition of Done

- [ ] Case details display correctly
- [ ] Runs table shows all runs for case
- [ ] Start run creates new EpistemicRun
- [ ] Real-time progress updates via PubSub
- [ ] Cancel run functionality works
- [ ] Navigate to results page
- [ ] LiveView test covering all scenarios
- [ ] Route configured

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step7.Task2" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 5: Run Progress LiveView
    create_issue \
        "[OSINT] Create Run Progress LiveView" \
        "## Overview

Real-time investigation run monitoring dashboard.

## Requirements

- Create \`apps/prismatic_web/lib/prismatic_web/live/osint_run_progress_live.ex\`
- Route: \`/osint/runs/:id/progress\`
- Estimated LOC: ~220 lines
- Priority: P1 - CRITICAL

## UI Components

1. Header Section - Run ID, Case identifier, Status, Cancel button
2. Overall Progress - Progress bar, Current phase, Time elapsed
3. Phase Timeline - Visual timeline of investigation phases
4. Active Sources Panel - Grid of source cards with status
5. Findings Stream - Real-time stream of findings

## Real-Time Features

- Subscribe to investigation-specific PubSub topic
- Update progress bar every second
- Stream findings as they arrive
- Show phase transitions
- Flash notification on completion

## Definition of Done

- [ ] Real-time progress updates (< 100ms latency)
- [ ] All phases displayed correctly
- [ ] Sources grid updates live
- [ ] Findings stream works
- [ ] Cancel run functionality
- [ ] Redirect to results on completion
- [ ] LiveView test with PubSub mocks
- [ ] Route configured

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step7.Task3" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 6: Results Display LiveView
    create_issue \
        "[OSINT] Create Results Display LiveView" \
        "## Overview

Display completed investigation results with export options.

## Requirements

- Create \`apps/prismatic_web/lib/prismatic_web/live/osint_run_results_live.ex\`
- Route: \`/osint/runs/:id/results\`
- Estimated LOC: ~180 lines
- Priority: P1 - CRITICAL

## UI Sections

1. Results Header - Run summary, Export buttons, Back link
2. Statistics Panel - Findings count, Sources queried, Success rate
3. Findings Table - Source, Type, Confidence, Timestamp, Details
4. Actions - Export to Markdown, JSON, PDF

## Definition of Done

- [ ] Results display correctly
- [ ] Findings table filterable/sortable
- [ ] Markdown export works
- [ ] JSON export works
- [ ] Statistics accurate
- [ ] LiveView test
- [ ] Route configured

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Step7.Task4" \
        "priority::critical,domain::osint,type::feature" \
        "$MILESTONE_ID"

    # Issue 7: E2E Integration Test
    create_issue \
        "[OSINT] Create E2E Integration Test" \
        "## Overview

Verify complete E2E flow from UI to report.

## Requirements

- Create \`apps/prismatic_web/test/integration/osint_e2e_test.exs\`
- Estimated LOC: ~150 lines
- Priority: P1 - CRITICAL

## Test Scenarios

1. Email investigation from creation to results
2. Real-time progress updates via PubSub
3. Cancel running investigation

## Test Flow

1. Navigate to cases list
2. Click 'New Investigation' button
3. Fill form and submit
4. Verify case created in database
5. Navigate to case detail
6. Start investigation run
7. Verify run created
8. Navigate to progress page
9. Wait for completion
10. Verify run completed
11. Navigate to results
12. Verify MCP Blackboard coordination
13. Test export functionality

## Definition of Done

- [ ] E2E test passes
- [ ] Real-time updates tested
- [ ] Cancel functionality tested
- [ ] MCP coordination verified
- [ ] Test runs in < 5 seconds (with mocks)
- [ ] All quality gates pass

## Reference

\`/docs/osint/osint_mvp_backlog_m1_e2e.md\` - Task M1.OSINT.E2E.Test.Task1" \
        "priority::critical,domain::osint,type::testing" \
        "$MILESTONE_ID"

    echo ""
    echo -e "${GREEN}Created 7 OSINT MVP issues${NC}"
}

# Create M&A issues
create_ma_issues() {
    MILESTONE_ID=$(get_milestone_id "MVP")

    if [ -z "$MILESTONE_ID" ]; then
        echo -e "${RED}ERROR: MVP milestone not found${NC}"
        return
    fi

    echo -e "${BLUE}Creating M&A issues (milestone ID: $MILESTONE_ID)...${NC}"
    echo ""

    # Issue: M&A Elixir Implementation
    create_issue \
        "[M&A] Implement Elixir Modules for M&A Platform" \
        "## Overview

Implement the Elixir modules to support the M&A AIAD agents.

## Current Status

- 6 AIAD agent specifications deployed (4,900 LOC)
- 3 AIAD command specifications created (600 LOC)
- Elixir implementation: PENDING

## Required Modules

### Core Context

- \`Prismatic.MandA.Deals\` - Deal lifecycle management
- \`Prismatic.MandA.DueDiligence\` - DD process coordination
- \`Prismatic.MandA.Reports\` - Report generation

### Schemas

- \`Prismatic.MandA.Deal\` - Deal entity
- \`Prismatic.MandA.Company\` - Target company info
- \`Prismatic.MandA.Finding\` - DD findings
- \`Prismatic.MandA.Report\` - Generated reports

### Workers

- \`Prismatic.MandA.Workers.FinancialAnalyzer\`
- \`Prismatic.MandA.Workers.TechAssessor\`
- \`Prismatic.MandA.Workers.MarketAnalyst\`
- \`Prismatic.MandA.Workers.RiskAssessor\`

## Definition of Done

- [ ] All context modules implemented
- [ ] All schemas with migrations
- [ ] Worker processes functional
- [ ] Unit tests > 90% coverage
- [ ] Integration with MCP tools

## AIAD Agents

- \`ma-deal-manager.agent.md\`
- \`ma-financial-analyst.agent.md\`
- \`ma-tech-assessor.agent.md\`
- \`ma-market-analyst.agent.md\`
- \`ma-risk-assessor.agent.md\`
- \`ma-integration-planner.agent.md\`" \
        "priority::high,domain::m-and-a,type::feature" \
        "$MILESTONE_ID"

    # Issue: M&A LiveView Dashboard
    create_issue \
        "[M&A] Create M&A Deal Management LiveView Dashboard" \
        "## Overview

Create the LiveView interface for M&A deal management.

## Required Pages

### Deal List (/ma/deals)

- List all deals with status filters
- Create new deal button
- Quick actions (start DD, view report)

### Deal Detail (/ma/deals/:id)

- Deal overview and timeline
- DD status and progress
- Findings summary
- Report generation

### DD Progress (/ma/deals/:id/dd)

- Real-time DD progress
- Source-by-source status
- Findings stream
- Risk indicators

### Report View (/ma/deals/:id/report)

- Generated report display
- Export options (PDF, DOCX, MD)
- Share functionality

## UI Components

- Deal status badges
- Progress indicators
- Findings tables
- Risk heat maps
- Timeline visualization

## Definition of Done

- [ ] All 4 pages implemented
- [ ] Real-time updates via PubSub
- [ ] Report generation works
- [ ] Export functionality
- [ ] Responsive design
- [ ] LiveView tests" \
        "priority::high,domain::m-and-a,type::feature" \
        "$MILESTONE_ID"

    echo ""
    echo -e "${GREEN}Created 2 M&A issues${NC}"
}

# Main function
main() {
    echo ""
    echo "=========================================="
    echo "  Prismatic Platform Issue Creation"
    echo "=========================================="
    echo ""

    if [ "$DRY_RUN" = true ]; then
        echo -e "${YELLOW}Running in DRY RUN mode - no issues will be created${NC}"
        echo ""
    fi

    check_requirements

    echo -e "${BLUE}Creating issues for milestone: $TARGET_MILESTONE${NC}"
    echo ""

    case "$TARGET_MILESTONE" in
        MVP)
            create_osint_issues
            create_ma_issues
            ;;
        *)
            echo -e "${YELLOW}No issue templates defined for milestone: $TARGET_MILESTONE${NC}"
            ;;
    esac

    echo ""
    echo -e "${GREEN}Issue creation complete!${NC}"
}

# Run main function
main
