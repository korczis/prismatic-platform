---
description: Launch and manage Livebook development environment
argument-hint: [action] [livebook-name]
model: claude-sonnet-4-20250514
allowed-tools: Bash, Read, Write, Edit
---

# 📓 Livebook Development Environment

**Classification**: CONFIDENTIAL
**Operational Authority**: Development Operations
**Mission Type**: Developer Experience Enhancement

Launch and manage Livebook development environment for tactical operations.

## Mission Parameters
- **Action**: $1 (start, stop, open, create, list)
- **Livebook**: $2 (optional - specific livebook name)
- **Environment**: Development
- **Security**: Local development only

## Livebook Operations

Executing livebook command: **${1:-list}** for target: **${2:-all}**

### Available Actions:
- `start` - Start Livebook server
- `stop` - Stop Livebook server
- `open` - Open specific livebook
- `create` - Create new livebook from template
- `list` - List available livebooks

### Tactical Livebook Library:
- `ghost-recon-osint` - OSINT intelligence operations
- `prismatic-connect` - Connect to live Elixir systems
- `performance-siege` - System performance testing
- `migration-ops` - Legacy system migration tools

## Execution

Let me execute the livebook operation:

```bash
case "$1" in
  "start")
    echo "🚀 Starting Livebook server..."
    livebook server --open
    ;;
  "stop")
    echo "🛑 Stopping Livebook server..."
    pkill -f livebook
    ;;
  "open")
    if [ -n "$2" ]; then
      echo "📂 Opening livebook: $2"
      open "http://localhost:8080/explore/notebooks/livebooks/$2"
    else
      echo "📂 Opening Livebook home"
      open "http://localhost:8080"
    fi
    ;;
  "list")
    echo "📚 Available Tactical Livebooks:"
    ls -la livebooks/*/
    ;;
  "create")
    echo "📝 Creating new livebook: $2"
    # Would create from template
    ;;
  *)
    echo "📋 Available livebook operations:"
    echo "  /livebook start    - Start Livebook server"
    echo "  /livebook stop     - Stop Livebook server"
    echo "  /livebook list     - List available livebooks"
    echo "  /livebook open     - Open Livebook interface"
    echo "  /livebook create   - Create new livebook"
    ;;
esac
```

**Ready for livebook operations** 📓

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
