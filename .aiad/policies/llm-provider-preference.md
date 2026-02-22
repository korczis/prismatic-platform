# LLM Provider Preference Policy

**Policy ID**: `llm-provider-preference-v1.0`
**Created**: 2025-12-04
**Authority**: ARCHER SUPREME Local LLM Integration
**Scope**: All AIAD agents, commands, and workflows

## Overview

This policy establishes **LOCAL-FIRST LLM USAGE** as the primary directive for all AI operations within the AIAD framework. Local LLM providers (Ollama, LM Studio) are prioritized for development, testing, and cost-effective operations.

## Provider Priority Order

### Development Environment
1. **Primary**: Ollama (local)
2. **Fallback 1**: LM Studio (local)
3. **Fallback 2**: OpenAI (remote - API cost)
4. **Fallback 3**: Anthropic (remote - API cost)

### Production Environment
1. **Primary**: Ollama (local if available)
2. **Fallback 1**: OpenAI (remote)
3. **Fallback 2**: Anthropic (remote)
4. **Fallback 3**: LM Studio (local)

## Implementation Guidelines

### For AIAD Agents
- **Default Behavior**: All agent LLM calls should use local providers first
- **Fallback Strategy**: Automatic failover to remote providers only if local unavailable
- **Model Selection**: Use locally optimized models (llama3.2, codellama, mistral)
- **Performance**: Log provider usage and latency for optimization

### For AIAD Commands
- **Slash Commands**: All `/command` executions prioritize local LLM
- **Development Commands**: `/code`, `/explain`, `/doc` should use local reasoning
- **OSINT Commands**: Can use remote for specialized analysis when local insufficient

### For AIAD Workflows
- **IR/PVM Pipeline**: Use local LLM for all reasoning steps by default
- **MCP Coordination**: Consider local provider latency in entropy calculations
- **Agent Orchestration**: Prefer local LLM for coordination decisions

## Configuration Enforcement

### Environment Variables
```bash
# Local LLM endpoints
OLLAMA_BASE_URL="http://localhost:11434"
LMSTUDIO_BASE_URL="http://localhost:1234"

# Provider preference
LLM_DEFAULT_PROVIDER="ollama"
LLM_FALLBACK_PROVIDERS="lm_studio,openai,anthropic"
```

### AIAD Runtime Configuration
- **Local Provider Detection**: Auto-detect running Ollama/LMStudio instances
- **Health Monitoring**: Continuous provider health checks
- **Graceful Degradation**: Fallback to remote only when local failed

## Cost Optimization Benefits

### Development Savings
- **Zero API Costs**: Local providers eliminate OpenAI/Anthropic charges during development
- **Unlimited Usage**: No rate limits or token restrictions for experimentation
- **Privacy**: Sensitive data never leaves local environment

### Performance Benefits
- **Low Latency**: Local inference typically faster than API calls
- **Offline Capability**: Development continues without internet connectivity
- **Resource Control**: Full control over model selection and inference parameters

## Quality Assurance

### Testing Requirements
- **Local Provider Tests**: All AIAD components must work with local LLMs
- **Fallback Tests**: Verify graceful degradation to remote providers
- **Performance Tests**: Benchmark local vs remote provider performance

### Monitoring Requirements
- **Provider Usage Tracking**: Log which provider was used for each LLM call
- **Failure Monitoring**: Track fallback events and failure reasons
- **Cost Tracking**: Monitor API costs when remote providers are used

## Compliance Verification

### Automated Checks
- **Provider Selection Audit**: Verify local providers are attempted first
- **Configuration Validation**: Ensure proper local provider configuration
- **Fallback Logic Testing**: Verify fallback chain operates correctly

### Manual Reviews
- **Weekly Provider Usage Reports**: Review local vs remote usage patterns
- **Cost Analysis**: Monthly analysis of LLM-related API costs
- **Performance Reviews**: Quarterly evaluation of local vs remote performance

## Implementation Status

- ✅ **Core LLM Module**: Default provider changed to `:ollama`
- 🔄 **AIAD Runtime**: Policy loaded into AIAD framework
- ⏳ **PVM Integration**: PVM pipeline configuration pending
- ⏳ **MCP Integration**: MCP entropy calculations pending

## References

- **[Local LLM Integration Map](../.claude/integration-maps/local-llm-integration-map.md)** - Complete integration analysis
- **[LLM Module Configuration](../apps/prismatic/lib/prismatic/llm.ex)** - Core provider configuration
- **[AIAD Manifest](../manifest.toml)** - AIAD framework configuration

---

**Policy Status**: ✅ **ACTIVE**
**Next Review**: 2025-12-11
**Authority**: ARCHER SUPREME Local LLM Integration Mission

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
