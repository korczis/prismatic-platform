# Voice I/O Gateway - Real-time Speech-to-Text Architecture

## Executive Summary

Production-ready real-time Speech-to-Text (STT) system with Whisper integration, conversation analysis, and argumentation fallacy detection. Designed for the Prismatic platform's trait-based storage architecture.

**Status**: Implementation Phase  
**Priority**: High  
**Complexity**: Advanced  
**Deployment**: Multi-phase rollout

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                     Browser (Client)                         │
├─────────────────────────────────────────────────────────────┤
│  • MediaRecorder API (microphone access)                    │
│  • WebAudio API (visualization)                             │
│  • AudioWorklet (real-time processing)                      │
│  • Phoenix LiveView (reactive UI)                           │
│  • TypeScript hooks (audio management)                      │
└────────────────┬────────────────────────────────────────────┘
                 │ WebSocket (Phoenix Channel)
                 │ Binary audio chunks (16kHz, mono, WAV)
┌────────────────▼────────────────────────────────────────────┐
│              Phoenix Channels (Server)                       │
├─────────────────────────────────────────────────────────────┤
│  • AudioChannel - WebSocket handler                         │
│  • Audio buffering & resampling                             │
│  • Session management                                       │
│  • Rate limiting & backpressure                             │
└────────────────┬────────────────────────────────────────────┘
                 │ GenServer calls
┌────────────────▼────────────────────────────────────────────┐
│           Audio Processing Pipeline                          │
├─────────────────────────────────────────────────────────────┤
│  • AudioBuffer - Chunk aggregation                          │
│  • AudioProcessor - Format conversion                       │
│  • AudioAnalyzer - Voice activity detection (VAD)           │
└────────────────┬────────────────────────────────────────────┘
                 │ HTTP/API calls
┌────────────────▼────────────────────────────────────────────┐
│              Whisper Integration Layer                       │
├─────────────────────────────────────────────────────────────┤
│  Phase 1: OpenAI Whisper API (HTTP)                        │
│  Phase 2: Self-hosted Whisper.cpp (Port/NIF)               │
│  Phase 3: Rustler NIF (optimal performance)                 │
└────────────────┬────────────────────────────────────────────┘
                 │ Transcription results
┌────────────────▼────────────────────────────────────────────┐
│          Conversation Analysis Engine                        │
├─────────────────────────────────────────────────────────────┤
│  • Transcript processing                                    │
│  • Sentiment analysis                                       │
│  • Entity extraction                                        │
│  • Argumentation fallacy detection                          │
│  • Topic modeling                                           │
└────────────────┬────────────────────────────────────────────┘
                 │ Trait extraction
┌────────────────▼────────────────────────────────────────────┐
│            Trait Storage (Prismatic)                         │
├─────────────────────────────────────────────────────────────┤
│  • Audio traits (volume, pitch, tempo)                      │
│  • Conversation traits (sentiment, topics)                  │
│  • Speaker traits (identity, patterns)                      │
│  • Fallacy traits (types, frequency)                        │
└─────────────────────────────────────────────────────────────┘
```

## Whisper Integration Options

### Phase 1: OpenAI Whisper API (Recommended for MVP)

**Pros:**
- ✅ Fastest time to market (hours, not weeks)
- ✅ No infrastructure complexity
- ✅ Production-grade quality
- ✅ Automatic model updates
- ✅ Multiple language support
- ✅ Built-in error handling

**Cons:**
- ❌ API costs ($0.006/minute)
- ❌ Network dependency
- ❌ Privacy concerns (data leaves infrastructure)
- ❌ Rate limits

**Implementation:**
```elixir
defmodule PrismaticWeb.Whisper.OpenAIAdapter do
  @base_url "https://api.openai.com/v1/audio/transcriptions"
  
  def transcribe(audio_data, opts \\ []) do
    Req.post(@base_url,
      multipart: [
        model: "whisper-1",
        file: audio_data,
        response_format: "verbose_json",
        language: opts[:language],
        temperature: 0.2
      ],
      headers: [{"Authorization", "Bearer #{api_key()}"}]
    )
  end
end
```

### Phase 2: Self-hosted Whisper.cpp (Port Integration)

**Pros:**
- ✅ Full control and privacy
- ✅ No API costs
- ✅ Low latency
- ✅ Offline capability
- ✅ Custom model fine-tuning

**Cons:**
- ❌ Infrastructure overhead (CPU/GPU)
- ❌ Model deployment complexity
- ❌ Maintenance burden

**Implementation:**
```elixir
defmodule PrismaticWeb.Whisper.CppAdapter do
  use GenServer
  
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def transcribe(audio_data, opts \\ []) do
    GenServer.call(__MODULE__, {:transcribe, audio_data, opts})
  end
  
  @impl true
  def init(opts) do
    port = Port.open({:spawn_executable, whisper_path()}, [
      {:args, ["--model", model_path(), "--threads", "4"]},
      {:packet, 4},
      :binary,
      :exit_status
    ])
    
    {:ok, %{port: port, opts: opts}}
  end
  
  @impl true
  def handle_call({:transcribe, audio_data, opts}, from, state) do
    Port.command(state.port, audio_data)
    {:noreply, Map.put(state, :pending, from)}
  end
  
  @impl true
  def handle_info({port, {:data, result}}, %{port: port, pending: from} = state) do
    GenServer.reply(from, {:ok, Jason.decode!(result)})
    {:noreply, Map.delete(state, :pending)}
  end
end
```

### Phase 3: Rustler NIF (Optimal Performance)

**Pros:**
- ✅ Native performance (no serialization overhead)
- ✅ Sub-millisecond latency
- ✅ Memory-efficient
- ✅ Direct BEAM integration

**Cons:**
- ❌ Complex implementation (Rust + Elixir)
- ❌ Compilation requirements
- ❌ Platform-specific builds
- ❌ Debugging complexity

**Implementation:**
```rust
// native/whisper_nif/src/lib.rs
use rustler::{Env, Term, NifResult, Encoder};
use whisper_rs::{WhisperContext, FullParams};

#[rustler::nif]
fn transcribe(audio_data: Vec<u8>, model_path: String) -> NifResult<String> {
    let ctx = WhisperContext::new(&model_path)
        .map_err(|e| rustler::Error::Term(Box::new(e.to_string())))?;
    
    let mut params = FullParams::new(SamplingStrategy::Greedy { best_of: 1 });
    params.set_language(Some("en"));
    params.set_translate(false);
    
    let result = ctx.full(params, &audio_data)
        .map_err(|e| rustler::Error::Term(Box::new(e.to_string())))?;
    
    Ok(result.text)
}

rustler::init!("Elixir.PrismaticWeb.Whisper.RustlerAdapter", [transcribe]);
```

### Recommendation: Hybrid Approach

**Phase 1 (Week 1-2)**: OpenAI API for MVP
- Fast deployment
- Validate user experience
- Gather performance metrics

**Phase 2 (Month 2-3)**: Self-hosted whisper.cpp
- Reduce operational costs
- Improve privacy
- Enable offline mode

**Phase 3 (Month 4-6)**: Rustler NIF optimization
- Maximum performance
- Scale to high throughput
- Production hardening

## Real-time Audio Pipeline

### 1. Browser Audio Capture

```typescript
// assets/ts/hooks/audio-capture.ts
export const AudioCaptureHook = {
  mounted() {
    this.mediaRecorder = null;
    this.audioContext = null;
    this.audioWorklet = null;
    
    this.handleEl(this.el, "start", () => this.startCapture());
    this.handleEl(this.el, "stop", () => this.stopCapture());
  },
  
  async startCapture() {
    const stream = await navigator.mediaDevices.getUserMedia({
      audio: {
        channelCount: 1,
        sampleRate: 16000,
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: true
      }
    });
    
    this.audioContext = new AudioContext({ sampleRate: 16000 });
    const source = this.audioContext.createMediaStreamSource(stream);
    
    // Voice Activity Detection worklet
    await this.audioContext.audioWorklet.addModule('/js/vad-processor.js');
    this.audioWorklet = new AudioWorkletNode(this.audioContext, 'vad-processor');
    
    source.connect(this.audioWorklet);
    this.audioWorklet.connect(this.audioContext.destination);
    
    // Send audio chunks via Phoenix Channel
    this.audioWorklet.port.onmessage = (e) => {
      if (e.data.type === 'audio-chunk') {
        this.pushEvent("audio_chunk", { 
          data: Array.from(e.data.buffer),
          timestamp: Date.now()
        });
      }
    };
    
    // Real-time visualization
    this.setupVisualization(source);
  },
  
  setupVisualization(source) {
    const analyser = this.audioContext.createAnalyser();
    analyser.fftSize = 2048;
    source.connect(analyser);
    
    const bufferLength = analyser.frequencyBinCount;
    const dataArray = new Uint8Array(bufferLength);
    
    const draw = () => {
      requestAnimationFrame(draw);
      analyser.getByteTimeDomainData(dataArray);
      
      this.pushEvent("audio_visualization", {
        waveform: Array.from(dataArray)
      });
    };
    
    draw();
  }
};
```

### 2. Voice Activity Detection (VAD)

```javascript
// priv/static/js/vad-processor.js
class VADProcessor extends AudioWorkletProcessor {
  constructor() {
    super();
    this.threshold = 0.02;
    this.buffer = [];
    this.bufferSize = 16000; // 1 second at 16kHz
    this.isSpeaking = false;
    this.silenceFrames = 0;
    this.silenceThreshold = 30; // 30 frames of silence
  }
  
  process(inputs, outputs, parameters) {
    const input = inputs[0];
    if (!input || !input[0]) return true;
    
    const samples = input[0];
    const energy = this.calculateEnergy(samples);
    
    if (energy > this.threshold) {
      this.isSpeaking = true;
      this.silenceFrames = 0;
      this.buffer.push(...samples);
    } else if (this.isSpeaking) {
      this.silenceFrames++;
      this.buffer.push(...samples);
      
      if (this.silenceFrames > this.silenceThreshold) {
        // End of speech detected
        this.port.postMessage({
          type: 'audio-chunk',
          buffer: new Float32Array(this.buffer),
          duration: this.buffer.length / sampleRate
        });
        
        this.buffer = [];
        this.isSpeaking = false;
        this.silenceFrames = 0;
      }
    }
    
    return true;
  }
  
  calculateEnergy(samples) {
    let sum = 0;
    for (let i = 0; i < samples.length; i++) {
      sum += samples[i] * samples[i];
    }
    return Math.sqrt(sum / samples.length);
  }
}

registerProcessor('vad-processor', VADProcessor);
```

### 3. Phoenix Channel Handler

```elixir
defmodule PrismaticWeb.AudioChannel do
  @moduledoc """
  Real-time audio streaming channel with STT integration.
  
  Handles:
  - Audio chunk reception
  - Buffer management
  - Whisper transcription
  - Conversation analysis
  - Trait storage
  """
  
  use Phoenix.Channel
  
  require Logger
  
  alias PrismaticWeb.Audio.{Buffer, Processor, Transcriber}
  alias PrismaticWeb.Conversation.Analyzer
  
  @impl true
  def join("audio:" <> session_id, params, socket) do
    Logger.info("[AudioChannel] Join", 
      session_id: session_id,
      client_type: params["client_type"]
    )
    
    # Initialize session state
    socket =
      socket
      |> assign(:session_id, session_id)
      |> assign(:client_type, params["client_type"] || "web")
      |> assign(:buffer, Buffer.new())
      |> assign(:conversation_id, Ecto.UUID.generate())
      |> assign(:started_at, DateTime.utc_now())
    
    # Schedule periodic flush
    Process.send_after(self(), :flush_buffer, 5_000)
    
    {:ok, %{session_id: session_id, conversation_id: socket.assigns.conversation_id}, socket}
  end
  
  @impl true
  def handle_in("audio_chunk", %{"data" => audio_data, "timestamp" => timestamp}, socket) do
    # Append to buffer
    buffer = Buffer.append(socket.assigns.buffer, audio_data, timestamp)
    
    # Check if buffer is ready for transcription
    socket =
      if Buffer.ready?(buffer) do
        socket
        |> transcribe_buffer(buffer)
        |> assign(:buffer, Buffer.new())
      else
        assign(socket, :buffer, buffer)
      end
    
    {:noreply, socket}
  end
  
  @impl true
  def handle_in("audio_visualization", %{"waveform" => waveform}, socket) do
    # Broadcast visualization to other clients (future: multi-device sync)
    broadcast(socket, "visualization_update", %{waveform: waveform})
    {:noreply, socket}
  end
  
  @impl true
  def handle_info(:flush_buffer, socket) do
    # Periodic buffer flush (even if not full)
    socket =
      if Buffer.has_data?(socket.assigns.buffer) do
        socket
        |> transcribe_buffer(socket.assigns.buffer)
        |> assign(:buffer, Buffer.new())
      else
        socket
      end
    
    # Schedule next flush
    Process.send_after(self(), :flush_buffer, 5_000)
    
    {:noreply, socket}
  end
  
  # Private functions
  
  defp transcribe_buffer(socket, buffer) do
    audio_data = Buffer.to_audio(buffer)
    
    # Async transcription
    Task.async(fn ->
      case Transcriber.transcribe(audio_data) do
        {:ok, result} ->
          # Analyze conversation
          analysis = Analyzer.analyze(result.text, socket.assigns.conversation_id)
          
          # Store traits
          store_traits(socket.assigns.conversation_id, result, analysis)
          
          # Broadcast to client
          push(socket, "transcription", %{
            text: result.text,
            confidence: result.confidence,
            language: result.language,
            timestamp: DateTime.utc_now(),
            analysis: analysis
          })
          
        {:error, reason} ->
          Logger.error("[AudioChannel] Transcription failed", reason: reason)
          push(socket, "transcription_error", %{reason: inspect(reason)})
      end
    end)
    
    socket
  end
  
  defp store_traits(conversation_id, transcription, analysis) do
    traits = %{
      conversation_id: conversation_id,
      text: transcription.text,
      confidence: transcription.confidence,
      language: transcription.language,
      sentiment: analysis.sentiment,
      topics: analysis.topics,
      entities: analysis.entities,
      fallacies: analysis.fallacies,
      timestamp: DateTime.utc_now()
    }
    
    # Store in Prismatic trait system
    Prismatic.put(:conversation_traits, conversation_id, traits)
  end
end
```

## Conversation Analysis Engine

### Sentiment Analysis

```elixir
defmodule PrismaticWeb.Conversation.SentimentAnalyzer do
  @moduledoc """
  Real-time sentiment analysis for conversation transcripts.
  """
  
  def analyze(text) do
    # Simple lexicon-based approach (Phase 1)
    # Phase 2: ML model integration (Nx/Bumblebee)
    
    words = String.split(text, ~r/\W+/, trim: true)
    
    positive = count_sentiment_words(words, positive_lexicon())
    negative = count_sentiment_words(words, negative_lexicon())
    
    %{
      score: calculate_score(positive, negative, length(words)),
      positive_count: positive,
      negative_count: negative,
      polarity: determine_polarity(positive, negative)
    }
  end
  
  defp calculate_score(positive, negative, total) when total > 0 do
    (positive - negative) / total
  end
  defp calculate_score(_, _, _), do: 0.0
  
  defp determine_polarity(positive, negative) when positive > negative, do: :positive
  defp determine_polarity(positive, negative) when negative > positive, do: :negative
  defp determine_polarity(_, _), do: :neutral
  
  defp positive_lexicon do
    ~w(good great excellent wonderful amazing fantastic happy joy)
  end
  
  defp negative_lexicon do
    ~w(bad terrible awful horrible disappointing sad angry frustrating)
  end
  
  defp count_sentiment_words(words, lexicon) do
    words
    |> Enum.map(&String.downcase/1)
    |> Enum.count(&(&1 in lexicon))
  end
end
```

### Argumentation Fallacy Detection

```elixir
defmodule PrismaticWeb.Conversation.FallacyDetector do
  @moduledoc """
  Detects common argumentation fallacies in conversation transcripts.
  
  Supported fallacies:
  - Ad Hominem
  - Straw Man
  - False Dichotomy
  - Slippery Slope
  - Appeal to Authority
  - Appeal to Emotion
  - Hasty Generalization
  - Circular Reasoning
  """
  
  @fallacy_patterns %{
    ad_hominem: [
      ~r/you're (stupid|dumb|an idiot)/i,
      ~r/coming from (someone like )?you/i,
      ~r/says the (person|one) who/i
    ],
    straw_man: [
      ~r/so you're saying/i,
      ~r/what you're really saying/i,
      ~r/in other words/i
    ],
    false_dichotomy: [
      ~r/either .+ or .+/i,
      ~r/(you're|it's) (with us or against us)/i,
      ~r/if .+ then .+ (otherwise|or else)/i
    ],
    slippery_slope: [
      ~r/if .+ then .+ and then .+ and then/i,
      ~r/before you know it/i,
      ~r/next thing you know/i
    ],
    appeal_to_authority: [
      ~r/(experts|scientists|studies) (say|show|prove)/i,
      ~r/according to (experts|authorities)/i
    ],
    appeal_to_emotion: [
      ~r/think (of|about) the children/i,
      ~r/how would you feel if/i,
      ~r/imagine if/i
    ]
  }
  
  def detect(text) do
    @fallacy_patterns
    |> Enum.flat_map(fn {fallacy_type, patterns} ->
      matches = find_pattern_matches(text, patterns)
      
      if matches != [] do
        [%{
          type: fallacy_type,
          matches: matches,
          confidence: calculate_confidence(matches, text)
        }]
      else
        []
      end
    end)
  end
  
  defp find_pattern_matches(text, patterns) do
    patterns
    |> Enum.flat_map(fn pattern ->
      case Regex.run(pattern, text, capture: :all) do
        nil -> []
        [match | _] -> [match]
      end
    end)
  end
  
  defp calculate_confidence(matches, text) do
    # Simple confidence based on match count and text length
    match_count = length(matches)
    text_length = String.length(text)
    
    min(match_count / (text_length / 100), 1.0)
  end
end
```

## LiveView UI

```elixir
defmodule PrismaticWeb.VoiceTestLive do
  use PrismaticWeb, :live_view
  
  alias Phoenix.PubSub
  
  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to conversation updates
      conversation_id = Ecto.UUID.generate()
      PubSub.subscribe(Prismatic.PubSub, "conversation:#{conversation_id}")
      
      {:ok,
       socket
       |> assign(:conversation_id, conversation_id)
       |> assign(:recording, false)
       |> assign(:transcripts, [])
       |> assign(:analysis, nil)
       |> assign(:waveform, [])
       |> stream(:transcripts, [])}
    else
      {:ok, assign(socket, :recording, false)}
    end
  end
  
  @impl true
  def handle_event("start_recording", _params, socket) do
    {:noreply, assign(socket, :recording, true)}
  end
  
  @impl true
  def handle_event("stop_recording", _params, socket) do
    {:noreply, assign(socket, :recording, false)}
  end
  
  @impl true
  def handle_info({:transcription, result}, socket) do
    transcript = %{
      id: Ecto.UUID.generate(),
      text: result.text,
      confidence: result.confidence,
      timestamp: DateTime.utc_now()
    }
    
    {:noreply,
     socket
     |> stream_insert(:transcripts, transcript)
     |> assign(:analysis, result.analysis)}
  end
  
  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={:voice_test}>
      <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
        <.page_header title="Voice I/O Gateway" subtitle="Real-time Speech-to-Text with Conversation Analysis" />
        
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <!-- Recording Controls -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 mb-6">
            <div class="flex items-center justify-center space-x-4">
              <button
                phx-click="start_recording"
                disabled={@recording}
                class={[
                  "px-6 py-3 rounded-lg font-semibold transition-all",
                  @recording && "opacity-50 cursor-not-allowed",
                  !@recording && "bg-blue-600 hover:bg-blue-700 text-white"
                ]}
              >
                <.icon name="hero-microphone" class="w-5 h-5 inline mr-2" />
                Start Recording
              </button>
              
              <button
                phx-click="stop_recording"
                disabled={!@recording}
                class={[
                  "px-6 py-3 rounded-lg font-semibold transition-all",
                  !@recording && "opacity-50 cursor-not-allowed",
                  @recording && "bg-red-600 hover:bg-red-700 text-white"
                ]}
              >
                <.icon name="hero-stop" class="w-5 h-5 inline mr-2" />
                Stop Recording
              </button>
            </div>
            
            <%= if @recording do %>
              <div class="mt-4 flex items-center justify-center">
                <div class="animate-pulse flex space-x-2">
                  <div class="w-3 h-3 bg-red-600 rounded-full"></div>
                  <div class="w-3 h-3 bg-red-600 rounded-full animation-delay-200"></div>
                  <div class="w-3 h-3 bg-red-600 rounded-full animation-delay-400"></div>
                </div>
                <span class="ml-3 text-sm font-medium text-gray-700 dark:text-gray-300">
                  Recording in progress...
                </span>
              </div>
            <% end %>
          </div>
          
          <!-- Audio Visualization -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 mb-6">
            <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
              Audio Waveform
            </h3>
            <div 
              id="audio-waveform" 
              phx-hook="AudioVisualization"
              class="h-32 bg-gray-100 dark:bg-gray-700 rounded"
            >
              <canvas id="waveform-canvas" class="w-full h-full"></canvas>
            </div>
          </div>
          
          <!-- Transcripts -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 mb-6">
            <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
              Live Transcription
            </h3>
            <div id="transcripts" phx-update="stream" class="space-y-3">
              <div 
                :for={{id, transcript} <- @streams.transcripts} 
                id={id}
                class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg"
              >
                <div class="flex items-start justify-between">
                  <p class="text-gray-900 dark:text-white flex-1">
                    {transcript.text}
                  </p>
                  <span class="text-xs text-gray-500 ml-4">
                    {format_timestamp(transcript.timestamp)}
                  </span>
                </div>
                <div class="mt-2 flex items-center space-x-4 text-xs text-gray-600 dark:text-gray-400">
                  <span>
                    Confidence: {Float.round(transcript.confidence * 100, 1)}%
                  </span>
                </div>
              </div>
            </div>
          </div>
          
          <!-- Conversation Analysis -->
          <%= if @analysis do %>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
              <!-- Sentiment Analysis -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6">
                <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
                  Sentiment Analysis
                </h3>
                <div class="space-y-3">
                  <div class="flex items-center justify-between">
                    <span class="text-gray-600 dark:text-gray-400">Polarity:</span>
                    <span class={[
                      "px-3 py-1 rounded-full text-sm font-medium",
                      sentiment_class(@analysis.sentiment.polarity)
                    ]}>
                      {String.capitalize(to_string(@analysis.sentiment.polarity))}
                    </span>
                  </div>
                  <div class="flex items-center justify-between">
                    <span class="text-gray-600 dark:text-gray-400">Score:</span>
                    <span class="font-mono">{Float.round(@analysis.sentiment.score, 3)}</span>
                  </div>
                </div>
              </div>
              
              <!-- Fallacy Detection -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6">
                <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
                  Detected Fallacies
                </h3>
                <%= if @analysis.fallacies == [] do %>
                  <p class="text-gray-600 dark:text-gray-400 text-sm">
                    No fallacies detected
                  </p>
                <% else %>
                  <div class="space-y-2">
                    <div :for={fallacy <- @analysis.fallacies} class="flex items-center justify-between p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded">
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {humanize_fallacy(fallacy.type)}
                      </span>
                      <span class="text-xs text-gray-600">
                        {Float.round(fallacy.confidence * 100, 0)}%
                      </span>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </Layouts.app>
    """
  end
  
  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end
  
  defp sentiment_class(:positive), do: "bg-green-100 text-green-800"
  defp sentiment_class(:negative), do: "bg-red-100 text-red-800"
  defp sentiment_class(:neutral), do: "bg-gray-100 text-gray-800"
  
  defp humanize_fallacy(type) do
    type
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end
end
```

## Testing Strategy

### Unit Tests

```elixir
defmodule PrismaticWeb.Conversation.FallacyDetectorTest do
  use ExUnit.Case, async: true
  
  alias PrismaticWeb.Conversation.FallacyDetector
  
  describe "detect/1" do
    test "detects ad hominem fallacy" do
      text = "You're just stupid and don't understand the issue."
      
      fallacies = FallacyDetector.detect(text)
      
      assert [%{type: :ad_hominem}] = fallacies
    end
    
    test "detects multiple fallacies" do
      text = "Either you're with us or against us, and coming from someone like you..."
      
      fallacies = FallacyDetector.detect(text)
      
      assert length(fallacies) == 2
      assert Enum.any?(fallacies, &(&1.type == :false_dichotomy))
      assert Enum.any?(fallacies, &(&1.type == :ad_hominem))
    end
    
    test "returns empty list for clean text" do
      text = "I respectfully disagree because of the following reasons."
      
      fallacies = FallacyDetector.detect(text)
      
      assert fallacies == []
    end
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticWeb.AudioChannelTest do
  use PrismaticWeb.ChannelCase
  
  alias PrismaticWeb.AudioChannel
  
  setup do
    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{})
      |> subscribe_and_join(AudioChannel, "audio:test123", %{
        "client_type" => "test"
      })
    
    %{socket: socket}
  end
  
  test "receives audio chunks and returns transcriptions", %{socket: socket} do
    # Send mock audio chunk
    audio_data = List.duplicate(0, 16000)  # 1 second of silence
    
    ref = push(socket, "audio_chunk", %{
      "data" => audio_data,
      "timestamp" => System.system_time(:millisecond)
    })
    
    assert_reply ref, :ok
    
    # Should receive transcription
    assert_push "transcription", %{text: text}
    assert is_binary(text)
  end
end
```

## Deployment Checklist

### Phase 1: MVP (Week 1-2)

- [ ] Set up OpenAI Whisper API credentials
- [ ] Implement AudioChannel with basic buffering
- [ ] Create TypeScript audio capture hook
- [ ] Build LiveView UI with recording controls
- [ ] Add basic transcription display
- [ ] Deploy to staging environment
- [ ] User acceptance testing

### Phase 2: Analysis (Week 3-4)

- [ ] Implement sentiment analysis
- [ ] Add fallacy detection
- [ ] Create conversation trait storage
- [ ] Build analytics dashboard
- [ ] Performance optimization
- [ ] Load testing

### Phase 3: Production (Month 2)

- [ ] Self-hosted Whisper.cpp integration
- [ ] Advanced VAD implementation
- [ ] Multi-language support
- [ ] Audio quality monitoring
- [ ] Cost optimization
- [ ] Production rollout

## Performance Targets

| Metric | Target | Measurement |
|--------|--------|-------------|
| Transcription Latency | < 2 seconds | P95 |
| Audio Buffer Size | 3-5 seconds | Optimal |
| Memory Usage | < 100MB per session | Average |
| CPU Usage | < 10% per session | Average |
| Accuracy | > 95% (English) | WER |
| Concurrent Sessions | 100+ | Peak load |

## Security Considerations

- **Audio Data**: Encrypt in transit (WSS), optional at-rest encryption
- **API Keys**: Store in environment variables, rotate regularly
- **Rate Limiting**: Per-session and per-user limits
- **Privacy**: Configurable data retention, GDPR compliance
- **Authentication**: JWT tokens for production
- **Audit Logging**: Track all audio sessions and transcriptions

## Cost Analysis

### OpenAI Whisper API (Phase 1)

- **Rate**: $0.006 per minute
- **100 hours/month**: $36/month
- **1000 hours/month**: $360/month

### Self-hosted (Phase 2)

- **Infrastructure**: $50-200/month (CPU/GPU instance)
- **Maintenance**: ~4 hours/month
- **Break-even**: ~100-200 hours/month

### Rustler NIF (Phase 3)

- **Zero operational costs** (runs in BEAM)
- **Development**: ~40 hours (one-time)
- **Long-term optimal** for high throughput

## References

- [OpenAI Whisper API](https://platform.openai.com/docs/guides/speech-to-text)
- [whisper.cpp](https://github.com/ggerganov/whisper.cpp)
- [Rustler](https://github.com/rusterlium/rustler)
- [Phoenix Channels](https://hexdocs.pm/phoenix/channels.html)
- [Web Audio API](https://developer.mozilla.org/en-US/docs/Web/API/Web_Audio_API)
- [MediaRecorder API](https://developer.mozilla.org/en-US/docs/Web/API/MediaRecorder)

---

**Document Version**: 1.0  
**Last Updated**: 2025-10-12  
**Status**: Ready for Implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
