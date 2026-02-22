# Due Diligence MVP - Usage Guide

## ✅ Complete Flow Working

The Due Diligence MVP is **fully functional** with real-time PubSub streaming, findings aggregation, and summary generation.

## Architecture

```
User Form → DueDiligenceSociety → OSINT Providers → PubSub → LiveView
             (GenServer)          (Parallel Tasks)   (Events)  (Streaming UI)
```

**Key Components:**
- **DueDiligenceSociety** (`apps/prismatic/lib/prismatic/agents/societies/due_diligence_society.ex`) - GenServer orchestrating investigations
- **StubBasicProfile** (`apps/prismatic/lib/prismatic/osint/providers/stub_basic_profile.ex`) - Sample OSINT provider (generates 5 findings)
- **DueDiligenceLive** (`apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex`) - LiveView with real-time streaming
- **Finding** (`apps/prismatic/lib/prismatic/osint/finding.ex`) - Individual intelligence data point
- **Summary** (`apps/prismatic/lib/prismatic/osint/summary.ex`) - Aggregated recommendation

## How to Use

### 1. Access the UI

Navigate to: **http://localhost:4000/dd**

### 2. Start a New Investigation

1. Enter a company name in the form (e.g., "REDACTED s.r.o.", "Test Company Ltd")
2. Click "Start Investigation"
3. You'll be redirected to `/dd/:investigation_id`

### 3. Watch Real-Time Findings Stream In

The page will show:
- **Loading spinner** while investigation runs
- **Findings** appear one-by-one as providers complete
- **Summary card** appears when investigation completes

### 4. Investigation Results

**Summary Card shows:**
- Recommendation: GO / NO_GO / CONDITIONAL_GO
- Overall Risk: low / medium / high / critical
- Findings Count: Total number of intelligence findings
- Critical Flags: Number of deal-breaking issues
- Confidence: Overall confidence score

**Findings show:**
- Title (brief description)
- Risk Level badge (color-coded)
- Snippet (detailed evidence)
- Category (identity, legal, financial, reputation, technical, relationships, activity)
- Confidence score
- Source reference link

## Example Investigation

```bash
# Programmatic test
iex -S mix phx.server

# Start investigation
{:ok, investigation_id} = Prismatic.Agents.Societies.DueDiligenceSociety.start("Test Company")

# Subscribe to events
Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")

# Findings arrive via PubSub:
# - {:dd_finding, investigation_id, %Finding{}}
# - {:dd_summary, investigation_id, %Summary{}}

# Get final status
{:ok, summary} = Prismatic.Agents.Societies.DueDiligenceSociety.get_status(investigation_id)
```

## Data Flow

1. **Investigation Start**:
   ```
   User submits form → handle_event("start_investigation", ...)
   → DueDiligenceSociety.start(subject)
   → Returns {:ok, investigation_id}
   → Redirect to /dd/:investigation_id
   ```

2. **Provider Execution** (Parallel):
   ```
   Task.async_stream → StubBasicProfile.run(subject, state)
   → Generates 5 findings
   → Each finding → GenServer.cast(:finding, ...)
   → Phoenix.PubSub.broadcast → LiveView
   → stream_insert(socket, :findings, finding)
   → DOM automatically updated
   ```

3. **Summary Generation**:
   ```
   All providers complete → aggregate_results
   → Summary.from_findings(...)
   → GenServer.cast(:complete, ...)
   → Phoenix.PubSub.broadcast(:dd_summary, ...)
   → LiveView assigns summary
   → Summary card appears
   ```

## Important Notes

### ⚠️ In-Memory State Only (MVP)

- **Investigations NOT persisted to database**
- Stored in `DueDiligenceSociety` GenServer state
- **State lost on server restart**
- Old investigation IDs become invalid after restart

**This is expected MVP behavior**. Future versions will persist to database.

### ✅ What Works

- ✅ Investigation creation via UI form
- ✅ Real-time PubSub streaming to LiveView
- ✅ Parallel provider execution with backpressure
- ✅ Findings aggregation and deduplication
- ✅ Summary generation with recommendation
- ✅ Risk assessment and critical flags
- ✅ Professional Flowbite UI with proper badges
- ✅ Empty states and loading states
- ✅ Error handling (invalid investigation ID redirects to /dd)

### ❌ Expected Limitations (MVP)

- ❌ No database persistence
- ❌ No investigation history
- ❌ Single OSINT provider (StubBasicProfile)
- ❌ No progress percentage (shows "Investigation in progress...")
- ❌ No investigation cancellation
- ❌ No investigation export (PDF/JSON)

## Testing

### Manual Testing Checklist

1. **Start Server**: `mix phx.server`
2. **Open UI**: http://localhost:4000/dd
3. **Submit Form**: Enter "Test Company Ltd" → Click "Start Investigation"
4. **Verify Redirect**: URL changes to `/dd/:id` (32-character UUID without dashes)
5. **Verify Loading**: See spinner "Investigation in progress..."
6. **Verify Findings**: See 5 findings appear one by one
7. **Verify Summary**: Summary card appears after ~1-2 seconds
8. **Check Recommendation**: Should show "CONDITIONAL_GO" badge
9. **Check Risk**: Should show "medium" overall risk
10. **Check Findings Count**: Should show "5"

### Automated Testing

```bash
# Run DD MVP tests
mix test --only dd_mvp

# Expected results:
# - FindingTest: 13 tests ✅
# - SummaryTest: 13 tests ✅
# - DueDiligenceSocietyTest: 6 tests ✅
```

### Programmatic Testing

```bash
# Create test script
cat > /tmp/test_dd.exs <<'EOF'
{:ok, id} = Prismatic.Agents.Societies.DueDiligenceSociety.start("Test")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{id}")
# Wait for findings and summary via PubSub messages
EOF

# Run
mix run /tmp/test_dd.exs
```

## Routes

- `GET /dd` - Index (investigation form, recent investigations list)
- `GET /dd/:id` - Show (live investigation progress with real-time streaming)
- `POST /api/investigations` - API: Create investigation (JSON)
- `GET /api/investigations/:id` - API: Get investigation status (JSON)

## Configuration

```elixir
# config/config.exs
config :prismatic, Prismatic.Agents.Societies.DueDiligenceSociety,
  providers: [Prismatic.OSINT.Providers.StubBasicProfile],
  max_concurrent: 5,
  provider_timeout: 30_000
```

## Telemetry Events

```elixir
[:prismatic, :dd, :investigation, :start]
[:prismatic, :dd, :investigation, :complete]
[:prismatic, :dd, :provider, :success]
[:prismatic, :dd, :provider, :failure]
```

## Next Steps (Post-MVP)

1. **Database Persistence** - Save investigations, findings, summaries
2. **More Providers** - Add real OSINT providers (Czech Business Registry, Court Records, etc.)
3. **Investigation History** - List view of past investigations
4. **Progress Tracking** - Real-time progress percentage
5. **Export** - PDF reports, JSON export
6. **Cancellation** - Stop running investigations
7. **Cost Tracking** - Track API costs per investigation
8. **Multi-user** - Per-user investigation lists
9. **Investigation Templates** - Configurable investigation workflows
10. **Provider Management** - Enable/disable providers, configure API keys

## Troubleshooting

### Investigation ID not found

**Error**: Flash message "Investigation not found" and redirect to `/dd`

**Cause**: Investigation ID doesn't exist in GenServer state

**Solutions**:
1. Create a fresh investigation through the form
2. Check if server was restarted (loses state)
3. Verify investigation ID is correct (32-character UUID without dashes)

### No findings appearing

**Possible causes**:
1. PubSub not connected (check browser console for LiveView errors)
2. Provider failed (check logs for errors)
3. Investigation still running (wait a few seconds)

**Debug**:
```bash
# Check logs for errors
tail -f log/dev.log | grep -i "investigation\|dd_finding\|dd_summary"

# Check GenServer state
iex> GenServer.call(Prismatic.Agents.Societies.DueDiligenceSociety, :get_state)
```

### Summary not appearing

**Possible causes**:
1. Investigation still running
2. Provider timeout (default 30s)
3. Provider error

**Debug**:
```bash
# Check investigation status
iex> Prismatic.Agents.Societies.DueDiligenceSociety.get_status(investigation_id)
{:error, :still_running} # Still running
{:ok, summary}           # Completed
{:error, :not_found}     # Invalid ID
```

## Files Reference

**Backend (Elixir)**:
- `apps/prismatic/lib/prismatic/agents/societies/due_diligence_society.ex` - Main orchestrator
- `apps/prismatic/lib/prismatic/osint/finding.ex` - Finding struct
- `apps/prismatic/lib/prismatic/osint/summary.ex` - Summary struct
- `apps/prismatic/lib/prismatic/osint/provider.ex` - Provider behaviour
- `apps/prismatic/lib/prismatic/osint/providers/stub_basic_profile.ex` - Sample provider

**Frontend (LiveView)**:
- `apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex` - LiveView component
- `apps/prismatic_web/lib/prismatic_web/router.ex` - Routes (lines 132-133)

**Tests**:
- `apps/prismatic/test/prismatic/osint/finding_test.exs` - Finding tests
- `apps/prismatic/test/prismatic/osint/summary_test.exs` - Summary tests
- `apps/prismatic/test/prismatic/agents/societies/due_diligence_society_test.exs` - Society tests

---

**Status**: ✅ DD MVP Complete (95% → 100%)

**Last Updated**: 2025-10-04

**Contributors**: Claude (Anthropic AI Assistant)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
