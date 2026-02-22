# LLM CLI/TUI Guide

**Version**: 1.0.0
**Created**: 2025-12-14
**Status**: Production Ready
**GitLab**: Epic #126

## Overview

`mix llm.chat` provides a Claude Code-like CLI/TUI interface for interacting with local and cloud LLM backends.

## Quick Start

```bash
# Auto-select first available backend
mix llm.chat

# Use specific backend
mix llm.chat --backend ollama
mix llm.chat --backend lmstudio
mix llm.chat --backend openrouter

# Use specific model
mix llm.chat --model llama3.1:8b

# Custom system prompt
mix llm.chat --system "You are an Elixir expert. Be concise."
```

## Supported Backends

| Backend | Port | Type | Requirements |
|---------|------|------|--------------|
| Ollama | 11434 | Local | `ollama serve` running |
| LM Studio | 1234 | Local | Server started in app |
| OpenRouter | - | Cloud | `OPENROUTER_API_KEY` set |

## CLI Options

```
--backend, -b   Backend (ollama, lmstudio, openrouter, auto)
--model, -m     Model name
--system, -s    System prompt
--temperature   Sampling temperature (0.0-2.0, default: 0.7)
--no-stream     Disable streaming output
```

## Interactive Commands

### Session Management
| Command | Description |
|---------|-------------|
| `/help`, `/h`, `/?` | Show help |
| `/quit`, `/exit`, `/q` | Exit chat |
| `/clear`, `/c` | Clear conversation |
| `/history` | Show conversation |

### Model & Backend
| Command | Description |
|---------|-------------|
| `/model [name]` | Show/switch model |
| `/backend [name]` | Show/switch backend |
| `/models` | List available models |

### Persistence
| Command | Description |
|---------|-------------|
| `/save [file]` | Save to file |
| `/load [file]` | Load from file |
| `/config` | Show configuration |

## Configuration

### File Location
`~/.prismatic/llm-cli.json`

### Example Configuration
```json
{
  "default_backend": "ollama",
  "backends": {
    "ollama": {
      "host": "http://127.0.0.1:11434",
      "model": "llama3.1:8b"
    },
    "lmstudio": {
      "host": "http://127.0.0.1:1234",
      "model": null
    },
    "openrouter": {
      "model": "meta-llama/llama-3.1-8b-instruct"
    }
  },
  "temperature": 0.7,
  "stream": true,
  "system_prompt": null
}
```

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `LLM_BACKEND` | Default backend | auto |
| `OLLAMA_HOST` | Ollama server URL | http://127.0.0.1:11434 |
| `OLLAMA_MODEL` | Default Ollama model | - |
| `LMSTUDIO_HOST` | LM Studio URL | http://127.0.0.1:1234 |
| `LMSTUDIO_MODEL` | Default LM Studio model | - |
| `OPENROUTER_API_KEY` | OpenRouter API key | - |
| `OPENROUTER_MODEL` | Default OpenRouter model | meta-llama/llama-3.1-8b-instruct |

## Architecture

```
Mix.Tasks.Llm.Chat
      │
      ├── PrismaticWeb.LLM.CLI.Session (GenServer)
      │         │
      │         ├── Commands (slash command handling)
      │         ├── Streamer (SSE stream processing)
      │         └── Config (configuration management)
      │
      └── Backend Adapters (Ollama, LM Studio, OpenRouter)
```

## Module Reference

### Session
```elixir
alias PrismaticWeb.LLM.CLI.Session

# Start session
{:ok, pid} = Session.start(%{backend: :ollama, model: "llama3.1:8b"})

# Run interactive loop
Session.run_loop()

# Get state
state = Session.get_state()

# Update config
Session.update_config(%{model: "mistral:7b"})
```

### Commands
```elixir
alias PrismaticWeb.LLM.CLI.Commands

# Handle command
{result, new_state} = Commands.handle("/model llama3.1", state)
# result: :continue | :quit
```

### Streamer
```elixir
alias PrismaticWeb.LLM.CLI.Streamer

# Stream response
{:ok, content} = Streamer.stream_response(messages, backend_info, config)
```

### Config
```elixir
alias PrismaticWeb.LLM.CLI.Config

# Load config
config = Config.load()

# Save config
Config.save(config)

# Get default
default = Config.default()

# Initialize if needed
Config.init_if_needed()
```

## Troubleshooting

### No Backend Available

```bash
# Check Ollama
curl http://127.0.0.1:11434/v1/models

# Check LM Studio
curl http://127.0.0.1:1234/v1/models

# Check OpenRouter
echo $OPENROUTER_API_KEY
```

### Streaming Not Working

1. Ensure backend supports SSE
2. Check network connectivity
3. Try `--no-stream` flag

### Model Not Found

1. Run `/models` to list available
2. Check model name spelling
3. For Ollama: `ollama pull <model>`

## Related Documentation

- [Local LLM Development Guide](./local-llm-development.md)
- [LLM Gateway API](../../api/llm-gateway.api.md)

## Files

- `apps/prismatic_web/lib/mix/tasks/llm.chat.ex` - Mix task
- `apps/prismatic_web/lib/prismatic_web/llm/cli/session.ex` - Session GenServer
- `apps/prismatic_web/lib/prismatic_web/llm/cli/commands.ex` - Slash commands
- `apps/prismatic_web/lib/prismatic_web/llm/cli/streamer.ex` - Streaming handler
- `apps/prismatic_web/lib/prismatic_web/llm/cli/config.ex` - Configuration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
