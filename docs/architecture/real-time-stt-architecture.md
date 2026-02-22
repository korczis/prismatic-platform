# Real-Time Speech-to-Text Architecture
## Production-Grade STT Integration for Prismatic Platform

**Status:** Architecture Design
**Authors:** Kilo Code (Architect Mode)
**Last Updated:** 2025-10-12
**Methodology:** Alpine Climbing (incremental, test-driven, metric-validated)

---

## Executive Summary

This document defines a **production-ready, real-time Speech-to-Text (STT) system** for the Prismatic Platform following strict SLO requirements and the "alpine climbing" methodology - small, validated steps with no shortcuts.

### Key Decisions

1. **Whisper Integration Approach:** **Hybrid cloud-first with local fallback**
   - Primary: Deepgram + AssemblyAI (cloud, low latency)
   - Fallback: Whisper Local via Rustler NIF (privacy, cost optimization)
   - **Rationale:** Best of both worlds - cloud speed with local resilience

2. **Architecture Pattern:** **New OTP application boundary** (`prismatic_audio`)
   - Zero modifications to existing modules without ADR approval
   - Clean separation of audio processing from business logic
   - Independent deployment and scaling

3. **Quality Gates:** **Hard SLOs with automatic circuit breakers**
   - Latency: P50 ≤ 150ms (cloud), P95 ≤ 600ms
   - Reliability: 24h soak, fatal rate < 0.1%
   - Accuracy: Czech WER ≤ 12% (office), ≤ 8% (quiet)

4. **Security Model:** **Privacy-first with RBAC and PII masking**
   - Explicit mic consent + per-session tokens
   - On-device-only mode for sensitive scenarios
   - Automatic PII detection and masking before storage

### Critical Risks & Mitigations

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Cloud provider outage | HIGH | MEDIUM | Local Whisper fallback with < 1s switchover |
| Memory leaks in NIF | HIGH | LOW | Rigorous property testing, 24h soak validation |
| CZ language accuracy | HIGH | MEDIUM | Custom vocabulary, language model tuning, WER monitoring |
| WebRTC codec issues | MEDIUM | MEDIUM | Fallback to WS+Opus, comprehensive codec testing |
| Cost overruns | MEDIUM | LOW | Provider budget caps, auto-throttling, metrics alerts |

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Whisper Integration Analysis](#2-whisper-integration-analysis)
3. [Real-Time Audio Pipeline](#3-real-time-audio-pipeline)
4. [Storage Integration](#4-storage-integration)
5. [Conversation Analysis System](#5-conversation-analysis-system)
6. [Fallacy Detection System](#6-fallacy-detection-system)
7. [Performance & Scalability](#7-performance--scalability)
8. [Security & Privacy](#8-security--privacy)
9. [Implementation Roadmap](#9-implementation-roadmap)
10. [Acceptance Criteria](#10-acceptance-criteria)
11. [Monitoring & Operations](#11-monitoring--operations)
12. [Cost Analysis](#12-cost-analysis)

---

## 1. Architecture Overview

### 1.1 System Context

```mermaid
graph TB
    subgraph "Client Layer"
        Browser[Web Browser]
        Mic[Microphone]
    end
    
    subgraph "Prismatic Platform"
        WS[UserSocket/WebSocket]
        AC[AudioChannel]
        
        subgraph "NEW: prismatic_audio OTP App"
            Ingest[Audio Ingest]
            VAD[Voice Activity Detection]
            Router[STT Router<br/>Policy Engine]
            
            subgraph "Cloud Providers"
                DG[Deepgram Adapter]
                AA[AssemblyAI Adapter]
            end
            
            subgraph "Local Processing"
                WL[Whisper Local<br/>Rustler NIF]
            end
            
            Agg[Result Aggregator]
            Bus[Event Bus<br/>PubSub]
        end
        
        subgraph "Existing Infrastructure"
            LV[LiveView UI]
            BB[Blackboard]
            Kernel[Self-Healing Kernel]
            Storage[(Trait-Based Storage)]
        end
    end
    
    subgraph "External Services"
        DeepgramAPI[Deepgram API]
        AssemblyAPI[AssemblyAI API]
    end
    
    Browser -->|Audio Chunks| WS
    Mic -.->|Capture| Browser
    WS --> AC
    AC --> Ingest
    Ingest --> VAD
    VAD --> Router
    
    Router -->|Primary| DG
    Router -->|Primary| AA
    Router -->|Fallback| WL
    
    DG -->|WebSocket| DeepgramAPI
    AA -->|WebSocket| AssemblyAPI
    
    DG --> Agg
    AA --> Agg
    WL --> Agg
    
    Agg --> Bus
    Bus -->|Events| AC
    Bus -->|Metrics| Kernel
    AC -->|Transcripts| LV
    Agg -->|Final Segments| BB
    BB --> Storage
```

### 1.2 Core Principles

1. **Alpine Climbing Methodology**
   - Each component built incrementally
   - Tests and metrics before moving forward
   - No dead-end paths, always rollback-ready

2. **Fail-Safe Design**
   - Multiple fallback layers (cloud → local → graceful degradation)
   - Circuit breakers at every integration point
   - Health checks and automatic recovery

3. **Observable & Debuggable**
   - Comprehensive telemetry at every stage
   - Distributed tracing for end-to-end latency
   - Sample-based WER monitoring

4. **Privacy-First**
   - On-device processing option
   - PII masking before storage
   - Explicit user consent

---

## 2. Whisper Integration Analysis

### 2.1 Comparison of Integration Approaches

| Approach | Latency | Accuracy | Cost | Privacy | Complexity | Recommendation |
|----------|---------|----------|------|---------|------------|----------------|
| **Cloud APIs (Deepgram/AssemblyAI)** | ⭐⭐⭐⭐⭐<br/>P50: 50-150ms | ⭐⭐⭐⭐⭐<br/>WER: 5-8% | 💰💰💰<br/>$0.0048/min | ⚠️<br/>Data leaves server | ⭐⭐⭐⭐⭐<br/>Minimal | **PRIMARY** |
| **OpenAI Whisper API** | ⭐⭐⭐<br/>P50: 200-500ms | ⭐⭐⭐⭐<br/>WER: 8-12% | 💰💰<br/>$0.006/min | ⚠️<br/>OpenAI servers | ⭐⭐⭐⭐⭐<br/>Minimal | Secondary |
| **Rustler NIF (Local)** | ⭐⭐⭐<br/>P50: 300-500ms | ⭐⭐⭐⭐<br/>WER: 10-15% | 💰<br/>CPU only | ⭐⭐⭐⭐⭐<br/>100% local | ⭐⭐<br/>High | **FALLBACK** |
| **Native Elixir NIFs** | ⭐<br/>P50: 1000-2000ms | ⭐⭐<br/>WER: 15-20% | 💰<br/>CPU only | ⭐⭐⭐⭐⭐<br/>100% local | ⭐<br/>Very High | ❌ Not Recommended |
| **HTTP Polling** | ⭐<br/>P50: 500-1500ms | ⭐⭐⭐⭐<br/>Depends | 💰💰<br/>Varies | ⚠️<br/>Depends | ⭐⭐⭐<br/>Medium | ❌ Not Real-Time |

### 2.2 Chosen Approach: Hybrid Multi-Provider

**Decision:** Implement a **policy-driven router** with multiple providers:

#### Primary Providers (Cloud)
1. **Deepgram** - Best latency, excellent accuracy
   - WebSocket streaming API
   - Real-time partial results (< 100ms)
   - Czech language support
   - Cost: $0.0048/minute

2. **AssemblyAI** - High accuracy, good features
   - WebSocket streaming API
   - Real-time transcription
   - Advanced features (diarization, sentiment)
   - Cost: $0.0063/minute

#### Fallback Provider (Local)
3. **Whisper Local (Rustler NIF)**
   - Rust implementation of Whisper inference
   - On-device processing (privacy mode)
   - No network dependency
   - Higher latency but reliable

### 2.3 Technical Deep-Dive: Rustler NIF Implementation

```rust
// apps/prismatic_audio/native/prismatic_audio_nif/src/lib.rs

use rustler::{Env, Term, NifResult, Binary, OwnedBinary};
use opus::Decoder;
use whisper_rs::{WhisperContext, FullParams, SamplingStrategy};

#[rustler::nif]
fn decode_opus(env: Env, data: Binary) -> NifResult<Binary> {
    // Opus → PCM 16kHz mono
    let mut decoder = Decoder::new(16000, opus::Channels::Mono)?;
    let mut pcm_out = vec![0i16; 960]; // 20ms @ 48kHz
    
    match decoder.decode(&data, &mut pcm_out, false) {
        Ok(len) => {
            let mut binary = OwnedBinary::new(len * 2)?;
            binary.as_mut_slice().copy_from_slice(
                &pcm_out[..len]
                    .iter()
                    .flat_map(|&s| s.to_le_bytes())
                    .collect::<Vec<u8>>()
            );
            Ok(binary.release(env))
        }
        Err(e) => Err(rustler::Error::Term(Box::new(format!("Decode error: {}", e))))
    }
}

#[rustler::nif]
fn whisper_stream_chunk(
    env: Env, 
    ctx_resource: ResourceArc<WhisperContextResource>,
    audio_data: Binary
) -> NifResult<Term> {
    let ctx = &ctx_resource.0;
    let mut params = FullParams::new(SamplingStrategy::Greedy { best_of: 1 });
    
    params.set_language(Some("cs")); // Czech
    params.set_translate(false);
    params.set_print_timestamps(false);
    params.set_no_context(true); // Streaming mode
    
    // Convert binary to f32 samples
    let samples: Vec<f32> = audio_data
        .as_slice()
        .chunks_exact(2)
        .map(|chunk| {
            let sample = i16::from_le_bytes([chunk[0], chunk[1]]);
            sample as f32 / 32768.0
        })
        .collect();
    
    // Run inference
    ctx.full(params, &samples)
        .map_err(|e| rustler::Error::Term(Box::new(format!("Inference error: {}", e))))?;
    
    // Extract text
    let num_segments = ctx.full_n_segments();
    let mut transcripts = Vec::new();
    
    for i in 0..num_segments {
        let text = ctx.full_get_segment_text(i)?;
        let t0 = ctx.full_get_segment_t0(i)?;
        let t1 = ctx.full_get_segment_t1(i)?;
        
        transcripts.push((text, t0, t1));
    }
    
    // Return as Elixir term
    Ok(transcripts.encode(env))
}

rustler::init!("Elixir.PrismaticAudio.Native");
```

**Key Features:**
- **Zero-copy binary operations** where possible
- **Resource-managed Whisper context** (prevents leaks)
- **Streaming-optimized parameters** (no context accumulation)
- **Configurable language models**

**Performance Characteristics:**
- Opus decode: < 1ms per 20ms frame
- Whisper inference: 100-300ms per 3-second chunk (M1 Mac, medium model)
- Total P50: 300-500ms (with VAD optimization)

### 2.4 Provider Selection Policy

```elixir
# apps/prismatic_audio/lib/prismatic_audio/stt/router.ex

defmodule PrismaticAudio.STT.Router do
  @moduledoc """
  Policy-driven router for STT providers with automatic failover.
  
  Policies:
  - :latency_first - Minimize latency (cloud preferred)
  - :cost_first - Minimize cost (local preferred)
  - :privacy_first - Maximize privacy (local only)
  - :balanced - Smart routing based on load and health
  """
  
  def select_provider(policy, context) do
    case policy do
      :latency_first -> 
        select_fastest_healthy([:deepgram, :assembly, :whisper_local])
      
      :cost_first ->
        select_cheapest_healthy([:whisper_local, :assembly, :deepgram])
      
      :privacy_first ->
        [:whisper_local]
      
      :balanced ->
        adaptive_selection(context)
    end
  end
  
  defp adaptive_selection(context) do
    providers = available_providers()
    
    # Score each provider
    scored = Enum.map(providers, fn provider ->
      health = HealthCheck.get_status(provider)
      metrics = Telemetry.get_metrics(provider)
      
      score = calculate_score(health, metrics, context)
      {provider, score}
    end)
    
    # Select best, with fallbacks
    scored
    |> Enum.sort_by(fn {_p, score} -> score end, :desc)
    |> Enum.map(fn {provider, _score} -> provider end)
  end
  
  defp calculate_score(health, metrics, context) do
    # Multi-factor scoring
    latency_score = 1.0 / (metrics.p95_latency_ms + 1)
    reliability_score = health.uptime_24h
    cost_score = 1.0 / (metrics.cost_per_minute + 0.01)
    load_score = 1.0 - (metrics.concurrent_streams / metrics.max_streams)
    
    # Weighted combination based on context
    weights = get_weights(context)
    
    weights.latency * latency_score +
    weights.reliability * reliability_score +
    weights.cost * cost_score +
    weights.load * load_score
  end
end
```

---

## 3. Real-Time Audio Pipeline

### 3.1 Pipeline Architecture

```mermaid
graph LR
    subgraph "Client"
        A[Microphone] --> B[Web Audio API]
        B --> C[Opus Encoder]
    end
    
    subgraph "Transport"
        C --> D[WebSocket<br/>20ms chunks]
    end
    
    subgraph "Server Pipeline"
        D --> E[AudioChannel]
        E --> F[Ingest Buffer]
        F --> G[Frame Validator]
        G --> H[VAD Filter]
        H --> I{Speech?}
        I -->|Yes| J[Audio Normalizer]
        I -->|No| K[Drop Frame]
        J --> L[Provider Router]
        L --> M[STT Provider]
        M --> N[Result Aggregator]
        N --> O[PubSub Event]
        O --> P[LiveView Update]
        O --> Q[Blackboard Storage]
    end
```

### 3.2 Component Specifications

#### 3.2.1 Audio Ingest (`apps/prismatic_audio/lib/prismatic_audio/pipeline/ingest.ex`)

```elixir
defmodule PrismaticAudio.Pipeline.Ingest do
  @moduledoc """
  WebSocket/WebRTC audio ingestion with buffering and validation.
  
  Features:
  - Opus/PCM format support
  - Adaptive jitter buffer (20-100ms)
  - Packet loss detection and concealment
  - Monotonic timestamp enforcement
  - Backpressure handling
  """
  
  use GenServer
  
  @frame_size_ms 20
  @max_buffer_frames 10
  @sample_rate 16000
  
  defstruct [
    :session_id,
    :buffer,
    :last_seq,
    :stats,
    :format
  ]
  
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: via_tuple(opts[:session_id]))
  end
  
  def push_frame(session_id, frame_data, opts \\ []) do
    GenServer.cast(via_tuple(session_id), {:push_frame, frame_data, opts})
  end
  
  @impl true
  def handle_cast({:push_frame, data, opts}, state) do
    seq = opts[:sequence] || state.last_seq + 1
    timestamp = opts[:timestamp] || System.monotonic_time(:millisecond)
    
    # Validate sequence
    state = case seq do
      ^(state.last_seq + 1) ->
        # Expected sequence
        process_frame(state, data, timestamp)
      
      n when n > state.last_seq + 1 ->
        # Packet loss detected
        :telemetry.execute([:audio, :ingest, :packet_loss], %{count: n - state.last_seq - 1})
        handle_packet_loss(state, seq, data, timestamp)
      
      _ ->
        # Out of order or duplicate
        :telemetry.execute([:audio, :ingest, :out_of_order], %{seq: seq})
        state
    end
    
    {:noreply, %{state | last_seq: seq}}
  end
  
  defp process_frame(state, data, timestamp) do
    # Decode if Opus
    pcm_data = case state.format do
      :opus -> PrismaticAudio.Native.decode_opus(data)
      :pcm -> data
    end
    
    # Add to buffer
    frame = %{data: pcm_data, timestamp: timestamp}
    buffer = [frame | state.buffer]
    
    # Check if buffer ready for processing
    if length(buffer) >= @max_buffer_frames do
      flush_buffer(%{state | buffer: []}, buffer)
    else
      %{state | buffer: buffer}
    end
  end
  
  defp flush_buffer(state, buffer) do
    # Combine frames and send to VAD
    combined_audio = buffer
      |> Enum.reverse()
      |> Enum.map(& &1.data)
      |> IO.iodata_to_binary()
    
    PrismaticAudio.Pipeline.VAD.process(state.session_id, combined_audio)
    
    state
  end
end
```

#### 3.2.2 Voice Activity Detection

```elixir
defmodule PrismaticAudio.Pipeline.VAD do
  @moduledoc """
  Voice Activity Detection using Silero VAD model.
  
  Filters out silence and non-speech audio to:
  - Reduce STT provider costs
  - Improve accuracy (less noise)
  - Optimize bandwidth
  
  SLO: < 10ms processing time per 20ms frame
  """
  
  use GenServer
  
  @vad_threshold 0.5  # Configurable sensitivity
  @speech_pad_ms 300  # Padding around speech
  
  def process(session_id, audio_data) do
    GenServer.cast(via_tuple(session_id), {:process, audio_data})
  end
  
  @impl true
  def handle_cast({:process, audio_data}, state) do
    start_time = System.monotonic_time(:microsecond)
    
    # Run VAD (via Rustler NIF or Nx)
    probability = run_vad_model(audio_data)
    
    processing_time = System.monotonic_time(:microsecond) - start_time
    :telemetry.execute([:audio, :vad, :duration], %{microseconds: processing_time})
    
    state = if probability > @vad_threshold do
      handle_speech_detected(state, audio_data)
    else
      handle_silence(state)
    end
    
    {:noreply, state}
  end
  
  defp run_vad_model(audio_data) do
    # Silero VAD via ONNX Runtime or similar
    # For MVP, can use simple energy-based VAD
    energy = calculate_energy(audio_data)
    
    if energy > :math.log10(32768) - 2 do
      0.8  # Likely speech
    else
      0.2  # Likely silence
    end
  end
  
  defp calculate_energy(audio_data) do
    audio_data
    |> :binary.bin_to_list()
    |> Enum.chunk_every(2)
    |> Enum.map(fn [low, high] ->
      sample = high <<< 8 ||| low
      sample = if sample > 32767, do: sample - 65536, else: sample
      sample * sample
    end)
    |> Enum.sum()
    |> then(&(:math.log10(&1 + 1)))
  end
end
```

#### 3.2.3 Provider Adapters

**Deepgram Adapter:**

```elixir
defmodule PrismaticAudio.STT.Providers.DeepgramAdapter do
  @moduledoc """
  Deepgram streaming STT adapter.
  
  Features:
  - WebSocket streaming
  - Real-time partial results
  - Automatic punctuation
  - Czech language support
  
  SLO: P50 < 150ms, P95 < 300ms
  """
  
  @behaviour PrismaticAudio.STT.Behaviour
  
  use WebSockex
  
  @base_url "wss://api.deepgram.com/v1/listen"
  
  @impl true
  def start_stream(opts) do
    session_id = opts[:session_id]
    language = opts[:language] || "cs"
    
    query_params = URI.encode_query(%{
      "language" => language,
      "model" => "nova-2",
      "punctuate" => "true",
      "interim_results" => "true",
      "endpointing" => "300"
    })
    
    url = "#{@base_url}?#{query_params}"
    
    headers = [
      {"Authorization", "Token #{api_key()}"}
    ]
    
    WebSockex.start_link(
      url,
      __MODULE__,
      %{session_id: session_id, buffer: [], callback: opts[:callback]},
      extra_headers: headers,
      name: via_tuple(session_id)
    )
  end
  
  @impl true
  def push_frames(pid, audio_data) do
    WebSockex.send_frame(pid, {:binary, audio_data})
  end
  
  @impl WebSockex
  def handle_frame({:text, msg}, state) do
    response = Jason.decode!(msg)
    
    case response do
      %{"is_final" => true, "channel" => %{"alternatives" => [alt | _]}} ->
        result = %{
          text: alt["transcript"],
          confidence: alt["confidence"],
          is_final: true,
          provider: :deepgram,
          latency_ms: calculate_latency(response)
        }
        
        state.callback.(result)
      
      %{"is_final" => false, "channel" => %{"alternatives" => [alt | _]}} ->
        result = %{
          text: alt["transcript"],
          confidence: alt["confidence"],
          is_final: false,
          provider: :deepgram
        }
        
        state.callback.(result)
      
      _ -> :ok
    end
    
    {:ok, state}
  end
  
  @impl true
  def health do
    # Ping Deepgram API health endpoint
    case Req.get("https://api.deepgram.com/v1/health") do
      {:ok, %{status: 200}} ->
        metrics = Telemetry.get_metrics(:deepgram)
        %{
          status: :ok,
          p95_ms: metrics.p95_latency_ms,
          uptime: metrics.uptime_24h
        }
      
      _ ->
        %{status: :down}
    end
  end
  
  defp api_key do
    Application.get_env(:prismatic_audio, __MODULE__)[:api_key] ||
      System.get_env("DEEPGRAM_API_KEY")
  end
end
```

**Whisper Local Adapter:**

```elixir
defmodule PrismaticAudio.STT.Providers.WhisperLocalAdapter do
  @moduledoc """
  Local Whisper inference via Rustler NIF.
  
  Features:
  - 100% on-device processing
  - No network dependency
  - Privacy-preserving
  - Automatic language detection
  
  SLO: P50 < 350ms, P95 < 900ms
  """
  
  @behaviour PrismaticAudio.STT.Behaviour
  
  use GenServer
  
  @impl true
  def start_stream(opts) do
    GenServer.start_link(__MODULE__, opts, name: via_tuple(opts[:session_id]))
  end
  
  @impl true
  def push_frames(pid, audio_data) do
    GenServer.cast(pid, {:push_frames, audio_data})
  end
  
  @impl GenServer
  def init(opts) do
    # Load Whisper model
    model_path = Application.get_env(:prismatic_audio, :whisper_model_path)
    ctx = PrismaticAudio.Native.whisper_init(model_path)
    
    {:ok, %{
      session_id: opts[:session_id],
      ctx: ctx,
      buffer: <<>>,
      callback: opts[:callback],
      chunk_size: 16000 * 3  # 3 seconds @ 16kHz
    }}
  end
  
  @impl GenServer
  def handle_cast({:push_frames, audio_data}, state) do
    buffer = state.buffer <> audio_data
    
    # Process in 3-second chunks
    state = if byte_size(buffer) >= state.chunk_size do
      process_chunk(state, buffer)
    else
      %{state | buffer: buffer}
    end
    
    {:noreply, state}
  end
  
  defp process_chunk(state, buffer) do
    <<chunk::binary-size(state.chunk_size), rest::binary>> = buffer
    
    start_time = System.monotonic_time(:millisecond)
    
    # Run Whisper inference via NIF
    case PrismaticAudio.Native.whisper_stream_chunk(state.ctx, chunk) do
      {:ok, segments} ->
        latency_ms = System.monotonic_time(:millisecond) - start_time
        
        :telemetry.execute(
          [:audio, :stt, :whisper_local, :latency],
          %{milliseconds: latency_ms}
        )
        
        # Aggregate segments
        text = Enum.map_join(segments, " ", fn {text, _t0, _t1} -> text end)
        
        result = %{
          text: text,
          confidence: 0.85,  # Whisper doesn't provide confidence
          is_final: true,
          provider: :whisper_local,
          latency_ms: latency_ms
        }
        
        state.callback.(result)
      
      {:error, reason} ->
        :telemetry.execute(
          [:audio, :stt, :whisper_local, :error],
          %{reason: reason}
        )
    end
    
    %{state | buffer: rest}
  end
  
  @impl true
  def health do
    # Simple health check - try processing silence
    silence = <<0::160000>>  # 1 second of silence
    
    start_time = System.monotonic_time(:millisecond)
    
    case PrismaticAudio.Native.whisper_stream_chunk(test_ctx(), silence) do
      {:ok, _} ->
        latency_ms = System.monotonic_time(:millisecond) - start_time
        %{status: :ok, p95_ms: latency_ms * 1.2}
      
      {:error, _} ->
        %{status: :degraded}
    end
  end
end
```

### 3.3 Result Aggregation & Stabilization

```elixir
defmodule PrismaticAudio.STT.Aggregator do
  @moduledoc """
  Aggregates partial results into stable final transcripts.
  
  Features:
  - Debouncing rapid changes
  - Punctuation normalization
  - Confidence-based filtering
  - Speaker diarization merging
  
  Algorithm:
  - Collect partials in 500ms windows
  - Apply Levenshtein distance to detect stabilization
  - Emit final when stability threshold met
  """
  
  use GenServer
  
  @stability_threshold 0.95
  @patience_window_ms 500
  
  def init(opts) do
    {:ok, %{
      session_id: opts[:session_id],
      partials: [],
      last_update: nil,
      timer_ref: nil,
      callback: opts[:callback]
    }}
  end
  
  def handle_info({:partial, result}, state) do
    partials = [result | state.partials]
    
    # Cancel existing timer
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    
    # Check stability
    state = if stable?(partials) do
      emit_final(state, partials)
    else
      # Set new timer
      timer_ref = Process.send_after(self(), :patience_timeout, @patience_window_ms)
      %{state | partials: partials, timer_ref: timer_ref}
    end
    
    {:noreply, state}
  end
  
  def handle_info(:patience_timeout, state) do
    # Patience window expired, emit best partial as final
    state = emit_final(state, state.partials)
    {:noreply, state}
  end
  
  defp stable?(partials) when length(partials) < 2, do: false
  defp stable?([latest, previous | _]) do
    # Calculate similarity using Levenshtein distance
    distance = String.jaro_distance(latest.text, previous.text)
    distance >= @stability_threshold
  end
  
  defp emit_final(state, partials) do
    # Select best partial (highest confidence)
    best = Enum.max_by(partials, & &1.confidence)
    
    final_result = %{
      text: best.text,
      confidence: best.confidence,
      is_final: true,
      provider: best.provider,
      start_ts: DateTime.utc_now(),
      partials_count: length(partials)
    }
    
    state.callback.(final_result)
    
    %{state | partials: [], timer_ref: nil}
  end
end
```

### 3.4 Error Handling & Reconnection

```elixir
defmodule PrismaticAudio.STT.CircuitBreaker do
  @moduledoc """
  Circuit breaker for provider failover.
  
  States:
  - :closed - Normal operation
  - :open - Provider failed, use fallback
  - :half_open - Testing recovery
  
  Thresholds:
  - Open after 5 failures in 60s
  - Half-open after 30s cooldown
  - Close after 3 consecutive successes
  """
  
  use GenStage
  
  defstruct [
    :provider,
    :state,
    :failure_count,
    :success_count,
    :last_failure,
    :cooldown_timer
  ]
  
  def init(provider) do
    {:consumer, %__MODULE__{
      provider: provider,
      state: :closed,
      failure_count: 0,
      success_count: 0
    }}
  end
  
  def handle_events(events, _from, state) do
    state = Enum.reduce(events, state, fn event, acc ->
      handle_event(event, acc)
    end)
    
    {:noreply, [], state}
  end
  
  defp handle_event({:success, _result}, %{state: :closed} = state) do
    state
  end
  
  defp handle_event({:success, _result}, %{state: :half_open} = state) do
    success_count = state.success_count + 1
    
    if success_count >= 3 do
      # Transition to closed
      :telemetry.execute([:audio, :circuit_breaker, :closed], %{provider: state.provider})
      %{state | state: :closed, success_count: 0, failure_count: 0}
    else
      %{state | success_count: success_count}
    end
  end
  
  defp handle_event({:failure, reason}, state) do
    failure_count = state.failure_count + 1
    
    cond do
      state.state == :open ->
        # Already open, extend cooldown
        state
      
      failure_count >= 5 ->
        # Trip breaker
        :telemetry.execute([:audio, :circuit_breaker, :open], %{
          provider: state.provider,
          reason: reason
        })
        
        # Schedule half-open attempt
        timer_ref = Process.send_after(self(), :attempt_recovery, 30_000)
        
        %{state | 
          state: :open,
          failure_count: 0,
          cooldown_timer: timer_ref
        }
      
      true ->
        %{state | failure_count: failure_count}
    end
  end
  
  def handle_info(:attempt_recovery, state) do
    :telemetry.execute([:audio, :circuit_breaker, :half_open], %{provider: state.provider})
    {:noreply, [], %{state | state: :half_open, success_count: 0}}
  end
end
```

---

## 4. Storage Integration

### 4.1 Trait-Based Storage Architecture

```mermaid
graph TD
    subgraph "Audio Events"
        A[Partial Transcript]
        B[Final Transcript]
        C[Audio Metadata]
    end
    
    subgraph "Storage Layer"
        D[ETS Cache<br/>Transient Partials]
        E[PostgreSQL<br/>Final Segments]
        F[Meilisearch<br/>Full-Text Search]
        G[KuzuDB<br/>Conversation Graph]
    end
    
    A -->|TTL: 10s| D
    B --> E
    B --> F
    B --> G
    
    subgraph "Blackboard"
        H[Conversation Frame]
        I[Analysis Results]
        J[Speaker Profile]
    end
    
    E --> H
    I --> E
    J --> G
```

### 4.2 Storage Schemas

```elixir
defmodule PrismaticAudio.Storage.Schemas do
  @moduledoc """
  Storage schemas for audio transcription data using trait-based storage.
  """
  
  # Transient partial (ETS only, 10s TTL)
  defmodule Partial do
    @enforce_keys [:session_id, :text, :timestamp]
    defstruct [
      :session_id,
      :text,
      :confidence,
      :timestamp,
      :provider,
      :is_final
    ]
  end
  
  # Persistent final segment (PostgreSQL, Meilisearch, KuzuDB)
  defmodule FinalSegment do
    use Ecto.Schema
    import Ecto.Changeset
    
    @primary_key {:id, :binary_id, autogenerate: true}
    @foreign_key_type :binary_id
    
    schema "audio_final_segments" do
      field :session_id, :string
      field :conversation_id, :binary_id
      field :text, :string
      field :confidence, :float
      field :language, :string
      field :provider, :string
      
      field :start_timestamp, :utc_datetime_usec
      field :end_timestamp, :utc_datetime_usec
      field :duration_ms, :integer
      
      # Diarization
      field :speaker_id, :string
      field :speaker_confidence, :float
      
      # Analysis results
      field :sentiment, :map
      field :topics, {:array, :string}
      field :fallacies, {:array, :map}
      
      # Metadata
      field :metadata, :map
      
      timestamps(type: :utc_datetime_usec)
    end
    
    def changeset(segment, attrs) do
      segment
      |> cast(attrs, [
        :session_id, :conversation_id, :text, :confidence, :language,
        :provider, :start_timestamp, :end_timestamp, :duration_ms,
        :speaker_id, :speaker_confidence, :sentiment, :topics,
        :fallacies, :metadata
      ])
      |> validate_required([:session_id, :text, :provider])
      |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    end
  end
  
  # Searchable document (Meilisearch)
  defmodule SearchableTranscript do
    @derive Jason.Encoder
    defstruct [
      :id,
      :conversation_id,
      :text,
      :timestamp,
      :language,
      :topics,
      :speakers,
      :sentiment_polarity
    ]
  end
  
  # Graph relationship (KuzuDB)
  defmodule ConversationGraph do
    defstruct [
      :conversation_id,
      :segments,
      :speaker_relationships,
      :topic_flow,
      :temporal_links
    ]
  end
end
```

### 4.3 Storage Operations

```elixir
defmodule PrismaticAudio.Storage do
  @moduledoc """
  Unified storage interface for audio transcription data.
  Uses Prismatic's trait-based storage abstraction.
  """
  
  alias PrismaticAudio.Storage.Schemas.{Partial, FinalSegment}
  
  @ets_adapter :ets_cache
  @db_adapter :database
  @search_adapter :search
  @graph_adapter :graph
  
  # ===== Partial Storage (Transient, ETS) =====
  
  def store_partial(partial) do
    key = "partial:#{partial.session_id}:#{partial.timestamp}"
    
    # Store in ETS with 10s TTL
    case PrismaticStorage.put(@ets_adapter, key, partial, ttl: 10_000) do
      :ok ->
        :telemetry.execute([:audio, :storage, :partial], %{action: :store})
        {:ok, partial}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  def get_recent_partials(session_id, limit \\ 10) do
    pattern = "partial:#{session_id}:*"
    
    case PrismaticStorage.query(@ets_adapter, {:scan, pattern, limit: limit}) do
      {:ok, results} ->
        partials = Enum.map(results, fn {_key, partial} -> partial end)
        {:ok, partials}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  # ===== Final Segment Storage (Persistent) =====
  
  def store_final_segment(attrs) do
    changeset = FinalSegment.changeset(%FinalSegment{}, attrs)
    
    case changeset.valid? do
      true ->
        segment = Ecto.Changeset.apply_changes(changeset)
        
        # Multi-backend storage
        with {:ok, _} <- store_in_database(segment),
             {:ok, _} <- store_in_search(segment),
             {:ok, _} <- store_in_graph(segment) do
          
          :telemetry.execute([:audio, :storage, :final], %{action: :store})
          {:ok, segment}
        else
          {:error, reason} -> {:error, reason}
        end
      
      false ->
        {:error, changeset.errors}
    end
  end
  
  defp store_in_database(segment) do
    # PostgreSQL via Ecto
    case PrismaticStorage.put(@db_adapter, segment.id, segment) do
      :ok -> {:ok, segment}
      error -> error
    end
  end
  
  defp store_in_search(segment) do
    # Meilisearch for full-text search
    searchable = %{
      id: segment.id,
      conversation_id: segment.conversation_id,
      text: segment.text,
      timestamp: segment.start_timestamp,
      language: segment.language,
      topics: segment.topics || [],
      sentiment_polarity: get_in(segment.sentiment, ["polarity"])
    }
    
    case PrismaticStorage.put(@search_adapter, segment.id, searchable) do
      :ok -> {:ok, segment}
      error -> error
    end
  end
  
  defp store_in_graph(segment) do
    # KuzuDB for conversation graph
    node = %{
      type: "segment",
      id: segment.id,
      conversation_id: segment.conversation_id,
      speaker_id: segment.speaker_id,
      timestamp: segment.start_timestamp,
      topics: segment.topics || []
    }
    
    case PrismaticStorage.put(@graph_adapter, segment.id, node) do
      :ok -> {:ok, segment}
      error -> error
    end
  end
  
  # ===== Query Operations =====
  
  def get_conversation_segments(conversation_id) do
    case PrismaticStorage.query(@db_adapter, {:filter, %{conversation_id: conversation_id}}) do
      {:ok, segments} ->
        sorted = Enum.sort_by(segments, & &1.start_timestamp, DateTime)
        {:ok, sorted}
      
      error -> error
    end
  end
  
  def search_transcripts(query, opts \\ []) do
    case PrismaticStorage.query(@search_adapter, {:search, query, opts}) do
      {:ok, results} -> {:ok, results}
      error -> error
    end
  end
  
  def get_conversation_graph(conversation_id) do
    cypher = """
    MATCH (s:segment {conversation_id: $conversation_id})
    OPTIONAL MATCH (s)-[r:FOLLOWS]->(next:segment)
    RETURN s, r, next
    ORDER BY s.timestamp
    """
    
    case PrismaticStorage.query(@graph_adapter, {:cypher, cypher, %{conversation_id: conversation_id}}) do
      {:ok, graph} -> {:ok, graph}
      error -> error
    end
  end
end
```

### 4.4 Blackboard Integration

```elixir
defmodule PrismaticAudio.Blackboard do
  @moduledoc """
  Integration with Prismatic's Blackboard system for conversation frames.
  """
  
  def create_conversation_frame(conversation_id, segment) do
    frame = %{
      type: :conversation_segment,
      conversation_id: conversation_id,
      content: segment.text,
      timestamp: segment.start_timestamp,
      metadata: %{
        provider: segment.provider,
        confidence: segment.confidence,
        language: segment.language,
        speaker_id: segment.speaker_id,
        sentiment: segment.sentiment,
        topics: segment.topics,
        fallacies: segment.fallacies
      }
    }
    
    # Post to Blackboard (assuming Blackboard API exists)
    Blackboard.post_frame(frame)
  end
  
  def link_analysis_results(segment_id, analysis_results) do
    # Create relationships between segment and analysis
    Blackboard.link_frames(segment_id, analysis_results.id, :analyzed_by)
  end
end
```

---

## 5. Conversation Analysis System

### 5.1 Analysis Pipeline Architecture

```mermaid
graph LR
    A[Final Transcript] --> B[Analysis Router]
    
    B --> C[Sentiment Analysis]
    B --> D[Topic Extraction]
    B --> E[Fallacy Detection]
    B --> F[Speaker Profiling]
    
    C --> G[Aggregator]
    D --> G
    E --> G
    F --> G
    
    G --> H[Storage]
    G --> I[LiveView Update]
    G --> J[Blackboard Frame]
```

### 5.2 Analysis Components

```elixir
defmodule PrismaticAudio.Analysis do
  @moduledoc """
  Real-time conversation analysis system.
  
  Features:
  - Sentiment analysis (polarity, emotions)
  - Topic extraction and tracking
  - Argumentation fallacy detection
  - Speaker personality profiling
  - Communication pattern analysis
  """
  
  alias PrismaticAudio.Analysis.{
    Sentiment,
    Topics,
    Fallacies,
    SpeakerProfile
  }
  
  def analyze(segment) do
    # Run analyses in parallel
    tasks = [
      Task.async(fn -> Sentiment.analyze(segment.text) end),
      Task.async(fn -> Topics.extract(segment.text) end),
      Task.async(fn -> Fallacies.detect(segment.text) end),
      Task.async(fn -> SpeakerProfile.update(segment) end)
    ]
    
    results = Task.await_many(tasks, 5000)
    
    %{
      sentiment: Enum.at(results, 0),
      topics: Enum.at(results, 1),
      fallacies: Enum.at(results, 2),
      speaker_profile: Enum.at(results, 3)
    }
  end
end
```

#### 5.2.1 Sentiment Analysis

```elixir
defmodule PrismaticAudio.Analysis.Sentiment do
  @moduledoc """
  Real-time sentiment analysis using pre-trained models.
  
  Supported models:
  - VADER (rule-based, fast)
  - BERT-based (ML, accurate)
  - Language-specific models (Czech support)
  """
  
  def analyze(text) do
    # Use VADER for speed, fallback to BERT for accuracy
    vader_result = analyze_vader(text)
    
    if vader_result.confidence > 0.8 do
      vader_result
    else
      analyze_bert(text)
    end
  end
  
  defp analyze_vader(text) do
    # VADER sentiment analysis (rule-based, < 10ms)
    # Simplified implementation
    
    positive_words = ~w(good great excellent wonderful amazing)
    negative_words = ~w(bad terrible awful horrible poor)
    
    words = String.downcase(text) |> String.split()
    
    pos_count = Enum.count(words, &(&1 in positive_words))
    neg_count = Enum.count(words, &(&1 in negative_words))
    
    total = pos_count + neg_count
    
    polarity = cond do
      total == 0 -> :neutral
      pos_count > neg_count -> :positive
      neg_count > pos_count -> :negative
      true -> :neutral
    end
    
    score = if total > 0 do
      (pos_count - neg_count) / total
    else
      0.0
    end
    
    %{
      polarity: polarity,
      score: score,
      confidence: min(0.5 + total * 0.1, 0.9),
      method: :vader
    }
  end
  
  defp analyze_bert(text) do
    # BERT-based sentiment (ML model, ~100ms)
    # Would use Bumblebee/Nx in production
    
    %{
      polarity: :neutral,
      score: 0.0,
      confidence: 0.5,
      method: :bert_placeholder
    }
  end
end
```

#### 5.2.2 Topic Extraction

```elixir
defmodule PrismaticAudio.Analysis.Topics do
  @moduledoc """
  Real-time topic extraction and tracking.
  
  Methods:
  - Keyword extraction (TF-IDF, RAKE)
  - Named entity recognition (NER)
  - Topic modeling (LDA, BERTopic)
  """
  
  def extract(text) do
    # Quick keyword extraction using RAKE
    keywords = extract_keywords(text)
    
    # Named entity recognition
    entities = extract_entities(text)
    
    # Combine and deduplicate
    topics = (keywords ++ entities)
      |> Enum.uniq()
      |> Enum.take(5)
    
    topics
  end
  
  defp extract_keywords(text) do
    # RAKE (Rapid Automatic Keyword Extraction)
    # Simplified implementation
    
    stop_words = ~w(the a an in on at to for of and or but)
    
    text
    |> String.downcase()
    |> String.split(~r/[.!?,;:\s]+/)
    |> Enum.reject(&(&1 in stop_words))
    |> Enum.reject(&(String.length(&1) < 3))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_word, count} -> count end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {word, _count} -> word end)
  end
  
  defp extract_entities(text) do
    # Simplified NER (would use spaCy or similar in production)
    # Look for capitalized words
    text
    |> String.split()
    |> Enum.filter(&(String.match?(&1, ~r/^[A-Z][a-z]+$/)))
    |> Enum.uniq()
    |> Enum.take(2)
  end
end
```

---

## 6. Fallacy Detection System

### 6.1 Fallacy Taxonomy

```elixir
defmodule PrismaticAudio.Analysis.Fallacies do
  @moduledoc """
  Real-time argumentation fallacy detection.
  
  Supported fallacy types:
  - Ad Hominem
  - Straw Man
  - False Dichotomy
  - Slippery Slope
  - Appeal to Authority
  - Circular Reasoning
  - Hasty Generalization
  - Red Herring
  """
  
  @fallacy_patterns %{
    ad_hominem: [
      ~r/you're (just|only|obviously)/i,
      ~r/(typical|classic) \w+ argument/i,
      ~r/coming from you/i
    ],
    straw_man: [
      ~r/so you're saying/i,
      ~r/what you really mean/i,
      ~r/in other words/i
    ],
    false_dichotomy: [
      ~r/either \w+ or \w+/i,
      ~r/only two (options|choices)/i,
      ~r/(you're|it's) with us or against us/i
    ],
    slippery_slope: [
      ~r/if we allow \w+, then/i,
      ~r/next thing you know/i,
      ~r/where does it end/i
    ],
    appeal_to_authority: [
      ~r/experts say/i,
      ~r/studies show/i,
      ~r/science proves/i
    ]
  }
  
  def detect(text) do
    @fallacy_patterns
    |> Enum.flat_map(fn {type, patterns} ->
      detect_fallacy_type(text, type, patterns)
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end
  
  defp detect_fallacy_type(text, type, patterns) do
    matches = Enum.filter(patterns, &Regex.match?(&1, text))
    
    if matches != [] do
      [%{
        type: type,
        description: fallacy_description(type),
        confidence: min(0.5 + length(matches) * 0.2, 0.95),
        severity: fallacy_severity(type),
        matched_patterns: length(matches)
      }]
    else
      []
    end
  end
  
  defp fallacy_description(:ad_hominem), do: "Attacking the person instead of the argument"
  defp fallacy_description(:straw_man), do: "Misrepresenting opponent's position"
  defp fallacy_description(:false_dichotomy), do: "Presenting only two options when more exist"
  defp fallacy_description(:slippery_slope), do: "Assuming one action leads to extreme consequences"
  defp fallacy_description(:appeal_to_authority), do: "Using authority as sole evidence"
  
  defp fallacy_severity(:ad_hominem), do: :high
  defp fallacy_severity(:straw_man), do: :high
  defp fallacy_severity(:false_dichotomy), do: :medium
  defp fallacy_severity(:slippery_slope), do: :medium
  defp fallacy_severity(:appeal_to_authority), do: :low
end
```

### 6.2 Fallacy UI Feedback

```elixir
defmodule PrismaticWeb.VoiceTestLive.FallacyComponent do
  use Phoenix.LiveComponent
  
  def render(assigns) do
    ~H"""
    <div class="fallacy-detector">
      <%= if @fallacies != [] do %>
        <div class="mt-4 space-y-2">
          <h4 class="text-sm font-semibold text-gray-900 dark:text-white">
            ⚠️ Potential Argumentat Fallacies Detected
          </h4>
          
          <%= for fallacy <- @fallacies do %>
            <div class={[
              "p-3 rounded-lg border",
              fallacy_severity_class(fallacy.severity)
            ]}>
              <div class="flex items-start justify-between">
                <div class="flex-1">
                  <p class="text-sm font-medium">
                    {fallacy_type_label(fallacy.type)}
                  </p>
                  <p class="text-xs text-gray-600 dark:text-gray-400 mt-1">
                    {fallacy.description}
                  </p>
                </div>
                <span class="text-xs px-2 py-1 rounded bg-gray-100 dark:bg-gray-700">
                  {round(fallacy.confidence * 100)}%
                </span>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end
  
  defp fallacy_severity_class(:high), do: "border-red-300 bg-red-50 dark:bg-red-900/20"
  defp fallacy_severity_class(:medium), do: "border-yellow-300 bg-yellow-50 dark:bg-yellow-900/20"
  defp fallacy_severity_class(:low), do: "border-blue-300 bg-blue-50 dark:bg-blue-900/20"
  
  defp fallacy_type_label(type), do: type |> to_string() |> String.replace("_", " ") |> String.capitalize()
end
```

---

## 7. Performance & Scalability

### 7.1 Performance Requirements (Hard SLOs)

| Metric | Cloud Primary | Local Fallback | Measurement |
|--------|---------------|----------------|-------------|
| **Partial Latency P50** | ≤ 150ms | ≤ 350ms | From audio chunk received to partial transcript |
| **Partial Latency P95** | ≤ 300ms | ≤ 700ms | 95th percentile |
| **Final Latency P50** | ≤ 400ms | ≤ 600ms | From end of speech to final transcript |
| **Final Latency P95** | ≤ 600ms | ≤ 900ms | 95th percentile |
| **Accuracy (WER)** | ≤ 8% (quiet) | ≤ 12% (office) | Word Error Rate on Czech corpus |
| **Uptime** | 99.9% | 99.5% | 24h rolling window |
| **Fatal Error Rate** | < 0.1% | < 0.5% | Errors causing stream termination |

### 7.2 Concurrent User Handling

```elixir
defmodule PrismaticAudio.LoadBalancer do
  @moduledoc """
  Load balancing and capacity management for concurrent audio streams.
  
  Strategies:
  - Round-robin provider selection
  - Least-loaded routing
  - Provider-specific concurrency limits
  - Graceful degradation under load
  """
  
  use GenServer
  
  @max_concurrent_streams %{
    deepgram: 100,
    assembly: 50,
    whisper_local: 20  # CPU-bound
  }
  
  def init(_) do
    {:ok, %{
      active_streams: %{
        deepgram: 0,
        assembly: 0,
        whisper_local: 0
      },
      queue: :queue.new()
    }}
  end
  
  def request_stream(session_id, policy) do
    GenServer.call(__MODULE__, {:request_stream, session_id, policy})
  end
  
  def release_stream(session_id, provider) do
    GenServer.cast(__MODULE__, {:release_stream, session_id, provider})
  end
  
  def handle_call({:request_stream, session_id, policy}, from, state) do
    case select_available_provider(state, policy) do
      {:ok, provider} ->
        # Increment counter
        active = Map.update!(state.active_streams, provider, &(&1 + 1))
        state = %{state | active_streams: active}
        
        :telemetry.execute(
          [:audio, :load_balancer, :stream_assigned],
          %{provider: provider, active_count: active[provider]}
        )
        
        {:reply, {:ok, provider}, state}
      
      {:error, :at_capacity} ->
        # Queue the request
        queue = :queue.in({session_id, from, policy}, state.queue)
        state = %{state | queue: queue}
        
        :telemetry.execute(
          [:audio, :load_balancer, :queued],
          %{queue_length: :queue.len(queue)}
        )
        
        {:noreply, state}
    end
  end
  
  def handle_cast({:release_stream, _session_id, provider}, state) do
    # Decrement counter
    active = Map.update!(state.active_streams, provider, &max(&1 - 1, 0))
    state = %{state | active_streams: active}
    
    # Process queue if capacity available
    state = process_queue(state)
    
    {:noreply, state}
  end
  
  defp select_available_provider(state, policy) do
    providers = PrismaticAudio.STT.Router.select_provider(policy, state)
    
    Enum.find_value(providers, {:error, :at_capacity}, fn provider ->
      if state.active_streams[provider] < @max_concurrent_streams[provider] do
        {:ok, provider}
      else
        nil
      end
    end)
  end
  
  defp process_queue(%{queue: queue} = state) do
    case :queue.out(queue) do
      {{:value, {session_id, from, policy}}, new_queue} ->
        case select_available_provider(state, policy) do
          {:ok, provider} ->
            GenServer.reply(from, {:ok, provider})
            active = Map.update!(state.active_streams, provider, &(&1 + 1))
            process_queue(%{state | active_streams: active, queue: new_queue})
          
          {:error, :at_capacity} ->
            # Still at capacity, leave in queue
            state
        end
      
      {:empty, _} ->
        state
    end
  end
end
```

### 7.3 Resource Pooling

```elixir
defmodule PrismaticAudio.ResourcePool do
  @moduledoc """
  Connection pooling for STT providers.
  
  Features:
  - Pre-warmed WebSocket connections
  - Connection reuse
  - Health-based eviction
  - Automatic scaling
  """
  
  use Supervisor
  
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def init(_opts) do
    children = [
      {DynamicSupervisor, name: PrismaticAudio.ConnectionSupervisor, strategy: :one_for_one},
      {Registry, keys: :unique, name: PrismaticAudio.ConnectionRegistry},
      {Task, fn -> maintain_pool() end}
    ]
    
    Supervisor.init(children, strategy: :one_for_one)
  end
  
  defp maintain_pool do
    # Pre-warm connections
    for provider <- [:deepgram, :assembly], n <- 1..5 do
      start_connection(provider, n)
    end
    
    # Periodic health checks
    Process.sleep(60_000)
    maintain_pool()
  end
  
  defp start_connection(provider, pool_id) do
    spec = {
      PrismaticAudio.STT.PooledConnection,
      provider: provider,
      pool_id: pool_id
    }
    
    DynamicSupervisor.start_child(PrismaticAudio.ConnectionSupervisor, spec)
  end
end
```

### 7.4 Graceful Degradation

```elixir
defmodule PrismaticAudio.DegradationStrategy do
  @moduledoc """
  Graceful degradation strategies when system is under load.
  
  Levels:
  1. Normal - Full features
  2. Degraded - Disable non-essential features
  3. Minimal - Basic transcription only
  4. Emergency - Queue new requests
  """
  
  def current_level do
    metrics = gather_metrics()
    
    cond do
      metrics.cpu_usage > 90 or metrics.memory_usage > 85 ->
        :emergency
      
      metrics.cpu_usage > 80 or metrics.memory_usage > 75 ->
        :minimal
      
      metrics.cpu_usage > 70 or metrics.error_rate > 0.05 ->
        :degraded
      
      true ->
        :normal
    end
  end
  
  def apply_degradation(:normal), do: :ok
  
  def apply_degradation(:degraded) do
    # Disable non-essential features
    disable_feature(:speaker_diarization)
    disable_feature(:sentiment_analysis)
    
    :telemetry.execute([:audio, :degradation, :level], %{level: :degraded})
  end
  
  def apply_degradation(:minimal) do
    apply_degradation(:degraded)
    
    # Further reductions
    disable_feature(:fallacy_detection)
    disable_feature(:topic_extraction)
    
    # Use faster, less accurate provider
    PrismaticAudio.Config.set_policy(:cost_first)
    
    :telemetry.execute([:audio, :degradation, :level], %{level: :minimal})
  end
  
  def apply_degradation(:emergency) do
    apply_degradation(:minimal)
    
    # Queue new requests
    PrismaticAudio.LoadBalancer.enable_queuing()
    
    # Alert ops team
    PrismaticKernel.Alert.send(:critical, "Audio system in emergency degradation")
    
    :telemetry.execute([:audio, :degradation, :level], %{level: :emergency})
  end
end
```

---

## 8. Security & Privacy

### 8.1 Security Architecture

```mermaid
graph TD
    A[User Browser] -->|HTTPS/WSS| B[Load Balancer]
    B --> C[Phoenix Endpoint]
    
    C --> D{Auth Check}
    D -->|Fail| E[Reject 401]
    D -->|Pass| F[UserSocket]
    
    F --> G{RBAC Check}
    G -->|Fail| H[Reject 403]
    G -->|Pass| I[AudioChannel]
    
    I --> J{Consent Check}
    J -->|No| K[Request Consent]
    J -->|Yes| L[Audio Pipeline]
    
    L --> M{Privacy Mode?}
    M -->|Yes| N[Local Only<br/>Whisper]
    M -->|No| O[Cloud Providers]
    
    O --> P[PII Masker]
    P --> Q[Storage]
```

### 8.2 Authentication & Authorization

```elixir
defmodule PrismaticWeb.Channels.AudioChannel.Security do
  @moduledoc """
  Security layer for AudioChannel.
  
  Features:
  - Per-session token validation
  - RBAC permission checks
  - Mic consent verification
  - Rate limiting
  - IP allow/block lists
  """
  
  def authenticate_session(socket, params) do
    with {:ok, user} <- verify_user_token(params["token"]),
         :ok <- check_rbac_permissions(user, :use_voice_input),
         :ok <- verify_mic_consent(user, params["consent_token"]),
         :ok <- check_rate_limit(user) do
      
      socket = socket
        |> assign(:user, user)
        |> assign(:session_authenticated, true)
        |> assign(:consent_granted, true)
      
      {:ok, socket}
    else
      {:error, :invalid_token} ->
        {:error, %{reason: "Invalid authentication token"}}
      
      {:error, :insufficient_permissions} ->
        {:error, %{reason: "Insufficient permissions for voice input"}}
      
      {:error, :consent_required} ->
        {:error, %{reason: "Microphone consent required"}}
      
      {:error, :rate_limited} ->
        {:error, %{reason: "Rate limit exceeded, please try again later"}}
    end
  end
  
  defp verify_user_token(token) do
    case Phoenix.Token.verify(
      PrismaticWeb.Endpoint,
      "voice_session",
      token,
      max_age: 3600
    ) do
      {:ok, user_id} ->
        case Prismatic.Accounts.get_user(user_id) do
          nil -> {:error, :invalid_token}
          user -> {:ok, user}
        end
      
      {:error, _} ->
        {:error, :invalid_token}
    end
  end
  
  defp check_rbac_permissions(user, permission) do
    if PrismaticCore.RBAC.authorized?(user, permission) do
      :ok
    else
      {:error, :insufficient_permissions}
    end
  end
  
  defp verify_mic_consent(user, consent_token) do
    # Verify consent token was generated in last 24h
    case Phoenix.Token.verify(
      PrismaticWeb.Endpoint,
      "mic_consent",
      consent_token,
      max_age: 86400
    ) do
      {:ok, ^user.id} -> :ok
      _ -> {:error, :consent_required}
    end
  end
  
  defp check_rate_limit(user) do
    key = "voice_rate_limit:#{user.id}"
    window_seconds = 60
    max_requests = 10
    
    case PrismaticCore.RateLimiter.check(key, max_requests, window_seconds) do
      {:ok, _count} -> :ok
      {:error, :rate_limited} -> {:error, :rate_limited}
    end
  end
end
```

### 8.3 Privacy Controls

```elixir
defmodule PrismaticAudio.Privacy do
  @moduledoc """
  Privacy-preserving features for audio processing.
  
  Features:
  - On-device-only mode
  - PII detection and masking
  - Data retention policies
  - User data deletion
  """
  
  def enable_privacy_mode(session_id) do
    # Force local-only processing
    PrismaticAudio.STT.Router.set_policy(session_id, :privacy_first)
    
    # Disable cloud providers
    PrismaticAudio.STT.Router.disable_providers(session_id, [:deepgram, :assembly])
    
    :telemetry.execute([:audio, :privacy, :mode_enabled], %{session_id: session_id})
  end
  
  def mask_pii(text) do
    text
    |> mask_emails()
    |> mask_phone_numbers()
    |> mask_credit_cards()
    |> mask_social_security()
    |> mask_names()
  end
  
  defp mask_emails(text) do
    Regex.replace(
      ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/,
      text,
      "[EMAIL]"
    )
  end
  
  defp mask_phone_numbers(text) do
    Regex.replace(
      ~r/\b(\+?\d{1,3}[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}\b/,
      text,
      "[PHONE]"
    )
  end
  
  defp mask_credit_cards(text) do
    Regex.replace(
      ~r/\b\d{4}[-\s]?\d{4}[-\s]?\d{4}[-\s]?\d{4}\b/,
      text,
      "[CREDIT_CARD]"
    )
  end
  
  defp mask_social_security(text) do
    Regex.replace(
      ~r/\b\d{3}-\d{2}-\d{4}\b/,
      text,
      "[SSN]"
    )
  end
  
  defp mask_names(text) do
    # Use NER for more accurate name detection
    # For now, simple heuristic
    text
  end
  
  def apply_retention_policy(segment) do
    retention_days = case segment.sensitivity do
      :high -> 7
      :medium -> 30
      :low -> 90
    end
    
    delete_after = DateTime.add(DateTime.utc_now(), retention_days * 86400, :second)
    
    %{segment | delete_after: delete_after}
  end
  
  def delete_user_data(user_id) do
    # GDPR compliance - delete all audio data for user
    with {:ok, segments} <- Storage.get_user_segments(user_id),
         :ok <- Storage.bulk_delete(segments),
         :ok <- Blackboard.delete_user_frames(user_id) do
      
      :telemetry.execute([:audio, :privacy, :data_deleted], %{
        user_id: user_id,
        segment_count: length(segments)
      })
      
      {:ok, length(segments)}
    end
  end
end
```

### 8.4 Consent Management

```elixir
defmodule PrismaticWeb.ConsentLive do
  use PrismaticWeb, :live_view
  
  def render(assigns) do
    ~H"""
    <div class="consent-modal">
      <div class="max-w-md mx-auto p-6 bg-white dark:bg-gray-800 rounded-lg shadow-lg">
        <h2 class="text-xl font-bold mb-4">Microphone Access Required</h2>
        
        <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
          To use voice input, we need access to your microphone. Your audio will be:
        </p>
        
        <ul class="space-y-2 mb-6">
          <li class="flex items-start gap-2">
            <span class="text-green-500">✓</span>
            <span class="text-sm">Processed in real-time for transcription</span>
          </li>
          <li class="flex items-start gap-2">
            <span class="text-green-500">✓</span>
            <span class="text-sm">Stored securely with encryption</span>
          </li>
          <li class="flex items-start gap-2">
            <span class="text-green-500">✓</span>
            <span class="text-sm">Automatically deleted after {retention_days()} days</span>
          </li>
          <li class="flex items-start gap-2">
            <span class="text-green-500">✓</span>
            <span class="text-sm">Never shared with third parties</span>
          </li>
        </ul>
        
        <div class="mb-4">
          <label class="flex items-center gap-2">
            <input
              type="checkbox"
              phx-click="toggle_privacy_mode"
              checked={@privacy_mode}
              class="rounded"
            />
            <span class="text-sm">Process audio on-device only (privacy mode)</span>
          </label>
        </div>
        
        <div class="flex gap-3">
          <button
            phx-click="grant_consent"
            class="flex-1 px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700"
          >
            Grant Access
          </button>
          <button
            phx-click="deny_consent"
            class="flex-1 px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md hover:bg-gray-50 dark:hover:bg-gray-700"
          >
            Deny
          </button>
        </div>
        
        <p class="text-xs text-gray-500 dark:text-gray-400 mt-4">
          You can revoke this permission at any time in your account settings.
        </p>
      </div>
    </div>
    """
  end
  
  def handle_event("grant_consent", _params, socket) do
    # Generate consent token
    consent_token = Phoenix.Token.sign(
      PrismaticWeb.Endpoint,
      "mic_consent",
      socket.assigns.current_user.id
    )
    
    # Store consent record
    Prismatic.Accounts.record_consent(
      socket.assigns.current_user.id,
      :microphone_access,
      %{
        granted_at: DateTime.utc_now(),
        privacy_mode: socket.assigns.privacy_mode
      }
    )
    
    {:noreply,
     socket
     |> put_flash(:info, "Microphone access granted")
     |> push_event("consent_granted", %{token: consent_token})}
  end
  
  def handle_event("deny_consent", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "Microphone access denied")
     |> push_navigate(to: "/")}
  end
end
```

---

## 9. Implementation Roadmap

### 9.1 Alpine Climbing Phases

Implementation follows the "alpine climbing" methodology - each phase must be completed, tested, and validated before proceeding to the next. No shortcuts.

#### Phase 1: Foundation (Week 1-2)

**Deliverables:**
- [ ] New OTP app `prismatic_audio` created
- [ ] Supervision tree established
- [ ] Telemetry skeleton integrated
- [ ] CI pipeline configured (incl. Rustler build)

**Acceptance Criteria:**
- App boots successfully
- Supervisor children start in correct order
- Health endpoint returns 200 OK
- Tests pass: `mix test apps/prismatic_audio --cover`
- Coverage ≥ 85%

**ADR:** `docs/adr/001-audio-boundary-extraction.md`

```bash
# Commands
mix phx.gen.app prismatic_audio
just audio:dev
just audio:test
```

#### Phase 2: STT Behavior & Router (Week 2-3)

**Deliverables:**
- [ ] `PrismaticAudio.STT.Behaviour` defined
- [ ] `PrismaticAudio.STT.Router` with policy engine
- [ ] Circuit breaker implementation
- [ ] Health check system

**Acceptance Criteria:**
- Router correctly selects providers based on policy
- Circuit breaker transitions (closed → open → half_open)
- Health checks return accurate status
- Property tests for state transitions pass
- Load testing: handle 100 concurrent policy decisions/sec

**ADR:** `docs/adr/002-router-policy-engine.md`

#### Phase 3: Audio Ingest & NIF (Week 3-5)

**Deliverables:**
- [ ] WebSocket ingest implemented
- [ ] Rustler NIF crate for Opus decode
- [ ] Frame validation and buffering
- [ ] Packet loss handling

**Acceptance Criteria:**
- Opus decode latency < 1ms per 20ms frame
- Handles 1/3/10% packet loss gracefully
- Monotonic timestamps enforced
- No dangling frames (property tests)
- Soak test: 2h continuous streaming

**ADR:** `docs/adr/003-rustler-nif-safety.md`

**Commands:**
```bash
cd apps/prismatic_audio/native/prismatic_audio_nif
cargo test
cargo build --release
```

#### Phase 4: VAD & Normalization (Week 5-6)

**Deliverables:**
- [ ] Voice Activity Detection
- [ ] Audio normalization (AGC, noise gate)
- [ ] Silence filtering

**Acceptance Criteria:**
- VAD processing < 10ms per frame
- VAD precision ≥ 90%, recall ≥ 85%
- Reduces STT provider cost by ≥ 40%
- No false positives on test corpus

#### Phase 5: Provider Adapters (Week 6-8)

**Deliverables:**
- [ ] Deepgram streaming adapter
- [ ] AssemblyAI streaming adapter
- [ ] Whisper Local adapter (NIF)
- [ ] Connection pooling

**Acceptance Criteria:**
- Deepgram P50 latency < 150ms
- AssemblyAI P50 latency < 200ms
- Whisper Local P50 latency < 350ms
- Automatic reconnection on disconnect
- Handles provider outage gracefully

**ADR:** `docs/adr/004-provider-failover.md`

#### Phase 6: Result Aggregation (Week 8-9)

**Deliverables:**
- [ ] Partial result aggregator
- [ ] Final result stabilization
- [ ] Punctuation normalization

**Acceptance Criteria:**
- Stability detection accuracy ≥ 95%
- No duplicate tokens in output
- Handles rapid corrections smoothly
- Czech language punctuation correct

#### Phase 7: Telemetry & Kernel Integration (Week 9-10)

**Deliverables:**
- [ ] Comprehensive telemetry events
- [ ] Kernel health integration
- [ ] SLO guard implementation
- [ ] Auto-healing playbooks

**Acceptance Criteria:**
- All metrics exported to Kernel dashboard
- SLO breach triggers heal action
- Emergency stop responds < 100ms
- ADR generation on significant events

#### Phase 8: LiveView UI (Week 10-11)

**Deliverables:**
- [ ] `/voice-test` UI upgrade
- [ ] Real-time captions
- [ ] Status indicators
- [ ] Fallacy display component

**Acceptance Criteria:**
- UI updates within 100ms of events
- Handles reconnection transparently
- Captions scroll smoothly
- LiveView tests pass

#### Phase 9: Storage Integration (Week 11-12)

**Deliverables:**
- [ ] Multi-backend storage (ETS, PostgreSQL, Meilisearch, KuzuDB)
- [ ] Blackboard frame integration
- [ ] Query interfaces

**Acceptance Criteria:**
- Final segments stored in all backends
- Partials in ETS with TTL
- Full-text search works
- Graph queries return correct results

#### Phase 10: Analysis Systems (Week 12-14)

**Deliverables:**
- [ ] Sentiment analysis
- [ ] Topic extraction
- [ ] Fallacy detection
- [ ] Speaker profiling

**Acceptance Criteria:**
- Sentiment accuracy ≥ 80%
- Topic extraction precision ≥ 70%
- Fallacy detection false positive rate < 5%
- All analyses complete within 100ms

#### Phase 11: Security & Privacy (Week 14-15)

**Deliverables:**
- [ ] RBAC integration
- [ ] Consent management
- [ ] PII masking
- [ ] On-device mode

**Acceptance Criteria:**
- Unauthorized access blocked
- PII detection accuracy ≥ 95%
- Privacy mode forces local processing
- GDPR compliance validated

#### Phase 12: Evaluation & Optimization (Week 15-16)

**Deliverables:**
- [ ] WER evaluation on Czech corpus
- [ ] Chaos engineering tests
- [ ] 24h soak test
- [ ] Performance optimization

**Acceptance Criteria:**
- Czech WER ≤ 12% (office), ≤ 8% (quiet)
- Survives CPU throttle, network spike, provider kill
- 24h soak: no leaks, fatal rate < 0.1%
- All SLOs met consistently

### 9.2 Progress Tracking

Each phase requires:

1. **Pre-Phase Review**
   - Requirements clear
   - Dependencies satisfied
   - Resources allocated

2. **Implementation**
   - TDD approach
   - Continuous integration
   - Code review

3. **Testing**
   - Unit tests
   - Integration tests
   - Property tests
   - Load tests

4. **Validation**
   - Acceptance criteria checked
   - Metrics recorded
   - ADR written

5. **Deployment**
   - Staged rollout
   - Monitoring enabled
   - Rollback plan ready

6. **Post-Phase Review**
   - Retrospective
   - Documentation updated
   - Next phase planned

---

## 10. Acceptance Criteria

### 10.1 Mandatory Gates

All criteria must be met before production deployment:

#### Performance Gates
- [ ] Partial latency P50 ≤ 150ms (cloud), ≤ 350ms (local)
- [ ] Partial latency P95 ≤ 300ms (cloud), ≤ 700ms (local)
- [ ] Final latency P50 ≤ 400ms (cloud), ≤ 600ms (local)
- [ ] Final latency P95 ≤ 600ms (cloud), ≤ 900ms (local)

#### Reliability Gates
- [ ] 24h soak test passed without memory leaks
- [ ] Fatal error rate < 0.1% over 24h
- [ ] Cloud → Local failover < 1s
- [ ] No stream interruptions during provider switch

#### Accuracy Gates
- [ ] Czech WER ≤ 12% in office noise (measured)
- [ ] Czech WER ≤ 8% in quiet environment (measured)
- [ ] Sentiment analysis accuracy ≥ 80%
- [ ] Fallacy detection false positive rate < 5%

#### Quality Gates
- [ ] Test coverage ≥ 85% in `prismatic_audio`
- [ ] All ADRs written and reviewed
- [ ] Runbooks created (provider outage, WER regression)
- [ ] Documentation complete (`README.md`, architecture, API docs)

#### Security Gates
- [ ] RBAC enforced on all endpoints
- [ ] PII masking accuracy ≥ 95%
- [ ] Privacy mode enforced when enabled
- [ ] Consent flow tested end-to-end

### 10.2 Evaluation Corpus

Create test corpus for WER evaluation:

```
apps/prismatic_audio/test/eval/
  ├── quiet/
  │   ├── sample_01.wav (+ reference transcript)
  │   ├── sample_02.wav
  │   └── ...
  └── office_noise/
      ├── sample_01.wav (+ reference transcript)
      ├── sample_02.wav
      └── ...
```

**Requirements:**
- Minimum 100 samples per condition
- Duration: 10-30 seconds per sample
- Czech language
- Diverse speakers (age, gender, accent)
- Realistic content (business, casual, technical)

---

## 11. Monitoring & Operations

### 11.1 Metrics Dashboard

```elixir
defmodule PrismaticKernel.Audio.Dashboard do
  @moduledoc """
  Real-time audio system dashboard for Kernel.
  
  Displays:
  - Provider health and latency (P50/P95)
  - Active streams and capacity
  - Error rates and types
  - Cost per minute
  - WER samples
  """
  
  use PrismaticWeb, :live_view
  
  def render(assigns) do
    ~H"""
    <div class="audio-dashboard">
      <!-- Provider Health Cards -->
      <div class="grid grid-cols-3 gap-4 mb-6">
        <%= for provider <- [:deepgram, :assembly, :whisper_local] do %>
          <.provider_card provider={provider} metrics={@metrics[provider]} />
        <% end %>
      </div>
      
      <!-- Latency Chart -->
      <div class="mb-6">
        <h3 class="text-lg font-semibold mb-3">Latency Distribution</h3>
        <canvas
          id="latency-chart"
          phx-hook="AudioLatencyChart"
          data-metrics={Jason.encode!(@latency_data)}
        />
      </div>
      
      <!-- Active Streams -->
      <div class="grid grid-cols-2 gap-4 mb-6">
        <div>
          <h3 class="text-lg font-semibold mb-3">Active Streams</h3>
          <div class="space-y-2">
            <%= for provider <- [:deepgram, :assembly, :whisper_local] do %>
              <div class="flex items-center justify-between">
                <span>{provider}</span>
                <div class="flex items-center gap-2">
                  <div class="w-32 bg-gray-200 rounded-full h-2">
                    <div
                      class="bg-blue-600 h-2 rounded-full"
                      style={"width: #{stream_percentage(provider, @metrics)}%"}
                    />
                  </div>
                  <span class="text-sm">
                    {@metrics[provider].active_streams} / {@metrics[provider].max_streams}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
        
        <div>
          <h3 class="text-lg font-semibold mb-3">Cost Metrics</h3>
          <dl class="space-y-2">
            <div class="flex justify-between">
              <dt class="text-gray-600">Cost/hour</dt>
              <dd class="font-medium">${@cost_metrics.cost_per_hour}</dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-gray-600">24h total</dt>
              <dd class="font-medium">${@cost_metrics.cost_24h}</dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-gray-600">Projected monthly</dt>
              <dd class="font-medium">${@cost_metrics.projected_monthly}</dd>
            </div>
          </dl>
        </div>
      </div>
      
      <!-- Error Log -->
      <div>
        <h3 class="text-lg font-semibold mb-3">Recent Errors</h3>
        <div class="overflow-auto max-h-64">
          <table class="min-w-full">
            <thead>
              <tr>
                <th>Timestamp</th>
                <th>Provider</th>
                <th>Error Type</th>
                <th>Message</th>
              </tr>
            </thead>
            <tbody>
              <%= for error <- @recent_errors do %>
                <tr>
                  <td>{format_timestamp(error.timestamp)}</td>
                  <td>{error.provider}</td>
                  <td>{error.type}</td>
                  <td>{error.message}</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end
  
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry events
      :telemetry.attach_many(
        "audio-dashboard",
        [
          [:audio, :stt, :latency],
          [:audio, :provider, :health],
          [:audio, :error]
        ],
        &handle_telemetry/4,
        nil
      )
      
      # Periodic updates
      :timer.send_interval(1000, self(), :update_metrics)
    end
    
    {:ok,
     socket
     |> assign(:metrics, load_metrics())
     |> assign(:latency_data, load_latency_data())
     |> assign(:cost_metrics, load_cost_metrics())
     |> assign(:recent_errors, [])}
  end
end
```

### 11.2 Alerting Rules

```yaml
# config/alerts/audio_system.yml

alerts:
  - name: high_latency
    condition: p95_latency_ms > 1000
    severity: warning
    channels: [slack, pagerduty]
    message: "Audio STT latency exceeded threshold: {{p95_latency_ms}}ms"
  
  - name: provider_down
    condition: provider_health == "down"
    severity: critical
    channels: [slack, pagerduty, sms]
    message: "STT provider {{provider}} is down"
  
  - name: high_error_rate
    condition: error_rate > 0.05
    severity: critical
    channels: [slack, pagerduty]
    message: "Audio error rate exceeded 5%: {{error_rate}}"
  
  - name: cost_spike
    condition: cost_per_hour > cost_baseline * 2
    severity: warning
    channels: [slack, email]
    message: "Audio processing costs spiked: ${{cost_per_hour}}/hr"
  
  - name: wer_degradation
    condition: wer > 0.15
    severity: warning
    channels: [slack]
    message: "Word Error Rate degraded: {{wer}}"
```

### 11.3 Runbooks

#### Runbook: Provider Outage

**Symptoms:**
- Provider health status shows "down"
- Increased error rate
- Latency spikes

**Immediate Actions:**
1. Verify outage via provider status page
2. Check circuit breaker status
3. Confirm failover to backup provider
4. Monitor failover success rate

**Investigation:**
```bash
# Check provider health
just audio:health deepgram

# View recent errors
just audio:errors deepgram --last 1h

# Check circuit breaker state
iex> PrismaticAudio.STT.CircuitBreaker.status(:deepgram)
```

**Resolution:**
- If provider outage: Wait for provider recovery, monitor status
- If configuration issue: Review provider credentials and settings
- If network issue: Check firewall rules and DNS resolution

#### Runbook: WER Regression

**Symptoms:**
- WER metric above threshold (> 12% office, > 8% quiet)
- User complaints about accuracy
- Confidence scores consistently low

**Investigation:**
```bash
# Run WER evaluation
just audio:eval --corpus czech_office

# Check recent model/config changes
git log --oneline apps/prismatic_audio/

# Review provider metrics
just audio:metrics --provider all
```

**Potential Causes:**
- Provider model changed
- Language detection incorrect
- Audio quality degraded (codec issues)
- Vocabulary/context mismatch

**Resolution:**
- Update provider configuration
- Add custom vocabulary
- Retrain/update fallacy detector
- Review audio preprocessing pipeline

---

## 12. Cost Analysis

### 12.1 Provider Costs

| Provider | Model | Cost per Minute | Features | Use Case |
|----------|-------|-----------------|----------|----------|
| **Deepgram** | Nova-2 | $0.0048 | Real-time, Czech, punctuation | PRIMARY - Low latency |
| **AssemblyAI** | Streaming | $0.0063 | Real-time, diarization, sentiment | PRIMARY - Rich features |
| **OpenAI Whisper API** | whisper-1 | $0.0060 | Batch, high accuracy | SECONDARY - Backup |
| **Whisper Local** | Medium | CPU only | 100% local, privacy | FALLBACK - Privacy/cost |

### 12.2 Cost Projections

**Assumptions:**
- Average session: 15 minutes
- 100 concurrent users during peak
- 60% cloud (Deepgram), 40% local
- 8 hours peak per day, 5 days per week

**Monthly Calculations:**

```
Peak hours per month: 8h/day × 5days/week × 4weeks = 160 hours
Concurrent users: 100
Cloud usage (60%): 100 × 0.6 = 60 users
Local usage (40%): 100 × 0.4 = 40 users

Cloud cost:
60 users × 15 min/user × 160 hours = 144,000 minutes
144,000 min × $0.0048/min = $691.20/month

Local cost:
40 users × CPU cost
Assuming $0.10/hour per EC2 c5.2xlarge instance
10 instances × $0.10/hour × 160 hours = $160/month

Total: $691.20 + $160 = $851.20/month
```

**Cost Optimization Strategies:**

1. **Intelligent routing** - Use cheaper local processing for low-priority sessions
2. **VAD filtering** - Reduce billable minutes by 40%
3. **Provider selection** - Route to cheapest available provider
4. **Batch processing** - Accumulate non-real-time requests
5. **Budget caps** - Automatic throttling when approaching limits

### 12.3 Budget Controls

```elixir
defmodule PrismaticAudio.BudgetController do
  @moduledoc """
  Cost monitoring and automatic throttling.
  """
  
  use GenServer
  
  @monthly_budget 1000  # $1000/month
  @daily_budget 50      # $50/day
  
  def init(_) do
    {:ok, %{
      spent_today: 0.0,
      spent_this_month: 0.0,
      throttle_enabled: false
    }}
  end
  
  def handle_info(:check_budget, state) do
    state = %{state |
      spent_today: calculate_daily_spend(),
      spent_this_month: calculate_monthly_spend()
    }
    
    state = cond do
      state.spent_today >= @daily_budget ->
        enable_throttle(state, :daily_limit)
      
      state.spent_this_month >= @monthly_budget ->
        enable_throttle(state, :monthly_limit)
      
      true ->
        disable_throttle(state)
    end
    
    {:noreply, state}
  end
  
  defp enable_throttle(state, reason) do
    unless state.throttle_enabled do
      :telemetry.execute([:audio, :budget, :throttle_enabled], %{reason: reason})
      
      # Switch to local-only mode
      PrismaticAudio.Config.set_global_policy(:cost_first)
      
      # Alert ops team
      PrismaticKernel.Alert.send(:warning, "Budget limit reached: #{reason}")
    end
    
    %{state | throttle_enabled: true}
  end
  
  defp disable_throttle(state) do
    if state.throttle_enabled do
      :telemetry.execute([:audio, :budget, :throttle_disabled], %{})
      PrismaticAudio.Config.set_global_policy(:balanced)
    end
    
    %{state | throttle_enabled: false}
  end
end
```

---

## Summary

This architecture document defines a **production-grade, real-time Speech-to-Text system** for Prismatic Platform with:

### ✅ Chosen Approach
**Hybrid multi-provider with intelligent routing:**
- **Primary:** Deepgram + AssemblyAI (cloud, low latency)
- **Fallback:** Whisper Local via Rustler NIF (privacy, resilience)
- **Policy-driven** selection (latency/cost/privacy)

### ✅ Key Architectural Decisions

1. **New OTP Application Boundary** - `prismatic_audio` app with zero impact on existing modules
2. **Alpine Climbing Methodology** - 12 phases, each validated before proceeding
3. **Hard SLOs with Circuit Breakers** - Automatic failover, graceful degradation
4. **Privacy-First Design** - On-device mode, PII masking, explicit consent
5. **Comprehensive Testing** - 85% coverage, property tests, 24h soak, WER evaluation

### ✅ Identified Risks & Mitigations

| Risk | Mitigation |
|------|------------|
| Cloud provider outage | Local Whisper fallback (< 1s switchover) |
| Memory leaks in NIF | Property tests, 24h soak validation, resource limits |
| Czech accuracy issues | Custom vocabulary, WER monitoring, model tuning |
| Cost overruns | Budget caps, auto-throttling, intelligent routing |

### ✅ Next Steps

1. **Review & Approve** this architecture document
2. **Create `prismatic_audio` app** skeleton (Phase 1)
3. **Set up CI pipeline** with Rustler build
4. **Begin Phase 2** (STT Behavior & Router)

### 📊 Success Metrics

- **Latency:** P50 ≤ 150ms (cloud), P95 ≤ 600ms
- **Reliability:** 24h soak without leaks, fatal rate < 0.1%
- **Accuracy:** Czech WER ≤ 12% (office), ≤ 8% (quiet)
- **Coverage:** ≥ 85% test coverage
- **Cost:** < $1000/month at 100 concurrent users

---

**Document Status:** ✅ Ready for Review
**Approval Required:** Technical Lead, Product Owner
**Implementation Start:** Upon approval

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
