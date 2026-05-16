---
"name": "connect"
"description": "Connect to live Elixir/Phoenix systems for tactical operations"
"argument-hint": "[system] [connection-type]"
"allowed-tools": "Bash, Read, Write, Edit"
"model": "claude-sonnet-4-20250514"
---

# 🔗 System Connection Command

**Classification**: CONFIDENTIAL
**Operational Authority**: DevOps Operations Engineer
**Mission Type**: Live System Integration

Connect to live Elixir/Phoenix systems for real-time tactical operations and monitoring.

## Mission Parameters
- **Target System**: $1 (local, staging, production, iex)
- **Connection Type**: $2 (observer, remote_console, livebook, ssh)
- **Operational Security**: Live system protocols
- **Authority**: Development/Operations team

## Connection Operations

Establishing connection to: **${1:-local}** via: **${2:-observer}**

### Available Systems:
- `local` - Local development environment (mix phx.server)
- `staging` - Staging environment connection
- `production` - Production system (restricted access)
- `iex` - Interactive Elixir shell
- `livebook` - Livebook connection to running system

### Connection Types:
- `observer` - :observer GUI for system monitoring
- `remote_console` - Remote IEx console
- `livebook` - Connect Livebook to running node
- `ssh` - SSH tunnel for secure connection

## Tactical Connection Execution

Let me establish the tactical connection:

### Phase 1: System Verification
Verifying target system availability and security clearance...

### Phase 2: Connection Establishment
```bash
case "${1:-local}" in
  "local")
    case "${2:-observer}" in
      "observer")
        echo "🔍 Launching Observer for local system monitoring"
        echo "Execute in IEx: :observer.start()"
        iex -S mix phx.server --eval ":observer.start()"
        ;;
      "iex")
        echo "💻 Starting Interactive Elixir with Phoenix"
        iex -S mix phx.server
        ;;
      "livebook")
        echo "📓 Connecting Livebook to running Phoenix system"
        echo "Node: $(elixir --eval 'IO.puts(Node.self())')"
        livebook server --default-runtime attached:$(elixir --eval 'IO.puts(Node.self())')
        ;;
    esac
    ;;
  "staging")
    echo "⚠️  Connecting to staging environment (requires VPN/credentials)"
    echo "Connection string: ${STAGING_CONNECTION:-user@staging.example.com}"
    ;;
  "production")
    echo "🚨 PRODUCTION ACCESS REQUESTED"
    echo "⚠️  Production access requires additional authorization"
    echo "Contact: DevOps team for production access credentials"
    ;;
  "iex")
    echo "💻 Starting standalone Interactive Elixir"
    iex
    ;;
esac
```

### Phase 3: Connection Monitoring
- Establish secure connection protocols
- Monitor system health and performance
- Maintain operational security standards

## System Integration Commands

Once connected, these tactical operations become available:

### System Health Monitoring
```elixir
# In connected IEx session:
:observer.start()                    # Visual system monitor
:recon.info()                       # System information
:recon.memory()                     # Memory usage analysis
:recon_alloc.memory()               # Memory allocation details
```

### Application Monitoring
```elixir
# Phoenix application specific
Phoenix.PubSub.subscribers(MyApp.PubSub, "topic")  # Check subscribers
Supervisor.which_children(MyApp.Supervisor)         # Check children
Application.get_all_env(:my_app)                    # Get app config
```

### Database Connection Testing
```elixir
# Test database connectivity
MyApp.Repo.query("SELECT 1")        # Basic connectivity test
Ecto.Adapters.SQL.query(MyApp.Repo, "SHOW STATS")  # Database stats
```

### Prismatic Storage Testing
```elixir
# Test storage adapters
PrismaticStorage.health_check(:all)         # Check all adapters
PrismaticStorage.get_metrics(:ets_adapter)  # Get performance metrics
PrismaticStorage.test_connection(:database) # Test specific adapter
```

## Security Protocols

### Development Environment
- ✅ Full access to local development systems
- ✅ Observer and debugging tools enabled
- ✅ Hot code reloading available

### Staging Environment
- ⚠️  Requires VPN connection and staging credentials
- ⚠️  Limited debugging capabilities for security
- ⚠️  Read-only access to sensitive data

### Production Environment
- 🚨 Requires explicit authorization and approval
- 🚨 All operations logged and audited
- 🚨 Emergency access only with incident ticket

**Connection command ready for tactical deployment** 🔗

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
