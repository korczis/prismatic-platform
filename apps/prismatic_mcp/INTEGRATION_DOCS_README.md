# Prismatic MCP Integration Documentation

**Version**: 2.0.0 (Foundation 17 Tools + Claude Code Integration)  
**Last Updated**: 2026-05-23  
**Status**: Production Ready ✅  

---

## 📚 Documentation Index

This directory contains comprehensive documentation for integrating Prismatic Platform with Claude Code via the MCP server.

### Core Documentation

| Document | Purpose | Audience |
|----------|---------|----------|
| **[Claude Code Integration Guide](CLAUDE_CODE_MCP.md)** | Complete setup and usage guide | Users, Developers |
| **[Main MCP Documentation](CLAUDE.md)** | Platform architecture and API reference | Developers, System Admins |
| **[Troubleshooting Guide](TROUBLESHOOTING.md)** | Common issues and solutions | All Users |
| **[Security Documentation](SECURITY.md)** | Security model and best practices | Security Teams, System Admins |

### Configuration Examples

| File | Purpose |
|------|---------|
| **[Basic Configuration](priv/claude_code_mcp.example.json)** | Simple Claude Code setup |
| **[Full Configuration](priv/claude_code_full.example.json)** | Advanced configuration with examples |

### Scripts & Tools

| Script | Purpose |
|--------|---------|
| **[Setup Script](scripts/setup_claude_code.sh)** | Automated Claude Code integration setup |
| **[Smoke Test](scripts/smoke_test.sh)** | Comprehensive testing of all 17 Foundation tools |

---

## 🚀 Quick Start (30 seconds)

```bash
# 1. Automated setup (recommended)
./scripts/setup_claude_code.sh

# 2. Manual setup
cd apps/prismatic_mcp
mix run --no-halt &  # Start MCP server

# Add to Claude Code config:
claude config mcp add prismatic-platform

# 3. Test integration
claude mcp call prismatic-platform platform.describe '{}'
```

---

## 🔧 Foundation 17 Tools

The Prismatic MCP server provides 17 high-value tools for Claude Code integration:

### Platform & Runtime (2 tools)
- `platform.describe` - Platform identity and capabilities
- `runtime.health` - Health monitoring and metrics

### Development Tools (5 tools)
- `app.list` - List umbrella applications  
- `dependency.trace` - Trace app/module dependencies
- `compile.check` - Mix compile with structured output
- `credo.check` - Credo static analysis
- `test.run` - Targeted test execution

### Session Management (3 tools)
- `session_context.get` - Current session context
- `blackboard.read` - Read shared state
- `blackboard.write` - Write to shared state with audit

### Agent Coordination (2 tools)  
- `agent.discover` - Discover 552+ available agents
- `agent.route` - Route tasks to best-matched agent

### File Operations (3 tools)
- `file.read` - Read files with path validation
- `file.write` - Write files with backup creation
- `file.edit` - Edit files with string replacement

### Search & Discovery (2 tools)
- `search.glob` - Find files using glob patterns
- `search.grep` - Text search with regex support

---

## 📖 Documentation Guide by Role

### 🧑‍💻 **For Users (Getting Started)**

1. **Start Here**: [Claude Code Integration Guide](CLAUDE_CODE_MCP.md)
   - Installation and configuration
   - Tool usage examples
   - Common workflows

2. **If Issues**: [Troubleshooting Guide](TROUBLESHOOTING.md)
   - Common problems and solutions
   - Debug procedures
   - Health check scripts

3. **Quick Setup**: Run `./scripts/setup_claude_code.sh`

### 🧑‍🔧 **For Developers**

1. **Architecture**: [Main MCP Documentation](CLAUDE.md)
   - System architecture
   - API reference
   - Tool implementation details

2. **Tool Implementation**: `lib/prismatic/mcp/foundation.ex`
   - Foundation 17 tools source code
   - Extension patterns
   - Custom tool development

3. **Testing**: `./scripts/smoke_test.sh`
   - Comprehensive test suite
   - Performance benchmarks
   - Integration validation

### 🛡️ **For Security Teams**

1. **Security Model**: [Security Documentation](SECURITY.md)
   - Threat model and controls
   - Authentication and authorization
   - Audit and monitoring

2. **Secure Deployment**: [Security Documentation](SECURITY.md#secure-deployment-practices)
   - Production deployment checklist
   - Security configuration
   - Incident response procedures

### 🏗️ **For System Administrators**

1. **Deployment**: [Claude Code Integration Guide](CLAUDE_CODE_MCP.md#installation--configuration)
   - Server setup and configuration
   - Network and security settings
   - Monitoring and maintenance

2. **Troubleshooting**: [Troubleshooting Guide](TROUBLESHOOTING.md)
   - System diagnostics
   - Performance optimization
   - Health monitoring

---

## 🔗 Key Features

### ✅ **Security & Safety**
- Path validation with allowlist enforcement
- Content sanitization and size limits
- Authentication and authorization controls
- Comprehensive audit logging
- Rate limiting and resource controls

### ✅ **Developer Experience**
- Zero-configuration auto-discovery
- Intelligent error handling and recovery
- Comprehensive documentation and examples
- Automated setup and testing scripts
- Real-time health monitoring

### ✅ **Performance & Reliability**  
- Intelligent caching with TTL management
- Connection pooling and circuit breakers
- Resource limits and quota enforcement
- Concurrent tool execution support
- Performance monitoring and optimization

### ✅ **Platform Integration**
- Direct access to 552+ agents
- Seamless file system operations
- Session state management via blackboard
- Real-time agent discovery and routing
- Comprehensive platform introspection

---

## 🆘 Getting Help

### Documentation Priority Order

1. **Quick Issues**: [Troubleshooting Guide](TROUBLESHOOTING.md) - Start here for common problems
2. **Setup Questions**: [Claude Code Integration Guide](CLAUDE_CODE_MCP.md) - Comprehensive setup guide
3. **Technical Details**: [Main MCP Documentation](CLAUDE.md) - Architecture and API reference
4. **Security Concerns**: [Security Documentation](SECURITY.md) - Security model and best practices

### Health Check Commands

```bash
# Quick health check
curl -s http://localhost:3333/mcp/describe | jq .

# Comprehensive testing
./scripts/smoke_test.sh

# Claude Code tool verification
claude mcp tools prismatic-platform
claude mcp call prismatic-platform platform.describe '{}'
```

### Support Channels

- **Issues**: [GitLab Issues](https://gitlab.com/korczis/prismatic-platform/-/issues)
- **Discussions**: [GitHub Discussions](https://github.com/korczis/prismatic-platform/discussions)  
- **Email**: korczis@gmail.com
- **Documentation**: This directory contains everything you need

---

## 📋 Implementation Checklist

### ✅ **Completed**
- [x] Foundation 17 tools implementation
- [x] Claude Code integration guide
- [x] Configuration examples (basic + advanced)
- [x] Comprehensive troubleshooting guide
- [x] Security documentation and controls
- [x] Automated setup script
- [x] Smoke test suite for all tools
- [x] Performance optimization
- [x] Error handling and recovery
- [x] Audit logging and monitoring
- [x] Path validation and content security
- [x] Rate limiting and resource controls

### 🔄 **Ongoing**
- [ ] User feedback collection and integration
- [ ] Performance monitoring in production
- [ ] Security audit and penetration testing
- [ ] Documentation updates based on usage
- [ ] Additional tool development based on demand

---

## 📊 Version History

| Version | Date | Changes |
|---------|------|---------|
| **2.0.0** | 2026-05-23 | Foundation 17 tools + Claude Code integration |
| **1.5.0** | 2025-12-16 | Gateway infrastructure + basic tools |
| **1.0.0** | 2025-10-26 | Initial MCP server implementation |

---

## 🤝 Contributing

### Documentation Improvements
- Submit issues for unclear sections
- Provide real-world usage examples
- Suggest additional troubleshooting scenarios

### Code Contributions
- New Foundation tools
- Performance optimizations
- Security enhancements
- Test coverage improvements

### Testing
- Report integration issues
- Submit edge case scenarios
- Provide environment-specific feedback

---

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

*Complete documentation for Prismatic Platform MCP integration with Claude Code | Foundation 17 Tools | Production Ready | 2026-05-23*