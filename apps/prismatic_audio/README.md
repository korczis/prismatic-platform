# Aplikace prismatic_audio — Zpracování zvuku v reálném čase (Real-time Speech-to-Text Processing Engine)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-development-orange.svg)]()
[![Domain](https://img.shields.io/badge/Domain-multi-modal%20AI-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_audio` je vysoce výkonný engine pro real-time zpracování zvuku — především **speech-to-text (STT) transkripce** s podporou českého jazyka, dále voice analýza, hlasový fingerprinting a transkripce podcastů či nahraných rozhovorů. Modul implementuje **hybridní multi-provider routing strategii** napříč třemi STT poskytovateli: primárně Deepgram (cloudový, optimální latence), sekundárně AssemblyAI (zálohový cloud) a lokálně Whisper (offline fallback pro citlivá data nebo výpadky). Routing dynamicky vybírá poskytovatele dle aktuální latence, ceny, jazykové podpory a dostupnosti — s automatickým failoverem.

Klíčovou inženýrskou inovací je **Rustler NIF integrace** — výpočetně náročné operace (audio ingest pipeline, sampling rate konverze, feature extraction, Voice Activity Detection) jsou implementovány v Rustu a volány přímo z Elixiru přes Native Implemented Functions. Tím se obchází overhead Erlang VM pro CPU-bound úlohy a dosahuje se near-bare-metal výkonu. VAD inteligentně segmentuje audio stream a propouští do STT pouze segmenty s aktivní řečí, což redukuje výpočetní zátěž i náklady cloudových API. SLO cíle: P50 latence ≤ 150 ms (cloud), P95 ≤ 600 ms, fatal error rate < 0,1 %, test coverage ≥ 85 %.

Modul je positioned jako enabler **multi-modal AI** napříč platformou — transkribovaný text z `prismatic_audio` slouží jako vstup pro `prismatic_3nl` (NLP analýza), `prismatic_agents` (hlasové příkazy autonomním agentům) a webové UI pro vizualizaci v reálném čase. OSINT use-case zahrnuje transkripci veřejných slyšení, mediálních interview, podcastových archivů a hlasových záznamů z investigativních zdrojů. Integrace s `app_ai_safety` monitoruje transkribované hlasové příkazy na bezpečnostně-kritické instrukce a anomální vzorce.

## Original English content

## Abstract

`prismatic_audio` is a high-performance, real-time Speech-to-Text (STT) processing system designed as a foundational component for voice-enabled AI applications within the Prismatic Platform. It implements a hybrid multi-provider routing strategy (Deepgram, AssemblyAI, local Whisper) for resilience, cost optimization, and accuracy maximization. Leveraging Rustler NIFs for computationally intensive audio ingest pipelines and Voice Activity Detection (VAD), it achieves low-latency, accurate transcription, enabling seamless human-AI voice interaction, multi-modal intelligence, and robust processing of spoken language data streams.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Accurate and low-latency Speech-to-Text (STT) conversion is crucial for effective human-AI voice interaction and the processing of multi-modal data streams. Challenges include varying acoustics, speaker diversity, language complexity, and the computational demands of real-time audio processing. `prismatic_audio` addresses these by integrating advanced engineering and algorithmic principles:

-   **Speech-to-Text (STT) Architectures:** Modern STT systems often employ end-to-end deep learning models (e.g., Google Speech-to-Text, OpenAI Whisper) that directly map audio waveforms to text. These models are typically complex, computationally intensive, and exhibit varying performance characteristics across different languages, accents, and noise conditions.
-   **Hybrid Multi-Provider Routing & Fallback:** To maximize accuracy, minimize latency, and ensure resilience, `prismatic_audio` implements a sophisticated routing mechanism across multiple commercial STT providers ([Deepgram](#deepgram), [AssemblyAI](#assemblyai)) and a local model ([WhisperLocal](#whisperlocal)). This strategy involves dynamic selection based on performance metrics, cost, and language support, with robust failover mechanisms to handle provider outages or performance degradation.
-   **Real-time Audio Processing Pipelines:** Processing continuous audio streams in real-time requires low-latency pipelines capable of high throughput. Techniques such as Voice Activity Detection (VAD) are used to intelligently segment audio, focusing processing power only on segments containing speech, thereby reducing computational load and improving efficiency.
-   **Rustler NIFs for Performance Critical Operations:** For computationally intensive tasks like audio feature extraction, signal processing, and VAD, `prismatic_audio` leverages Native Implemented Functions (NIFs) written in Rust (via Rustler). NIFs allow Elixir applications to call highly optimized native code, bypassing the Erlang VM's overhead for CPU-bound operations and achieving near bare-metal performance.
-   **Multi-Modal AI:** Positioned as a key enabler for multi-modal AI within the platform, `prismatic_audio` transforms the voice modality into a structured text input, which can then be processed by natural language understanding components, facilitating richer human-AI interactions and integrated intelligence.

---

## 2. Architecture & Design

`prismatic_audio` operates as a specialized real-time STT processing engine, ingesting audio streams, transcribing them, and making the resulting text available to other platform components.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Audio Input Sources
        A[Microphone Stream] --> B{Audio Ingest Pipeline};
        C[Audio File Upload] --> B;
    end

    subgraph "Prismatic Audio (prismatic_audio)"
        B -- Processes --> D[Voice Activity Detection (VAD)];
        D -- Extracts Features --> E[Signal Processing (Rustler NIF)];
        E -- Routes To --> F[STT Provider Router];
        F -- Primary --> G[Deepgram Client];
        F -- Backup --> H[AssemblyAI Client];
        F -- Local Fallback --> I[WhisperLocal Client];
        G & H & I -- Return --> J[Transcription Results];
        J -- Aggregates --> K[Result Aggregation & Stabilization];
        K -- Emits --> L[Telemetry];
    end

    subgraph Prismatic Platform Services
        L -- Monitored By --> M[Prismatic Core (Utilities)];
        K -- Consumed By --> N[Prismatic 3NL (NLP)];
        K -- Exposed Via --> O[Prismatic API (/api)];
        K -- Displayed In --> P[Prismatic Web (Voice UI)];
        K -- Evaluated By --> Q[Prismatic AI Alignment Core];
        K -- Audited By --> R[App AI Safety];
        K -- Used By --> S[Prismatic Agents];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Real-time STT Processing**: Low-latency transcription of audio streams for interactive voice applications.
-   **Hybrid Multi-Provider Routing**: Dynamic selection and intelligent routing of audio to primary (Deepgram), secondary (AssemblyAI), and local (WhisperLocal) STT providers for optimal performance and resilience.
-   **Rustler NIF-Accelerated Audio Ingest**: Utilizes Native Implemented Functions (NIFs) written in Rust for high-performance audio processing, including buffering, sampling rate conversion, and feature extraction.
-   **Voice Activity Detection (VAD)**: Intelligent algorithms to detect speech segments in an audio stream, optimizing processing by only transcribing active speech.
-   **Automated Failover**: Robust mechanisms for automatically switching between STT providers in case of latency spikes, errors, or service outages.
-   **Telemetry & SLOs**: Comprehensive telemetry integration for monitoring latency, accuracy, and reliability, with enforced Service Level Objectives (SLOs) (e.g., P50 latency ≤ 150ms).
-   **Multi-Language Support**: Support for a wide range of languages, including specialized Czech language transcription.

---

## 3. Platform Integration & Usage

`prismatic_audio` is a foundational component for enabling multi-modal AI interactions, providing the platform with robust capabilities for processing and understanding spoken language.

-   **[Prismatic API (`/api`)]**: Real-time STT services, including raw transcription and processed audio insights, are exposed via the `prismatic_api`, enabling voice integration in various applications and external services.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on speech processing, multi-modal AI, and advanced voice user interface design, with practical exercises using `prismatic_audio`.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to integrate voice commands into AI agents, develop custom audio processing pipelines, and test STT accuracy for domain-specific vocabulary.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for benchmarking STT provider latency and accuracy under various acoustic conditions, testing VAD performance, and validating failover mechanisms for hybrid routing.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_audio` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize `prismatic_audio` to understand voice commands, transcribe spoken input for analysis, and enable voice-based interaction with human users.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: The transcribed text from `prismatic_audio` serves as a primary input for `prismatic_3nl`'s natural language understanding and processing, enabling full semantic interpretation of spoken language.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface (e.g., voice test interface) provides UI components for real-time audio visualization, microphone input, and displaying live transcription results from `prismatic_audio`.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that the processing of voice data adheres to ethical guidelines and human values, monitoring for potential biases in transcription or misinterpretations of spoken intent.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors transcribed voice commands for safety-critical instructions or anomalous patterns, triggering alerts or interventions if potential risks are detected.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides audit trails for all voice interactions and transcription events, ensuring accountability and traceability in multi-modal AI systems.

### 3.1 Quick Start

#### Configuration

Set environment variables for cloud providers:

```bash
# Deepgram (primary provider)
export DEEPGRAM_API_KEY="your_deepgram_api_key"

# AssemblyAI (secondary provider)
export ASSEMBLYAI_API_KEY="your_assemblyai_api_key"
```text

#### Running Tests

```bash
cd apps/prismatic_audio
mix test
```text

#### Running Tests with External API Keys

Tests that require API keys are tagged with `@moduletag :external_api`.

```bash
export DEEPGRAM_API_KEY="..."
export ASSEMBLYAI_API_KEY="..."
mix test --include external_api
```elixir

---

## 4. Key Modules

-   `PrismaticAudio.STTBehavior`: Defines the standard interface for all Speech-to-Text providers.
-   `PrismaticAudio.Router`: Implements the hybrid multi-provider routing logic, including failover.
-   `PrismaticAudio.Pipeline`: Orchestrates the audio ingest and processing steps, including VAD and NIF calls.
-   `PrismaticAudio.NIFs`: Elixir interface to high-performance Rust code for audio signal processing.
-   `PrismaticAudio.Provider.{Deepgram, AssemblyAI, WhisperLocal}`: Concrete implementations of the `STTBehavior` for each provider.
-   `PrismaticAudio.Telemetry`: Integrates with the platform's telemetry system for metrics and SLO monitoring.

---

## 5. Development Status & Future Phases

-   ✅ Phase 1: Foundation (OTP application, supervision, health checks, telemetry, test suite)
-   ✅ Phase 2: Architecture (STT Behavior & Router)
-   ✅ Phase 3: Rustler NIF Scaffold (Basic integration)
-   ✅ Phase 4: STT Behavior & Router (Implemented)
-   ✅ Phase 5: Audio Ingest Pipeline (Implemented)
-   ✅ Phase 7: Cloud Providers (Deepgram, AssemblyAI) (Implemented)
-   ✅ Phase 10: Audio Visualization (UI integration with `prismatic_web`)
-   ⬜ Phase 6: VAD & Normalization (Planned)
-   ⬜ Phase 8: Local Whisper (Planned)
-   ⬜ Phase 9, 11-12: UI, Analysis, Testing (Future Work)

---

## 6. Rust NIF Setup

### Prerequisites
-   Rust toolchain (1.70+): `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh`
-   Cargo installed and in PATH

### Building
```bash
cd apps/prismatic_audio
mix deps.get    # Downloads Rustler
mix compile     # Compiles Rust NIF automatically
```text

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
-   Ensure Rust toolchain is installed: `rustc --version`
-   Check compiler output in `native/prismatic_audio_native/target/`
-   Verify `.so` file exists: `ls priv/native/`

**Compilation errors:**
-   Clean build: `mix clean && mix compile`
-   Update Rustler: `mix deps.update rustler`

---

## 7. SLOs

-   **Latency**: P50 ≤ 150ms (cloud), P95 ≤ 600ms (real-time processing target).
-   **Reliability**: Fatal error rate < 0.1% (per 1,000 requests).
-   **Test Coverage**: ≥ 85% (enforced via CI/CD).

---

## 8. References

-   [Speech-to-Text (STT) Architectures - Google AI Blog](https://ai.googleblog.com/2021/04/the-latest-in-speech-recognition.html) (placeholder, link may vary)
-   [Voice Activity Detection - Wikipedia](https://en.wikipedia.org/wiki/Voice_activity_detection)
-   [Rustler: Safe Rust Bridge for Erlang NIFs](https://github.com/rusterlium/rustler)
-   [Multi-modal AI - NVIDIA Technical Blog](https://developer.nvidia.com/blog/what-is-multimodal-ai/) (placeholder, link may vary)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticAudio`
- `PrismaticAudio.Application`
- `PrismaticAudio.Native`
- `PrismaticAudio.STT.Behaviour`
- `PrismaticAudio.STT.CircuitBreaker`
- `PrismaticAudio.STT.Providers.AssemblyAI`
- `PrismaticAudio.STT.Providers.Deepgram`
- `PrismaticAudio.STT.Providers.WhisperLocal`
- `PrismaticAudio.STT.Router`
- `PrismaticAudio.Session`
- `PrismaticAudio.Telemetry`
<!-- /RDME:MODULE-INDEX -->
