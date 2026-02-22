# Landing Page Protection System

## 🛡️ Overview

The Landing Page Protection System ensures the stability and integrity of critical landing pages in the Prismatic Platform. This system was implemented after discovering issues with multiple Phoenix servers running simultaneously, causing 500 errors and landing page conflicts.

## 🎯 Purpose

1. **Prevent Server Conflicts** - Detect and prevent multiple Phoenix instances on same port
2. **Protect Route Integrity** - Ensure landing pages use correct controllers
3. **Monitor Content Changes** - Track unauthorized modifications
4. **Maintain User Experience** - Keep landing pages stable and accessible

## 🏗️ Architecture

### Components

```
┌─────────────────────────────────────────────────────────────┐
│                  Landing Page Protection                      │
├────────────────────────────┬──────────────────────────────────┤
│  1. LandingPageGuardian    │  Runtime protection plug        │
│  2. monitor-landing-page.sh │  Continuous monitoring script  │
│  3. Configuration           │  Environment-specific settings  │
│  4. Testing Suite           │  Automated validation          │
└────────────────────────────┴──────────────────────────────────┘
```

### Protection Levels

| Level | Description | Use Case |
|-------|-------------|----------|
| **STRICT** | Block requests on violation | Production |
| **MODERATE** | Log warnings, allow requests | Staging |
| **DEVELOPMENT** | Minimal logging only | Local dev |

## 🚀 Implementation

### 1. Guardian Plug

**Location**: `apps/prismatic_web/lib/prismatic_web/plugs/landing_page_guardian.ex`

The Guardian plug validates:
- Server conflicts (multiple Phoenix instances)
- Route integrity (correct controller/LiveView)
- Template checksums (content tampering)
- Request patterns (suspicious activity)

### 2. Router Integration

Add the Guardian to protected pipelines:

```elixir
pipeline :public_browser do
  plug :browser
  plug PrismaticWeb.Plugs.LandingPageGuardian  # Add this
end
```

### 3. Configuration

**Development** (`config/dev.exs`):
```elixir
config :prismatic_web, :landing_page_guardian,
  enabled: true,
  level: :moderate,
  protected_routes: ["/", "/home", "/hawkeye"],
  checksum_validation: false
```

**Production** (`config/prod.exs`):
```elixir
config :prismatic_web, :landing_page_guardian,
  enabled: true,
  level: :strict,
  protected_routes: ["/", "/home", "/hawkeye"],
  checksum_validation: true,
  alert_on_violation: true,
  alert_channels: [:logger, :telemetry, :slack]
```

## 📊 Monitoring

### Continuous Monitoring Script

```bash
# Start monitoring
./scripts/monitor-landing-page.sh

# Monitor with custom interval
CHECK_INTERVAL=5 ./scripts/monitor-landing-page.sh

# Run in background
nohup ./scripts/monitor-landing-page.sh > landing-monitor.log 2>&1 &
```

The script monitors:
- Server process conflicts
- Landing page HTTP status
- Content verification
- Template integrity

### Telemetry Integration

The Guardian emits telemetry events:

```elixir
:telemetry.execute(
  [:landing_page, :guardian, :violation],
  %{count: 1},
  %{reason: reason, path: path}
)
```

Subscribe to these events for alerting:

```elixir
:telemetry.attach(
  "landing-page-alerts",
  [:landing_page, :guardian, :violation],
  &handle_violation/4,
  nil
)
```

## 🔧 Troubleshooting

### Common Issues

#### 1. Multiple Server Error (Port 4001 Already in Use)

**Symptoms**:
- 500 Internal Server Error on landing page
- "Address already in use" error
- Inconsistent page behavior

**Solution**:
```bash
# Find all Phoenix processes
ps aux | grep beam.smp

# Kill all Phoenix servers
pkill -f 'beam.smp.*phx.server'

# Restart cleanly
iex -S mix phx.server
```

#### 2. Wrong Controller Error

**Symptoms**:
- Guardian blocks requests with "Wrong controller" error
- Landing page shows unexpected content

**Solution**:
```bash
# Verify router configuration
mix compile --force

# Check route definitions
grep -n "get \"/\"" apps/prismatic_web/lib/prismatic_web/router.ex
```

#### 3. Template Missing Error

**Symptoms**:
- Guardian reports "template_missing"
- 404 or blank landing page

**Solution**:
```bash
# Verify template exists
ls -la apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/

# Restore if missing
git checkout -- apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/
```

## 🧪 Testing

### Manual Testing

```bash
# Run Guardian tests
mix test apps/prismatic_web/test/prismatic_web/plugs/landing_page_guardian_test.exs

# Test landing page
curl -I http://localhost:4001

# Verify content
curl http://localhost:4001 | grep "HAWKEYE"
```

### Automated Testing

The test suite validates:
- Guardian allows non-protected routes
- Violations are handled per configured level
- Checksum validation works correctly
- Error pages render properly

## 🚨 Alerts and Notifications

### Logger Integration

All violations are logged with appropriate severity:

```
[error] ⚠️ LANDING PAGE VIOLATION DETECTED
  Reason: {:wrong_controller, WrongController}
  Path: /
  Method: GET
  IP: 127.0.0.1
  Time: 2024-12-28 06:30:00Z
```

### Slack Integration (Production)

Configure Slack webhook for real-time alerts:

```elixir
config :prismatic_web, :landing_page_guardian,
  slack_webhook: System.get_env("SLACK_LANDING_PAGE_WEBHOOK")
```

## 📈 Metrics

Track landing page health:

- **Violation Rate**: Violations per hour
- **Server Conflicts**: Multiple instance detections
- **Template Changes**: Unauthorized modifications
- **Response Times**: Landing page performance

## 🔐 Security Considerations

1. **Checksum Validation**: Enable in production to detect tampering
2. **Rate Limiting**: Combine with existing rate limiters
3. **IP Tracking**: Log and analyze suspicious patterns
4. **Alert Fatigue**: Configure appropriate thresholds

## 🎯 Best Practices

1. **Always use controller-based landing pages** (not LiveView) for public pages
2. **Monitor server processes** regularly
3. **Version control template checksums** in production
4. **Set up automated alerts** for violations
5. **Review logs weekly** for patterns

## 📝 Maintenance

### Weekly Tasks

- Review violation logs
- Update template checksums if legitimately changed
- Check monitoring script health

### Monthly Tasks

- Analyze violation patterns
- Update protection rules
- Review and adjust alert thresholds

### Quarterly Tasks

- Security audit of landing pages
- Performance impact assessment
- Guardian configuration review

## 🔗 Related Documentation

- [HAWKEYE Landing Page Implementation](../apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_controller.ex)
- [Router Configuration](../apps/prismatic_web/lib/prismatic_web/router.ex)
- [Phoenix Server Management](./PHOENIX_SERVER_MANAGEMENT.md)

## 📞 Support

For issues or questions:

1. Check this documentation first
2. Run the monitoring script for diagnostics
3. Review logs in `log/landing_page_guardian.log`
4. Contact platform team if issues persist

---

*Landing Page Protection System - Ensuring stability and integrity of critical entry points*

*Last Updated: 2024-12-28*
*Version: 1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
