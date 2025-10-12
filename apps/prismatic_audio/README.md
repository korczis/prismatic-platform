# PrismaticAudio

Real-time Speech-to-Text processing system with hybrid multi-provider routing.

## Architecture

See [`docs/architecture/real-time-stt-architecture.md`](../../docs/architecture/real-time-stt-architecture.md) for complete system design.

## Configuration

### API Keys

Set environment variables for cloud providers:

```bash
# Deepgram (primary provider)
export DEEPGRAM_API_KEY="your_deepgram_api_key"

# AssemblyAI (secondary provider)
export ASSEMBLYAI_API_KEY="your_assemblyai_api_key"
```

Get API keys:
- Deepgram: https://console.deepgram.com/
- AssemblyAI: https://www.assemblyai.com/

### Testing with API Keys

Tests that require API keys are tagged with `@moduletag :external_api` and `@tag :skip`.

To run with real API keys:
```bash
export DEEPGRAM_API_KEY="..."
export ASSEMBLYAI_API_KEY="..."
mix test --include external_api
```

## Providers

- **Deepgram** (`:deepgram`) - Primary, ~150ms P50 latency, Czech support
- **AssemblyAI** (`:assembly_ai`) - High accuracy backup
- **WhisperLocal** (`:whisper_local`) - Coming in Phase 8 (local/privacy)

## Development Status

- [x] Phase 1: Foundation
- [x] Phase 2: Architecture
- [x] Phase 3: Rustler NIF Scaffold
- [x] Phase 4: STT Behavior & Router
- [x] Phase 5: Audio Ingest Pipeline
- [x] Phase 7: Cloud Providers (Deepgram, AssemblyAI)
- [ ] Phase 6: VAD & Normalization
- [ ] Phase 8: Local Whisper
- [ ] Phase 9-12: UI, Analysis, Testing

## Running Tests

```bash
cd apps/prismatic_audio
mix test
```

## Running Tests with Coverage

```bash
cd apps/prismatic_audio
mix test --cover
```

## SLOs

- Latency: P50 ≤ 150ms (cloud), P95 ≤ 600ms
- Reliability: Fatal rate < 0.1%
- Test Coverage: ≥ 85%

## Features

### Phase 1: Foundation (Current)

- ✅ OTP application with supervision tree
- ✅ Health check endpoint
- ✅ Telemetry integration with periodic metrics
- ✅ Test suite with comprehensive coverage

### Future Phases

- Phase 2: STT behavior interface and policy-driven router
- Phase 3: Audio ingest pipeline with Rustler NIF
- Phase 4: Voice Activity Detection (VAD)
- Phase 5: Provider adapters (Deepgram, AssemblyAI, Whisper Local)
- Phase 6: Result aggregation and stabilization
- Phase 7: Telemetry and Kernel integration
- Phase 8: LiveView UI components
- Phase 9: Storage integration (multi-backend)
- Phase 10: Analysis systems (sentiment, topics, fallacy detection)
- Phase 11: Security and privacy controls
- Phase 12: Evaluation and optimization

## Integration

This application is designed to be integrated with the Prismatic Platform as an isolated OTP application boundary. It follows the "alpine climbing" methodology with incremental, test-driven development.

## API

### Health Check

```elixir
PrismaticAudio.health()
# => %{
#      status: :ok,
#      app: :prismatic_audio,
#      version: "0.1.0",
#      uptime_ms: 12345
#    }
```

## Rust NIF Setup

### Prerequisites
- Rust toolchain (1.70+): `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh`
- Cargo installed and in PATH

### Building
```bash
cd apps/prismatic_audio
mix deps.get    # Downloads Rustler
mix compile     # Compiles Rust NIF automatically
```

### Development
```bash
# Format Rust code
cd native/prismatic_audio_native
cargo fmt

# Run Clippy linter
cargo clippy

# Run Rust tests (when added)
cargo test
```

### Troubleshooting

**NIF fails to load:**
- Ensure Rust toolchain is installed: `rustc --version`
- Check compiler output in `native/prismatic_audio_native/target/`
- Verify `.so` file exists: `ls priv/native/`

**Compilation errors:**
- Clean build: `mix clean && mix compile`
- Update Rustler: `mix deps.update rustler`

## Dependencies

- `telemetry` - Metrics and instrumentation
- `telemetry_poller` - Periodic metrics collection
- `rustler` - Rust NIF integration

## License

Copyright (c) 2025 Prismatic Platform
