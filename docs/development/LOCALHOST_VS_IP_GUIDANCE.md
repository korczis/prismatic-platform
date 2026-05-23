# Development URL Guidance - localhost vs 127.0.0.1

> 🇨🇿 **Úvodní informace**: Tento dokument řeší historické problémy s WebSocket připojením při použití `localhost:4000` versus `127.0.0.1:4000`. S implementací dual-stack IPv6 podpory (2026-05-23) nyní fungují obě URL adresy spolehlivě. Dokument obsahuje technické pozadí, troubleshooting a doporučené postupy pro vývojáře.

**Status**: MANDATORY for all WebSocket-enabled development
**Updated**: 2026-05-23 (ARCHER SUPREME WebSocket IPv6 Resolution Fix - DUAL-STACK COMPLETE)

---

## Quick Reference

**✅ RECOMMENDED**: `http://127.0.0.1:4000` (explicit IPv4)
**✅ ALSO WORKS**: `http://localhost:4000` (dual-stack support, may use AuxListener on macOS)

---

## The Problem

### Browser Resolution Behavior
- **localhost** → May resolve to IPv6 `::1` depending on system configuration
- **127.0.0.1** → Always resolves to IPv4 `127.0.0.1`

### Server Binding Behavior  
- **Bandit WebSocket server** binds to IPv4 only in development (security/performance)
- **HTTP requests** work for both (HTTP server handles IPv4/IPv6)
- **WebSocket upgrades** fail when browser resolves to IPv6 but server binds IPv4

### Result (After Dual-Stack Implementation)
```
http://localhost:4000/         ✅ HTTP 200 (works)
http://localhost:4000/         ✅ WebSocket 101 (works, may use AuxListener)

http://127.0.0.1:4000/         ✅ HTTP 200 (works)  
http://127.0.0.1:4000/         ✅ WebSocket 101 (works, direct IPv4)
```

---

## Browser Symptoms (Legacy - Fixed in Current Implementation)

~~When using `localhost:4000`, you may see:~~
- ~~"Something went wrong! Attempting to reconnect" banner~~
- ~~LiveView pages that load but never finish connecting~~
- ~~WebSocket connection timeouts in DevTools → Network → WS tab~~
- ~~Intermittent connection issues depending on DNS resolver~~

**Current Status**: These issues have been resolved with dual-stack IPv6 implementation.

---

## Developer Guidelines

### ✅ Recommended Practices
- Use `http://127.0.0.1:4000` for explicit IPv4 testing
- Both `localhost:4000` and `127.0.0.1:4000` work reliably
- Test WebSocket functionality with both URLs to verify dual-stack
- Document platform-specific differences (macOS AuxListener vs Linux native)

### ⚠️ Legacy Issues (Now Fixed)
- ~~Hardcoding `localhost:4000` in documentation~~ → Both URLs supported
- ~~Using `localhost:4000` for WebSocket testing~~ → Both URLs work
- ~~Assuming localhost and 127.0.0.1 are equivalent~~ → Now they are equivalent

### 🔧 Development Setup
```bash
# Start server
mix phx.server

# Test in browser (RECOMMENDED)
open http://127.0.0.1:4000

# Verify WebSocket connectivity
curl -i \
  -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' \
  -H 'Sec-WebSocket-Key: ***REMOVED***' \
  -H 'Origin: http://127.0.0.1:4000' \
  'http://127.0.0.1:4000/live/websocket?vsn=2.0.0'
# Expected: HTTP/1.1 101 Switching Protocols
```

---

## Technical Background

### How Dual-Stack Works
From `config/dev.exs` IPv6 implementation:
- **Primary Binding**: IPv6 wildcard `::` on port 4000 (handles both IPv4 and IPv6)
- **AuxListener (macOS)**: Additional IPv4-only binding on port 4001 for localhost compatibility
- **Linux**: Native dual-stack works without AuxListener
- **Fallback**: Both `localhost:4000` and `127.0.0.1:4000` are supported

### Phoenix LiveView WebSocket Flow
1. Browser loads page via HTTP (works for both localhost/127.0.0.1)
2. JavaScript LiveSocket attempts WebSocket upgrade
3. If browser resolved localhost→IPv6 but server binds IPv4→connection fails
4. LiveView shows "Attempting to reconnect" banner
5. Connection never succeeds until URL changed to 127.0.0.1

---

## Multi-Address WebSocket Support

### Platform-Specific Behavior
- **macOS**: Uses AuxListener (port 4001) for localhost compatibility
- **Linux**: Native dual-stack binding works without auxiliary port
- **Both platforms**: Support both `localhost:4000` and `127.0.0.1:4000`

### Port Binding Details
```bash
# macOS (dual-stack + AuxListener)
lsof -nP -iTCP:4000 -sTCP:LISTEN  # IPv6 wildcard
lsof -nP -iTCP:4001 -sTCP:LISTEN  # IPv4 auxiliary

# Linux (dual-stack only)  
lsof -nP -iTCP:4000 -sTCP:LISTEN  # IPv6 wildcard (handles both)
```

### Configuration Files
- **Main endpoint**: `apps/prismatic_web/lib/prismatic_web/endpoint.ex`
- **AuxListener**: `apps/prismatic_web/lib/prismatic_web/aux_listener.ex` (macOS only)
- **Environment config**: `config/dev.exs` (IPv6 wildcard binding)

## Troubleshooting

### Quick Diagnosis
```bash
# 1. Verify server is running (dual-stack)
lsof -nP -iTCP:4000 -sTCP:LISTEN
# Expected: beam.smp process on [::]:4000 (IPv6 wildcard)

# 2. Verify AuxListener (macOS only)
lsof -nP -iTCP:4001 -sTCP:LISTEN
# Expected: beam.smp process on 127.0.0.1:4001 (macOS auxiliary)

# 3. Test HTTP connectivity (both URLs)
curl -w 'HTTP %{http_code}' http://127.0.0.1:4000/
curl -w 'HTTP %{http_code}' http://localhost:4000/
# Expected: HTTP 200 for both

# 4. Test WebSocket upgrade (both URLs)  
curl -i [websocket headers] http://127.0.0.1:4000/live/websocket
curl -i [websocket headers] http://localhost:4000/live/websocket
# Expected: HTTP/1.1 101 Switching Protocols for both
```

### Browser DevTools Diagnosis
1. Open DevTools → Network tab → WS filter
2. Reload page with `http://127.0.0.1:4000`
3. Look for `/live/websocket` connection
4. Status should be `101 Switching Protocols`

### Common Fixes (Current Implementation)
- ✅ Both `localhost:4000` and `127.0.0.1:4000` should work
- ✅ Check dual-stack binding with `lsof -nP -iTCP:4000 -sTCP:LISTEN`
- ✅ Verify AuxListener on macOS: `lsof -nP -iTCP:4001 -sTCP:LISTEN`
- ✅ Clear browser cache and reload
- ✅ Verify no browser extensions blocking WebSocket
- ✅ Check that server is actually running (`mix phx.server`)

---

## Team Guidelines

### Documentation Standards
- Always mention both URLs when documenting localhost development
- Include IPv6 resolution note in WebSocket troubleshooting docs
- Update README.md to recommend 127.0.0.1:4000

### Testing Requirements
- Playwright tests must verify both localhost and 127.0.0.1 behavior
- WebSocket regression tests use 127.0.0.1 only
- Document IPv6 dependency in test comments

### Support Protocols
- First troubleshooting step: "Try 127.0.0.1:4000 instead"
- Escalate only after confirming both URLs tested
- Log IPv6 resolution issues as environmental, not platform bugs

---

## Related Documentation

- [LiveView WebSocket Regression Runbook](../debug/liveview-websocket-regression.md)
- [WebSocket Configuration Tests](../../test/regression/websocket_configuration_regression_test.exs)  
- [Phoenix Endpoint Configuration](../../apps/prismatic_web/lib/prismatic_web/endpoint.ex)
- [Development Environment Setup](./DEVELOPMENT_SETUP.md)

---

**Created by ARCHER SUPREME authority - 2026-05-23**
**Prevents recurring IPv6/WebSocket support escalations**