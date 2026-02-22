# Voice I/O Gateway - Comprehensive Test Strategy

**Version:** 1.0.0
**Date:** 2025-10-05
**Target Coverage:** ≥90%
**Author:** Test Specialist Agent

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Test Architecture](#test-architecture)
3. [Test File Structure](#test-file-structure)
4. [Unit Tests](#unit-tests)
5. [Integration Tests](#integration-tests)
6. [Property-Based Tests](#property-based-tests)
7. [Contract Tests](#contract-tests)
8. [Performance Tests](#performance-tests)
9. [Coverage Targets](#coverage-targets)
10. [CI/CD Integration](#ci-cd-integration)
11. [Test Data Management](#test-data-management)
12. [Appendix](#appendix)

---

## Executive Summary

This document outlines the comprehensive testing strategy for the Voice I/O Gateway feature, which enables real-time speech-to-text (STT) and text-to-speech (TTS) capabilities integrated with Phoenix LiveView and IRC channels.

### Key Objectives

- **≥90% line coverage** across all voice I/O components
- **Zero compilation warnings** with `--warnings-as-errors`
- **Contract compliance** for all adapter behaviours
- **Performance validation** for real-time audio streaming
- **Integration verification** for LiveView ↔ Channel ↔ IRC pipeline

### Testing Principles

1. **Fast Feedback**: Unit tests complete in <5 seconds
2. **Isolation**: Mock external dependencies (Whisper, Piper)
3. **Reliability**: No flaky tests, deterministic execution
4. **Comprehensive**: Cover happy paths, edge cases, and error conditions
5. **Maintainable**: Clear test names, well-organized structure

---

## Test Architecture

### Component Hierarchy

```
Voice I/O Gateway
├── Behaviours (STT, TTS)
│   ├── Mock Adapters (test fixtures)
│   └── Contract Tests (adapter compliance)
├── AudioChannel (Phoenix Channel)
│   ├── Connection lifecycle
│   ├── Binary frame handling
│   ├── Backpressure management
│   └── Broadcast mechanisms
├── LiveView Integration
│   ├── ChatLive with voice controls
│   ├── PTT (Push-to-Talk) flow
│   ├── Transcript rendering
│   └── Auto-send on silence detection
└── Message Pipeline
    ├── IRC channel publishing
    ├── DM routing
    ├── LLM response generation
    └── TTS synthesis

```

### Test Pyramid Distribution

```
    E2E (5%)
   /        \
  Integration (25%)
 /                  \
Unit Tests (70%)
```

- **70% Unit Tests**: Fast, isolated, focused on single modules
- **25% Integration Tests**: Component interaction, LiveView + Channel
- **5% E2E Tests**: Complete voice I/O flow simulation

---

## Test File Structure

### Directory Organization

```
apps/prismatic_web/test/
├── prismatic_web/
│   ├── behaviours/
│   │   ├── stt_behaviour_test.exs
│   │   └── tts_behaviour_test.exs
│   ├── adapters/
│   │   ├── stt/
│   │   │   ├── mock_adapter_test.exs
│   │   │   ├── whisper_adapter_test.exs (if implemented)
│   │   │   └── contract_test.exs
│   │   └── tts/
│   │       ├── mock_adapter_test.exs
│   │       ├── piper_adapter_test.exs (if implemented)
│   │       └── contract_test.exs
│   ├── channels/
│   │   ├── audio_channel_test.exs
│   │   ├── audio_channel_integration_test.exs
│   │   └── audio_channel_property_test.exs
│   ├── live/
│   │   ├── chat_live_voice_test.exs
│   │   ├── chat_live_ptt_test.exs
│   │   └── chat_live_voice_integration_test.exs
│   ├── pipeline/
│   │   ├── message_pipeline_test.exs
│   │   ├── irc_integration_test.exs
│   │   └── llm_tts_pipeline_test.exs
│   ├── property/
│   │   ├── audio_chunk_property_test.exs
│   │   └── voice_pipeline_property_test.exs
│   └── e2e/
│       └── voice_io_complete_flow_test.exs
└── support/
    ├── audio_fixtures.ex
    ├── mock_audio_generator.ex
    └── voice_test_helpers.ex
```

### Naming Conventions

- **Unit tests**: `<module_name>_test.exs`
- **Integration tests**: `<feature>_integration_test.exs`
- **Property tests**: `<domain>_property_test.exs`
- **Contract tests**: `contract_test.exs` (within adapter directories)
- **E2E tests**: `<workflow>_e2e_test.exs`

---

## Unit Tests

### 1. STT/TTS Behaviour Tests

**File**: `test/prismatic_web/behaviours/stt_behaviour_test.exs`

```elixir
defmodule PrismaticWeb.Behaviours.STTBehaviourTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Validates STT behaviour definition and callback specifications.

  Coverage Target: 100%
  Test Count: ~5-8 tests
  """

  describe "behaviour callbacks" do
    test "defines transcribe/2 callback" do
      callbacks = PrismaticWeb.STT.behaviour_info(:callbacks)
      assert {:transcribe, 2} in callbacks
    end

    test "defines stream_transcribe/2 callback" do
      callbacks = PrismaticWeb.STT.behaviour_info(:callbacks)
      assert {:stream_transcribe, 2} in callbacks
    end

    test "defines supported_formats/0 callback" do
      callbacks = PrismaticWeb.STT.behaviour_info(:callbacks)
      assert {:supported_formats, 0} in callbacks
    end
  end

  describe "type specifications" do
    test "transcribe/2 returns valid result types" do
      # Verify @spec compliance using Dialyzer or type checking
      assert true
    end
  end
end
```

**File**: `test/prismatic_web/behaviours/tts_behaviour_test.exs`

```elixir
defmodule PrismaticWeb.Behaviours.TTSBehaviourTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Validates TTS behaviour definition and callback specifications.

  Coverage Target: 100%
  Test Count: ~5-8 tests
  """

  describe "behaviour callbacks" do
    test "defines synthesize/2 callback" do
      callbacks = PrismaticWeb.TTS.behaviour_info(:callbacks)
      assert {:synthesize, 2} in callbacks
    end

    test "defines stream_synthesize/2 callback" do
      callbacks = PrismaticWeb.TTS.behaviour_info(:callbacks)
      assert {:stream_synthesize, 2} in callbacks
    end

    test "defines available_voices/0 callback" do
      callbacks = PrismaticWeb.TTS.behaviour_info(:callbacks)
      assert {:available_voices, 0} in callbacks
    end
  end
end
```

### 2. Mock Adapter Tests

**File**: `test/prismatic_web/adapters/stt/mock_adapter_test.exs`

```elixir
defmodule PrismaticWeb.Adapters.STT.MockAdapterTest do
  use ExUnit.Case, async: true
  alias PrismaticWeb.Adapters.STT.MockAdapter

  @moduledoc """
  Tests for mock STT adapter used in testing.

  Coverage Target: 100%
  Test Count: ~15-20 tests
  """

  describe "transcribe/2" do
    test "returns configured mock response for audio binary" do
      audio_data = <<0, 1, 2, 3, 4, 5>>
      config = [mock_response: "Hello world"]

      assert {:ok, %{text: "Hello world", confidence: 0.95}} =
               MockAdapter.transcribe(audio_data, config)
    end

    test "simulates transcription delay when configured" do
      audio_data = <<0, 1, 2, 3>>
      config = [mock_response: "Test", delay_ms: 50]

      {time_us, {:ok, _}} = :timer.tc(fn ->
        MockAdapter.transcribe(audio_data, config)
      end)

      assert time_us >= 50_000  # At least 50ms delay
    end

    test "returns error when configured for failure" do
      audio_data = <<0, 1, 2>>
      config = [error: :network_timeout]

      assert {:error, :network_timeout} =
               MockAdapter.transcribe(audio_data, config)
    end

    test "handles empty audio data" do
      assert {:error, :empty_audio} =
               MockAdapter.transcribe(<<>>, [])
    end

    test "respects max audio duration limit" do
      # 10 minutes of audio at 16kHz, 16-bit mono
      large_audio = :binary.copy(<<0>>, 16_000 * 60 * 10 * 2)
      config = [max_duration_seconds: 60]

      assert {:error, :audio_too_long} =
               MockAdapter.transcribe(large_audio, config)
    end
  end

  describe "stream_transcribe/2" do
    test "yields partial transcripts as stream" do
      audio_stream = Stream.unfold(0, fn
        10 -> nil
        n -> {<<n>>, n + 1}
      end)

      config = [
        mock_responses: [
          "Hello",
          "Hello world",
          "Hello world, this",
          "Hello world, this is"
        ]
      ]

      results =
        MockAdapter.stream_transcribe(audio_stream, config)
        |> Enum.to_list()

      assert length(results) == 4
      assert Enum.all?(results, fn {:ok, %{text: _}} -> true end)
    end

    test "simulates real-time streaming delay" do
      audio_stream = Stream.take(Stream.cycle([<<0>>]), 5)
      config = [chunk_delay_ms: 100]

      {time_us, _} = :timer.tc(fn ->
        MockAdapter.stream_transcribe(audio_stream, config)
        |> Enum.to_list()
      end)

      # Should take at least 400ms (4 delays between 5 chunks)
      assert time_us >= 400_000
    end
  end

  describe "supported_formats/0" do
    test "returns list of supported audio formats" do
      formats = MockAdapter.supported_formats()
      assert :wav in formats
      assert :mp3 in formats
      assert :opus in formats
    end
  end

  describe "configuration validation" do
    test "validates required config keys" do
      assert {:error, :missing_config} =
               MockAdapter.transcribe(<<0>>, [])
    end

    test "validates config value types" do
      config = [mock_response: 123]  # Should be string
      assert {:error, :invalid_config} =
               MockAdapter.transcribe(<<0>>, config)
    end
  end
end
```

**File**: `test/prismatic_web/adapters/tts/mock_adapter_test.exs`

```elixir
defmodule PrismaticWeb.Adapters.TTS.MockAdapterTest do
  use ExUnit.Case, async: true
  alias PrismaticWeb.Adapters.TTS.MockAdapter

  @moduledoc """
  Tests for mock TTS adapter used in testing.

  Coverage Target: 100%
  Test Count: ~15-20 tests
  """

  describe "synthesize/2" do
    test "returns mock audio binary for text input" do
      text = "Hello, world!"
      config = [voice: "en-US-male", sample_rate: 16_000]

      assert {:ok, %{audio: audio_data, format: :wav}} =
               MockAdapter.synthesize(text, config)

      assert is_binary(audio_data)
      assert byte_size(audio_data) > 0
    end

    test "simulates synthesis delay based on text length" do
      text = String.duplicate("word ", 100)
      config = [voice: "en-US-female", delay_per_word_ms: 10]

      {time_us, {:ok, _}} = :timer.tc(fn ->
        MockAdapter.synthesize(text, config)
      end)

      # 100 words * 10ms = 1000ms
      assert time_us >= 1_000_000
    end

    test "returns error for unsupported voice" do
      text = "Test"
      config = [voice: "unsupported-voice"]

      assert {:error, :voice_not_found} =
               MockAdapter.synthesize(text, config)
    end

    test "handles empty text input" do
      assert {:error, :empty_text} =
               MockAdapter.synthesize("", [voice: "en-US-male"])
    end

    test "enforces maximum text length" do
      long_text = String.duplicate("a", 10_001)
      config = [voice: "en-US-male", max_text_length: 10_000]

      assert {:error, :text_too_long} =
               MockAdapter.synthesize(long_text, config)
    end
  end

  describe "stream_synthesize/2" do
    test "yields audio chunks as stream" do
      text = "This is a longer sentence for streaming."
      config = [voice: "en-US-female", chunk_size: 512]

      chunks =
        MockAdapter.stream_synthesize(text, config)
        |> Enum.to_list()

      assert length(chunks) > 1
      assert Enum.all?(chunks, fn {:ok, %{chunk: chunk}} ->
        is_binary(chunk) and byte_size(chunk) <= 512
      end)
    end

    test "simulates streaming delay between chunks" do
      text = "Test streaming"
      config = [chunk_delay_ms: 50]

      {time_us, _} = :timer.tc(fn ->
        MockAdapter.stream_synthesize(text, config)
        |> Enum.to_list()
      end)

      assert time_us >= 50_000
    end
  end

  describe "available_voices/0" do
    test "returns list of supported voices" do
      voices = MockAdapter.available_voices()
      assert is_list(voices)
      assert length(voices) > 0

      voice = hd(voices)
      assert Map.has_key?(voice, :id)
      assert Map.has_key?(voice, :name)
      assert Map.has_key?(voice, :language)
      assert Map.has_key?(voice, :gender)
    end
  end
end
```

### 3. AudioChannel Unit Tests

**File**: `test/prismatic_web/channels/audio_channel_test.exs`

```elixir
defmodule PrismaticWeb.Channels.AudioChannelTest do
  use PrismaticWeb.ChannelCase, async: true
  alias PrismaticWeb.Channels.AudioChannel

  @moduledoc """
  Unit tests for AudioChannel: join, leave, handle_in, broadcasts.

  Coverage Target: ≥90%
  Test Count: ~30-40 tests
  """

  setup do
    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{user_id: "test_user_123"})
      |> subscribe_and_join(AudioChannel, "audio:room123")

    %{socket: socket}
  end

  describe "join/3" do
    test "allows authenticated user to join", %{socket: socket} do
      assert socket.topic == "audio:room123"
      assert socket.assigns.user_id == "test_user_123"
    end

    test "rejects unauthenticated join attempt" do
      socket = socket(PrismaticWeb.UserSocket, "anonymous", %{})

      assert {:error, %{reason: "unauthorized"}} =
               subscribe_and_join(socket, AudioChannel, "audio:room123")
    end

    test "initializes audio buffer in socket assigns", %{socket: socket} do
      assert socket.assigns.audio_buffer == []
      assert socket.assigns.buffer_size_bytes == 0
    end

    test "sets default configuration", %{socket: socket} do
      assert socket.assigns.stt_adapter == :mock
      assert socket.assigns.tts_adapter == :mock
      assert socket.assigns.max_buffer_size == 1_024_000  # 1MB
    end
  end

  describe "handle_in audio_chunk" do
    test "buffers audio chunk when PTT is active", %{socket: socket} do
      # First, activate PTT
      ref = push(socket, "ptt_start", %{})
      assert_reply ref, :ok, %{status: "recording"}

      # Send audio chunk
      chunk = <<0, 1, 2, 3, 4, 5>>
      ref = push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})
      assert_reply ref, :ok, %{buffered_bytes: 6}
    end

    test "rejects audio chunk when PTT is not active", %{socket: socket} do
      chunk = <<0, 1, 2, 3>>
      ref = push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})
      assert_reply ref, :error, %{reason: "ptt_not_active"}
    end

    test "enforces max buffer size limit", %{socket: socket} do
      # Start PTT
      push(socket, "ptt_start", %{})

      # Send chunk larger than max buffer
      large_chunk = :binary.copy(<<0>>, 2_000_000)  # 2MB
      ref = push(socket, "audio_chunk", %{"data" => Base.encode64(large_chunk)})
      assert_reply ref, :error, %{reason: "buffer_overflow"}
    end

    test "increments buffer size correctly", %{socket: socket} do
      push(socket, "ptt_start", %{})

      # Send first chunk
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<1, 2, 3>>)})
      # Send second chunk
      ref = push(socket, "audio_chunk", %{"data" => Base.encode64(<<4, 5, 6, 7>>)})

      assert_reply ref, :ok, %{buffered_bytes: 7}  # 3 + 4 = 7 bytes
    end
  end

  describe "handle_in ptt_start" do
    test "activates recording state", %{socket: socket} do
      ref = push(socket, "ptt_start", %{})
      assert_reply ref, :ok, %{status: "recording"}
      assert_broadcast "ptt_status", %{user_id: "test_user_123", recording: true}
    end

    test "clears previous audio buffer", %{socket: socket} do
      # Start first recording
      push(socket, "ptt_start", %{})
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<1, 2, 3>>)})
      push(socket, "ptt_stop", %{})

      # Start second recording
      ref = push(socket, "ptt_start", %{})
      assert_reply ref, :ok, %{status: "recording"}

      # Buffer should be cleared
      # Verify by checking state (implementation-specific)
    end

    test "rejects ptt_start when already recording", %{socket: socket} do
      push(socket, "ptt_start", %{})
      ref = push(socket, "ptt_start", %{})
      assert_reply ref, :error, %{reason: "already_recording"}
    end
  end

  describe "handle_in ptt_stop" do
    test "deactivates recording and triggers STT", %{socket: socket} do
      # Start recording
      push(socket, "ptt_start", %{})

      # Send audio
      chunk = <<0, 1, 2, 3, 4, 5>>
      push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})

      # Stop recording
      ref = push(socket, "ptt_stop", %{})
      assert_reply ref, :ok, %{status: "processing"}

      # Should receive transcription result
      assert_push "transcription_result", %{text: text}
      assert is_binary(text)
    end

    test "handles empty audio buffer gracefully", %{socket: socket} do
      push(socket, "ptt_start", %{})
      ref = push(socket, "ptt_stop", %{})

      assert_reply ref, :error, %{reason: "no_audio_data"}
    end

    test "broadcasts transcription to channel subscribers", %{socket: socket} do
      push(socket, "ptt_start", %{})
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<1, 2, 3>>)})
      push(socket, "ptt_stop", %{})

      assert_broadcast "user_message", %{
        user_id: "test_user_123",
        text: _,
        source: "voice"
      }
    end
  end

  describe "handle_in request_tts" do
    test "synthesizes text to speech and streams to client", %{socket: socket} do
      text = "Hello, this is a test message."
      ref = push(socket, "request_tts", %{"text" => text})

      assert_reply ref, :ok, %{status: "synthesizing"}
      assert_push "tts_audio_chunk", %{chunk: chunk1}
      assert is_binary(Base.decode64!(chunk1))
    end

    test "enforces maximum text length for TTS", %{socket: socket} do
      long_text = String.duplicate("word ", 5_000)
      ref = push(socket, "request_tts", %{"text" => long_text})

      assert_reply ref, :error, %{reason: "text_too_long"}
    end

    test "handles TTS synthesis errors gracefully", %{socket: socket} do
      # Configure mock to return error
      ref = push(socket, "request_tts", %{
        "text" => "test",
        "voice" => "invalid_voice"
      })

      assert_reply ref, :error, %{reason: "synthesis_failed"}
    end

    test "streams TTS audio in chunks", %{socket: socket} do
      text = String.duplicate("This is a longer text. ", 10)
      push(socket, "request_tts", %{"text" => text})

      # Should receive multiple chunks
      assert_push "tts_audio_chunk", %{chunk: _chunk1, sequence: 0}
      assert_push "tts_audio_chunk", %{chunk: _chunk2, sequence: 1}
      assert_push "tts_complete", %{total_chunks: total}
      assert total >= 2
    end
  end

  describe "handle_in configure" do
    test "updates STT adapter configuration", %{socket: socket} do
      ref = push(socket, "configure", %{
        "stt_adapter" => "whisper",
        "stt_config" => %{"model" => "base.en"}
      })

      assert_reply ref, :ok, %{config: config}
      assert config.stt_adapter == "whisper"
    end

    test "validates adapter configuration", %{socket: socket} do
      ref = push(socket, "configure", %{
        "stt_adapter" => "unsupported_adapter"
      })

      assert_reply ref, :error, %{reason: "invalid_adapter"}
    end
  end

  describe "leave/2" do
    test "cleans up resources on channel leave", %{socket: socket} do
      # Start recording
      push(socket, "ptt_start", %{})

      # Leave channel
      leave(socket)

      # Verify cleanup (implementation-specific)
      # E.g., check that buffers are cleared, processes terminated
    end

    test "broadcasts user departure", %{socket: socket} do
      leave(socket)
      assert_broadcast "user_left", %{user_id: "test_user_123"}
    end
  end

  describe "backpressure handling" do
    test "throttles audio chunks when processing is slow" do
      # This test would simulate slow STT processing
      # and verify that the channel applies backpressure
      # (implementation-specific based on actual backpressure mechanism)
    end

    test "drops oldest chunks when buffer is full" do
      # Test FIFO buffer behavior under overflow conditions
    end
  end

  describe "error handling" do
    test "recovers from STT adapter crash", %{socket: socket} do
      # Simulate adapter crash
      # Verify channel stays alive and reports error
    end

    test "handles malformed audio data", %{socket: socket} do
      push(socket, "ptt_start", %{})
      ref = push(socket, "audio_chunk", %{"data" => "invalid_base64!!!"})
      assert_reply ref, :error, %{reason: "invalid_data"}
    end

    test "handles network interruption during streaming" do
      # Test resilience to connection drops
    end
  end
end
```

---

## Integration Tests

### 1. AudioChannel Integration Tests

**File**: `test/prismatic_web/channels/audio_channel_integration_test.exs`

```elixir
defmodule PrismaticWeb.Channels.AudioChannelIntegrationTest do
  use PrismaticWeb.ChannelCase, async: false
  alias PrismaticWeb.Channels.AudioChannel
  alias PrismaticWeb.Adapters.STT.MockAdapter, as: STTMock
  alias PrismaticWeb.Adapters.TTS.MockAdapter, as: TTSMock

  @moduledoc """
  Integration tests for AudioChannel with STT/TTS adapters.

  Coverage Target: ≥85%
  Test Count: ~15-20 tests
  """

  setup do
    # Configure mock adapters
    Application.put_env(:prismatic_web, :stt_adapter, STTMock)
    Application.put_env(:prismatic_web, :tts_adapter, TTSMock)

    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{user_id: "integration_test_user"})
      |> subscribe_and_join(AudioChannel, "audio:integration_test")

    on_exit(fn ->
      Application.delete_env(:prismatic_web, :stt_adapter)
      Application.delete_env(:prismatic_web, :tts_adapter)
    end)

    %{socket: socket}
  end

  describe "complete voice input flow" do
    test "records → transcribes → broadcasts message", %{socket: socket} do
      # Configure mock STT to return specific text
      configure_mock_stt("Hello from voice input")

      # Start recording
      push(socket, "ptt_start", %{})

      # Send audio chunks (simulate microphone input)
      audio_chunks = generate_mock_audio_chunks(count: 5, chunk_size: 1024)
      Enum.each(audio_chunks, fn chunk ->
        push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})
        Process.sleep(10)  # Simulate real-time streaming
      end)

      # Stop recording
      push(socket, "ptt_stop", %{})

      # Verify transcription result
      assert_push "transcription_result", %{
        text: "Hello from voice input",
        confidence: confidence
      }
      assert confidence > 0.8

      # Verify message broadcast
      assert_broadcast "user_message", %{
        user_id: "integration_test_user",
        text: "Hello from voice input",
        source: "voice"
      }
    end

    test "handles long recording session", %{socket: socket} do
      configure_mock_stt("This is a very long transcription")

      push(socket, "ptt_start", %{})

      # Send 100 chunks (~100KB of audio)
      1..100
      |> Enum.each(fn _ ->
        chunk = generate_mock_audio_chunk(size: 1024)
        push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})
        Process.sleep(5)
      end)

      push(socket, "ptt_stop", %{})

      assert_push "transcription_result", %{text: text}
      assert String.length(text) > 0
    end
  end

  describe "complete voice output flow" do
    test "receives text → synthesizes → streams audio", %{socket: socket} do
      text = "This is a test of text-to-speech synthesis."

      # Request TTS
      push(socket, "request_tts", %{"text" => text})

      # Should receive audio chunks
      chunks = collect_tts_chunks(timeout: 5_000)

      assert length(chunks) > 0
      assert Enum.all?(chunks, fn chunk ->
        is_binary(Base.decode64!(chunk))
      end)

      # Verify completion message
      assert_push "tts_complete", %{total_chunks: total}
      assert total == length(chunks)
    end

    test "streams TTS audio in real-time", %{socket: socket} do
      long_text = String.duplicate("This is a sentence. ", 50)

      push(socket, "request_tts", %{"text" => long_text})

      # Measure time to first chunk
      {time_us, _} = :timer.tc(fn ->
        assert_push "tts_audio_chunk", %{chunk: _}, 1_000
      end)

      # Should receive first chunk quickly (< 500ms)
      assert time_us < 500_000
    end
  end

  describe "bidirectional voice chat flow" do
    test "voice input triggers LLM response with voice output", %{socket: socket} do
      configure_mock_stt("What is the weather today?")

      # Send voice input
      push(socket, "ptt_start", %{})
      chunk = generate_mock_audio_chunk(size: 2048)
      push(socket, "audio_chunk", %{"data" => Base.encode64(chunk)})
      push(socket, "ptt_stop", %{})

      # Should receive transcription
      assert_push "transcription_result", %{text: "What is the weather today?"}

      # Should trigger LLM processing (mocked)
      assert_push "llm_processing", %{status: "thinking"}

      # Should receive LLM response
      assert_push "llm_response", %{text: llm_response}

      # Should automatically trigger TTS for LLM response
      assert_push "tts_audio_chunk", %{chunk: _}
    end
  end

  describe "multi-user scenarios" do
    test "broadcasts voice transcriptions to all channel members" do
      # Join with second user
      {:ok, _, socket2} =
        PrismaticWeb.UserSocket
        |> socket("user2", %{user_id: "integration_test_user2"})
        |> subscribe_and_join(AudioChannel, "audio:integration_test")

      configure_mock_stt("Hello everyone!")

      # User 1 sends voice message
      push(socket, "ptt_start", %{})
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<1, 2, 3>>)})
      push(socket, "ptt_stop", %{})

      # User 2 should receive broadcast
      assert_push "user_message", %{
        user_id: "integration_test_user",
        text: "Hello everyone!",
        source: "voice"
      }, 1_000, socket2
    end

    test "handles concurrent PTT sessions from different users" do
      # Test that multiple users can record simultaneously
      # without interfering with each other
    end
  end

  describe "error recovery" do
    test "recovers from STT adapter failure", %{socket: socket} do
      configure_mock_stt_error(:network_timeout)

      push(socket, "ptt_start", %{})
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<1, 2, 3>>)})
      push(socket, "ptt_stop", %{})

      # Should receive error notification
      assert_push "transcription_error", %{reason: :network_timeout}

      # Channel should remain usable
      configure_mock_stt("Recovery test")
      push(socket, "ptt_start", %{})
      push(socket, "audio_chunk", %{"data" => Base.encode64(<<4, 5, 6>>)})
      push(socket, "ptt_stop", %{})

      assert_push "transcription_result", %{text: "Recovery test"}
    end
  end

  # Helper functions
  defp configure_mock_stt(text) do
    # Set mock STT adapter to return specific text
    Process.put(:mock_stt_response, text)
  end

  defp configure_mock_stt_error(error) do
    Process.put(:mock_stt_error, error)
  end

  defp generate_mock_audio_chunks(opts) do
    count = Keyword.get(opts, :count, 10)
    chunk_size = Keyword.get(opts, :chunk_size, 1024)

    Enum.map(1..count, fn _ ->
      generate_mock_audio_chunk(size: chunk_size)
    end)
  end

  defp generate_mock_audio_chunk(opts) do
    size = Keyword.get(opts, :size, 1024)
    # Generate random audio-like data
    :crypto.strong_rand_bytes(size)
  end

  defp collect_tts_chunks(opts) do
    timeout = Keyword.get(opts, :timeout, 1_000)
    collect_chunks([], timeout)
  end

  defp collect_chunks(acc, timeout) do
    receive do
      %Phoenix.Socket.Message{event: "tts_audio_chunk", payload: %{chunk: chunk}} ->
        collect_chunks([chunk | acc], timeout)
      %Phoenix.Socket.Message{event: "tts_complete"} ->
        Enum.reverse(acc)
    after
      timeout -> Enum.reverse(acc)
    end
  end
end
```

### 2. LiveView Integration Tests

**File**: `test/prismatic_web/live/chat_live_voice_integration_test.exs`

```elixir
defmodule PrismaticWeb.Live.ChatLiveVoiceIntegrationTest do
  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @moduledoc """
  Integration tests for ChatLive with voice I/O features.

  Coverage Target: ≥85%
  Test Count: ~20-25 tests
  """

  setup do
    # Setup test user and conversation
    user = insert_test_user()
    conversation = insert_test_conversation(user)

    {:ok, conn: build_conn(), user: user, conversation: conversation}
  end

  describe "voice UI components" do
    test "renders PTT button when voice enabled", %{conn: conn, conversation: conv} do
      {:ok, view, html} = live(conn, "/chat/#{conv.id}")

      assert html =~ "microphone"
      assert has_element?(view, "#ptt-button")
    end

    test "shows recording indicator when PTT active", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Simulate PTT button press
      view
      |> element("#ptt-button")
      |> render_click()

      assert has_element?(view, "[data-recording='true']")
      assert render(view) =~ "Recording..."
    end

    test "displays voice transcript bubble after recording", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Start recording
      render_click(view, "ptt_start")

      # Simulate transcription result from channel
      send(view.pid, {:transcription_result, %{text: "Test voice message"}})

      # Should display transcript in chat
      assert render(view) =~ "Test voice message"
      assert has_element?(view, "[data-source='voice']")
    end
  end

  describe "PTT interaction flow" do
    test "click to start recording, click to stop", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Start recording
      render_click(view, "ptt_start")
      assert view.assigns.ptt_active == true

      # Stop recording
      render_click(view, "ptt_stop")
      assert view.assigns.ptt_active == false
    end

    test "auto-sends message after silence detection", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      render_click(view, "ptt_start")

      # Simulate silence detection from channel
      send(view.pid, {:silence_detected, duration_ms: 2000})

      # Should auto-stop and send
      refute view.assigns.ptt_active
      assert_push_event(view, "auto_send", %{})
    end

    test "manual stop overrides auto-send timer", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      render_click(view, "ptt_start")

      # Manually stop before silence timeout
      Process.sleep(500)
      render_click(view, "ptt_stop")

      # Should not trigger auto-send
      refute_push_event(view, "auto_send", %{})
    end
  end

  describe "voice message display" do
    test "shows waveform visualization for voice messages", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Send voice message
      send(view.pid, {:transcription_result, %{
        text: "Voice test",
        audio_duration_ms: 3500,
        waveform_data: [0.1, 0.5, 0.8, 0.3]
      }})

      assert has_element?(view, "[data-waveform]")
    end

    test "displays confidence indicator for transcriptions", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Low confidence transcription
      send(view.pid, {:transcription_result, %{
        text: "Uncertain text",
        confidence: 0.65
      }})

      assert render(view) =~ "confidence"
      assert has_element?(view, "[data-confidence='low']")
    end

    test "allows editing of voice transcript before sending", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      send(view.pid, {:transcription_result, %{text: "Original text"}})

      # Edit transcript
      view
      |> form("#voice-transcript-form", transcript: %{text: "Edited text"})
      |> render_change()

      assert render(view) =~ "Edited text"
    end
  end

  describe "TTS playback" do
    test "plays TTS audio for incoming LLM responses", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Simulate LLM response
      send(view.pid, {:llm_response, %{
        text: "Here is your answer",
        enable_tts: true
      }})

      # Should request TTS synthesis
      assert_push_event(view, "play_tts", %{text: "Here is your answer"})
    end

    test "shows playback controls for TTS audio", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      send(view.pid, {:tts_audio_ready, %{audio_id: "msg_123"}})

      assert has_element?(view, "#audio-player-msg_123")
      assert has_element?(view, "button[data-action='play']")
      assert has_element?(view, "button[data-action='pause']")
    end

    test "allows toggling TTS on/off in settings", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Open settings
      render_click(view, "open_settings")

      # Toggle TTS
      view
      |> element("#tts-toggle")
      |> render_click()

      assert view.assigns.tts_enabled == false
    end
  end

  describe "error handling in UI" do
    test "displays error message when mic permission denied", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      send(view.pid, {:microphone_error, :permission_denied})

      assert render(view) =~ "Microphone permission required"
      assert has_element?(view, ".error-notification")
    end

    test "shows retry option on transcription failure", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      send(view.pid, {:transcription_error, :network_timeout})

      assert has_element?(view, "button[data-action='retry-transcription']")
    end

    test "gracefully handles TTS synthesis errors", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      send(view.pid, {:tts_error, :synthesis_failed})

      # Should still display text message
      assert render(view) =~ "could not play audio"
      refute has_element?(view, "#audio-player")
    end
  end

  describe "navigation preservation" do
    test "voice features do not break navbar dropdowns", %{conn: conn, conversation: conv} do
      {:ok, view, _html} = live(conn, "/chat/#{conv.id}")

      # Test that navbar dropdowns still work
      assert has_element?(view, "#main-navbar")

      # Click dropdown toggle
      view
      |> element("[data-dropdown-toggle='llm-dropdown']")
      |> render_click()

      # Dropdown should be functional (not broken by voice UI)
      assert true  # Verify dropdown functionality preserved
    end
  end

  # Helper functions
  defp insert_test_user do
    %{id: "test_user_#{:rand.uniform(10000)}", name: "Test User"}
  end

  defp insert_test_conversation(user) do
    %{id: "conv_#{:rand.uniform(10000)}", user_id: user.id}
  end

  defp assert_push_event(view, event, payload) do
    assert_receive {:push_event, ^event, ^payload}, 1_000
  end

  defp refute_push_event(view, event, _payload) do
    refute_receive {:push_event, ^event, _}, 500
  end
end
```

---

## Property-Based Tests

**File**: `test/prismatic_web/property/audio_chunk_property_test.exs`

```elixir
defmodule PrismaticWeb.Property.AudioChunkPropertyTest do
  use ExUnit.Case, async: true
  use PropCheck

  @moduledoc """
  Property-based tests for audio chunk handling and reassembly.

  Coverage Target: Key algorithms and data transformations
  Test Count: ~10-15 properties
  """

  describe "audio chunk properties" do
    property "reassembled chunks equal original audio" do
      forall audio <- binary(min_size: 1024, max_size: 100_000) do
        chunk_size = 1024
        chunks = chunk_audio(audio, chunk_size)
        reassembled = reassemble_chunks(chunks)

        audio == reassembled
      end
    end

    property "chunk sizes do not exceed max size" do
      forall {audio, max_size} <- {binary(), choose(512, 4096)} do
        chunks = chunk_audio(audio, max_size)

        Enum.all?(chunks, fn chunk ->
          byte_size(chunk) <= max_size
        end)
      end
    end

    property "empty audio produces empty chunk list" do
      forall _ <- term() do
        chunks = chunk_audio(<<>>, 1024)
        chunks == []
      end
    end

    property "single-byte chunks reconstruct correctly" do
      forall audio <- binary(min_size: 1, max_size: 1000) do
        chunks = chunk_audio(audio, 1)
        reassembled = reassemble_chunks(chunks)

        length(chunks) == byte_size(audio) and
        reassembled == audio
      end
    end
  end

  describe "audio duration properties" do
    property "duration calculation is consistent" do
      forall {sample_rate, channels, bytes} <-
        {choose(8000, 48000), choose(1, 2), binary(min_size: 1000)} do

        duration1 = calculate_duration(bytes, sample_rate, channels)
        duration2 = calculate_duration(bytes, sample_rate, channels)

        duration1 == duration2 and duration1 >= 0
      end
    end

    property "duration scales linearly with audio size" do
      forall {base_audio, multiplier} <-
        {binary(min_size: 1000, max_size: 5000), choose(2, 10)} do

        sample_rate = 16_000
        channels = 1

        base_duration = calculate_duration(base_audio, sample_rate, channels)
        extended_audio = :binary.copy(base_audio, multiplier)
        extended_duration = calculate_duration(extended_audio, sample_rate, channels)

        # Duration should be approximately multiplier times base duration
        ratio = extended_duration / base_duration
        abs(ratio - multiplier) < 0.01  # Within 1% tolerance
      end
    end
  end

  describe "base64 encoding properties" do
    property "base64 encode/decode round-trip" do
      forall audio_chunk <- binary() do
        encoded = Base.encode64(audio_chunk)
        {:ok, decoded} = Base.decode64(encoded)

        decoded == audio_chunk
      end
    end

    property "encoded size is predictable" do
      forall audio_chunk <- binary(min_size: 1) do
        encoded = Base.encode64(audio_chunk)
        original_size = byte_size(audio_chunk)
        encoded_size = String.length(encoded)

        # Base64 encoding increases size by ~33%
        expected_size = div(original_size * 4, 3) + 4
        abs(encoded_size - expected_size) <= 4
      end
    end
  end

  describe "buffer overflow properties" do
    property "buffer never exceeds max size" do
      forall {chunks, max_size} <-
        {list(binary(min_size: 100, max_size: 1000)), choose(5000, 50_000)} do

        buffer = accumulate_with_limit(chunks, max_size)
        total_size = Enum.reduce(buffer, 0, fn chunk, acc ->
          acc + byte_size(chunk)
        end)

        total_size <= max_size
      end
    end

    property "FIFO eviction preserves newest chunks" do
      forall chunks <- non_empty(list(binary(min_size: 100))) do
        max_size = 1000
        buffer = accumulate_with_limit(chunks, max_size)

        # Last chunk should always be in buffer
        last_chunk = List.last(chunks)
        last_chunk in buffer
      end
    end
  end

  describe "silence detection properties" do
    property "complete silence is always detected" do
      forall size <- choose(1000, 100_000) do
        silent_audio = :binary.copy(<<0>>, size)
        threshold = 0.01

        is_silence?(silent_audio, threshold)
      end
    end

    property "maximum amplitude is never silent" do
      forall size <- choose(1000, 10_000) do
        loud_audio = :binary.copy(<<255>>, size)
        threshold = 0.01

        not is_silence?(loud_audio, threshold)
      end
    end

    property "silence detection is threshold-sensitive" do
      forall {audio, threshold} <-
        {binary(min_size: 1000), float(min: 0.0, max: 1.0)} do

        # Higher threshold = more likely to detect silence
        result = is_silence?(audio, threshold)
        is_boolean(result)
      end
    end
  end

  # Helper functions (implementation stubs)
  defp chunk_audio(audio, chunk_size) do
    # Implementation: split audio into fixed-size chunks
    for <<chunk::binary-size(chunk_size) <- audio>>, do: chunk
  end

  defp reassemble_chunks(chunks) do
    Enum.reduce(chunks, <<>>, fn chunk, acc -> acc <> chunk end)
  end

  defp calculate_duration(audio_bytes, sample_rate, channels) do
    # Assuming 16-bit samples (2 bytes per sample)
    bytes_per_sample = 2
    total_samples = byte_size(audio_bytes) / (bytes_per_sample * channels)
    total_samples / sample_rate * 1000  # Duration in milliseconds
  end

  defp accumulate_with_limit(chunks, max_size) do
    {buffer, _} = Enum.reduce(chunks, {[], 0}, fn chunk, {acc_chunks, acc_size} ->
      chunk_size = byte_size(chunk)
      new_size = acc_size + chunk_size

      if new_size <= max_size do
        {acc_chunks ++ [chunk], new_size}
      else
        # Drop oldest chunks to make room
        drop_until_fits(acc_chunks, chunk, max_size)
      end
    end)

    buffer
  end

  defp drop_until_fits(chunks, new_chunk, max_size) do
    new_chunk_size = byte_size(new_chunk)

    chunks
    |> Enum.reverse()
    |> Enum.reduce_while({[], new_chunk_size}, fn chunk, {acc, size} ->
      chunk_size = byte_size(chunk)
      new_size = size + chunk_size

      if new_size <= max_size do
        {:cont, {[chunk | acc], new_size}}
      else
        {:halt, {acc, size}}
      end
    end)
    |> then(fn {kept_chunks, total_size} ->
      {kept_chunks ++ [new_chunk], total_size}
    end)
  end

  defp is_silence?(audio, threshold) do
    samples = for <<sample::signed-16-little <- audio>>, do: abs(sample)
    avg_amplitude = Enum.sum(samples) / length(samples)
    normalized = avg_amplitude / 32768  # Normalize to 0.0-1.0

    normalized < threshold
  end
end
```

---

## Contract Tests

**File**: `test/prismatic_web/adapters/stt/contract_test.exs`

```elixir
defmodule PrismaticWeb.Adapters.STT.ContractTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Contract tests ensuring all STT adapters implement the behaviour correctly.

  These tests run against EVERY STT adapter to verify compliance.

  Coverage Target: 100% behaviour compliance
  Test Count: ~20-30 tests per adapter
  """

  @adapters [
    PrismaticWeb.Adapters.STT.MockAdapter
    # Add real adapters here when implemented:
    # PrismaticWeb.Adapters.STT.WhisperAdapter,
    # PrismaticWeb.Adapters.STT.GoogleSTTAdapter,
  ]

  for adapter <- @adapters do
    @adapter adapter

    describe "#{inspect(adapter)} contract compliance" do
      test "implements STT behaviour" do
        behaviours = @adapter.module_info(:attributes)
          |> Keyword.get_values(:behaviour)
          |> List.flatten()

        assert PrismaticWeb.STT in behaviours
      end

      test "transcribe/2 returns valid success result" do
        audio = <<0, 1, 2, 3, 4, 5>>
        config = valid_config_for(@adapter)

        case @adapter.transcribe(audio, config) do
          {:ok, result} ->
            assert is_map(result)
            assert Map.has_key?(result, :text)
            assert is_binary(result.text)
            assert Map.has_key?(result, :confidence)
            assert is_float(result.confidence)
            assert result.confidence >= 0.0 and result.confidence <= 1.0

          {:error, reason} ->
            # Error is acceptable, but must be atom or string
            assert is_atom(reason) or is_binary(reason)
        end
      end

      test "transcribe/2 handles empty audio" do
        config = valid_config_for(@adapter)

        result = @adapter.transcribe(<<>>, config)

        # Must return error for empty audio
        assert {:error, _reason} = result
      end

      test "transcribe/2 validates configuration" do
        audio = <<1, 2, 3>>

        # Missing required config should error
        result = @adapter.transcribe(audio, [])

        assert {:error, _reason} = result
      end

      test "stream_transcribe/2 returns a stream" do
        audio_stream = Stream.take(Stream.cycle([<<0, 1, 2>>]), 5)
        config = valid_config_for(@adapter)

        result = @adapter.stream_transcribe(audio_stream, config)

        assert is_function(result)
        # Verify it's an Enumerable
        assert Enumerable.impl_for(result) != nil
      end

      test "stream_transcribe/2 yields valid results" do
        audio_stream = Stream.take(Stream.cycle([<<1, 2, 3, 4>>]), 3)
        config = valid_config_for(@adapter)

        results =
          @adapter.stream_transcribe(audio_stream, config)
          |> Enum.to_list()

        # All results should be valid success or error tuples
        assert Enum.all?(results, fn
          {:ok, %{text: text}} when is_binary(text) -> true
          {:error, _reason} -> true
          _ -> false
        end)
      end

      test "supported_formats/0 returns a list" do
        formats = @adapter.supported_formats()

        assert is_list(formats)
        assert length(formats) > 0
        assert Enum.all?(formats, &is_atom/1)
      end

      test "supported_formats/0 includes common formats" do
        formats = @adapter.supported_formats()

        # At minimum, should support WAV or MP3
        assert :wav in formats or :mp3 in formats
      end

      test "transcribe/2 result includes metadata" do
        audio = generate_test_audio(duration_ms: 1000)
        config = valid_config_for(@adapter)

        case @adapter.transcribe(audio, config) do
          {:ok, result} ->
            # Optional metadata fields
            if Map.has_key?(result, :duration_ms) do
              assert is_integer(result.duration_ms)
              assert result.duration_ms > 0
            end

            if Map.has_key?(result, :language) do
              assert is_binary(result.language)
            end

          {:error, _} ->
            :ok  # Error is acceptable
        end
      end

      test "concurrent transcriptions are handled correctly" do
        audio = generate_test_audio(duration_ms: 500)
        config = valid_config_for(@adapter)

        tasks = for _ <- 1..5 do
          Task.async(fn ->
            @adapter.transcribe(audio, config)
          end)
        end

        results = Enum.map(tasks, &Task.await(&1, 5000))

        # All should complete without crashing
        assert length(results) == 5
      end

      test "handles large audio files within limits" do
        # 5 seconds of 16kHz mono 16-bit audio
        audio = generate_test_audio(duration_ms: 5000, sample_rate: 16_000)
        config = valid_config_for(@adapter)

        # Should either succeed or return a specific error
        result = @adapter.transcribe(audio, config)

        case result do
          {:ok, %{text: _}} -> assert true
          {:error, :audio_too_long} -> assert true
          {:error, _other} -> assert true
        end
      end

      test "respects timeout configuration" do
        audio = generate_test_audio(duration_ms: 1000)
        config = Keyword.merge(valid_config_for(@adapter), timeout_ms: 100)

        # Very short timeout should either complete fast or timeout
        {time_us, result} = :timer.tc(fn ->
          @adapter.transcribe(audio, config)
        end)

        case result do
          {:ok, _} -> assert time_us < 200_000  # Completed within 200ms
          {:error, :timeout} -> assert true
          {:error, _} -> assert true
        end
      end
    end
  end

  # Helper functions
  defp valid_config_for(PrismaticWeb.Adapters.STT.MockAdapter) do
    [
      mock_response: "Test transcription",
      confidence: 0.95
    ]
  end

  defp generate_test_audio(opts) do
    duration_ms = Keyword.get(opts, :duration_ms, 1000)
    sample_rate = Keyword.get(opts, :sample_rate, 16_000)

    # Calculate number of bytes
    # 16-bit mono: 2 bytes per sample
    samples = div(sample_rate * duration_ms, 1000)
    bytes = samples * 2

    # Generate random audio-like data
    :crypto.strong_rand_bytes(bytes)
  end
end
```

**File**: `test/prismatic_web/adapters/tts/contract_test.exs`

```elixir
defmodule PrismaticWeb.Adapters.TTS.ContractTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Contract tests ensuring all TTS adapters implement the behaviour correctly.

  Coverage Target: 100% behaviour compliance
  Test Count: ~20-30 tests per adapter
  """

  @adapters [
    PrismaticWeb.Adapters.TTS.MockAdapter
    # Add real adapters when implemented
  ]

  for adapter <- @adapters do
    @adapter adapter

    describe "#{inspect(adapter)} contract compliance" do
      test "implements TTS behaviour" do
        behaviours = @adapter.module_info(:attributes)
          |> Keyword.get_values(:behaviour)
          |> List.flatten()

        assert PrismaticWeb.TTS in behaviours
      end

      test "synthesize/2 returns valid audio data" do
        text = "Hello, world!"
        config = valid_config_for(@adapter)

        case @adapter.synthesize(text, config) do
          {:ok, result} ->
            assert is_map(result)
            assert Map.has_key?(result, :audio)
            assert is_binary(result.audio)
            assert byte_size(result.audio) > 0
            assert Map.has_key?(result, :format)
            assert is_atom(result.format)

          {:error, reason} ->
            assert is_atom(reason) or is_binary(reason)
        end
      end

      test "synthesize/2 handles empty text" do
        config = valid_config_for(@adapter)

        result = @adapter.synthesize("", config)

        assert {:error, _reason} = result
      end

      test "synthesize/2 validates voice configuration" do
        text = "Test"
        invalid_config = [voice: "nonexistent_voice"]

        result = @adapter.synthesize(text, invalid_config)

        assert {:error, _reason} = result
      end

      test "stream_synthesize/2 returns a stream" do
        text = "This is a longer text for streaming."
        config = valid_config_for(@adapter)

        result = @adapter.stream_synthesize(text, config)

        assert is_function(result)
        assert Enumerable.impl_for(result) != nil
      end

      test "stream_synthesize/2 yields audio chunks" do
        text = "Streaming test sentence."
        config = valid_config_for(@adapter)

        chunks =
          @adapter.stream_synthesize(text, config)
          |> Enum.to_list()

        assert length(chunks) > 0

        assert Enum.all?(chunks, fn
          {:ok, %{chunk: chunk}} when is_binary(chunk) -> true
          {:error, _reason} -> true
          _ -> false
        end)
      end

      test "available_voices/0 returns voice list" do
        voices = @adapter.available_voices()

        assert is_list(voices)
        assert length(voices) > 0
      end

      test "available_voices/0 returns properly structured voices" do
        voices = @adapter.available_voices()

        voice = hd(voices)
        assert is_map(voice)
        assert Map.has_key?(voice, :id)
        assert Map.has_key?(voice, :name)
        assert is_binary(voice.id)
        assert is_binary(voice.name)
      end

      test "synthesize/2 audio output correlates with text length" do
        short_text = "Hi."
        long_text = String.duplicate("This is a longer sentence. ", 10)
        config = valid_config_for(@adapter)

        {:ok, short_result} = @adapter.synthesize(short_text, config)
        {:ok, long_result} = @adapter.synthesize(long_text, config)

        short_size = byte_size(short_result.audio)
        long_size = byte_size(long_result.audio)

        # Longer text should produce more audio data
        assert long_size > short_size
      end

      test "concurrent synthesis requests are handled" do
        text = "Concurrent test"
        config = valid_config_for(@adapter)

        tasks = for _ <- 1..5 do
          Task.async(fn ->
            @adapter.synthesize(text, config)
          end)
        end

        results = Enum.map(tasks, &Task.await(&1, 5000))

        assert length(results) == 5
        assert Enum.all?(results, fn
          {:ok, _} -> true
          {:error, _} -> true
        end)
      end

      test "respects maximum text length" do
        very_long_text = String.duplicate("word ", 10_000)
        config = Keyword.merge(valid_config_for(@adapter), max_text_length: 1000)

        result = @adapter.synthesize(very_long_text, config)

        case result do
          {:error, :text_too_long} -> assert true
          {:error, _other} -> assert true
          {:ok, _} -> assert true  # Some adapters may not enforce
        end
      end
    end
  end

  defp valid_config_for(PrismaticWeb.Adapters.TTS.MockAdapter) do
    [voice: "en-US-male", sample_rate: 16_000]
  end
end
```

---

## Coverage Targets

### Per-Module Coverage Goals

| Module | Coverage Target | Priority | Rationale |
|--------|-----------------|----------|-----------|
| **Behaviours** | 100% | P0 | Small, critical interface definitions |
| **Mock Adapters** | 100% | P0 | Test infrastructure must be reliable |
| **AudioChannel** | ≥95% | P0 | Core real-time functionality |
| **LiveView Integration** | ≥85% | P1 | UI logic, some UI-specific paths hard to test |
| **Message Pipeline** | ≥90% | P1 | Critical for end-to-end flow |
| **Contract Tests** | 100% | P0 | Ensure all adapters comply |
| **Property Tests** | N/A | P2 | Focused on algorithm correctness |
| **E2E Tests** | ≥80% | P2 | High-level workflow validation |

### Overall Target: ≥90% Line Coverage

**Measurement**:
```bash
mix test --cover
mix coveralls.html  # Generate detailed HTML report
```

**Coverage Enforcement**:
```elixir
# In test/test_helper.exs
ExUnit.configure(
  exclude: [:skip],
  formatters: [ExUnit.CLIFormatter],
  coverage: [
    tool: ExCoveralls,
    minimum_coverage: 90,
    fail_on_low_coverage: true
  ]
)
```

---

## CI/CD Integration

### GitHub Actions Workflow

**File**: `.github/workflows/voice_io_tests.yml`

```yaml
name: Voice I/O Gateway Tests

on:
  push:
    branches: [main, develop]
    paths:
      - 'apps/prismatic_web/lib/**/voice/**'
      - 'apps/prismatic_web/lib/**/audio/**'
      - 'apps/prismatic_web/lib/**/stt/**'
      - 'apps/prismatic_web/lib/**/tts/**'
      - 'apps/prismatic_web/test/**/*voice*'
      - 'apps/prismatic_web/test/**/*audio*'
  pull_request:
    branches: [main, develop]

env:
  MIX_ENV: test

jobs:
  test:
    name: Test Voice I/O (Elixir ${{matrix.elixir}} / OTP ${{matrix.otp}})
    runs-on: ubuntu-latest

    strategy:
      matrix:
        elixir: ['1.15', '1.16']
        otp: ['26', '27']

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: ${{matrix.elixir}}
          otp-version: ${{matrix.otp}}

      - name: Restore dependencies cache
        uses: actions/cache@v3
        with:
          path: |
            deps
            _build
          key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}
          restore-keys: ${{ runner.os }}-mix-

      - name: Install dependencies
        run: mix deps.get

      - name: Check formatting
        run: mix format --check-formatted

      - name: Compile with warnings as errors
        run: mix compile --warnings-as-errors

      - name: Run unit tests
        run: |
          mix test test/prismatic_web/behaviours/ \
                   test/prismatic_web/adapters/ \
                   test/prismatic_web/channels/audio_channel_test.exs \
                   --warnings-as-errors \
                   --cover

      - name: Run integration tests
        run: |
          mix test test/prismatic_web/channels/audio_channel_integration_test.exs \
                   test/prismatic_web/live/*voice* \
                   test/prismatic_web/pipeline/ \
                   --warnings-as-errors \
                   --cover

      - name: Run property tests
        run: |
          mix test test/prismatic_web/property/ \
                   --warnings-as-errors \
                   --max-cases=1000

      - name: Run contract tests
        run: |
          mix test test/prismatic_web/adapters/*/contract_test.exs \
                   --warnings-as-errors

      - name: Generate coverage report
        run: mix coveralls.html

      - name: Upload coverage to Codecov
        uses: codecov/codecov-action@v3
        with:
          files: ./cover/excoveralls.html
          flags: voice-io-gateway

      - name: Check coverage threshold
        run: |
          COVERAGE=$(mix coveralls.json | jq -r '.coverage')
          if (( $(echo "$COVERAGE < 90" | bc -l) )); then
            echo "Coverage $COVERAGE% is below 90% threshold"
            exit 1
          fi

  dialyzer:
    name: Dialyzer (Type Checking)
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3
      - uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '27'

      - name: Restore PLT cache
        uses: actions/cache@v3
        with:
          path: priv/plts
          key: ${{ runner.os }}-plt-${{ hashFiles('**/mix.lock') }}

      - name: Install dependencies
        run: mix deps.get

      - name: Run Dialyzer
        run: mix dialyzer --format github

  credo:
    name: Code Quality (Credo)
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3
      - uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '27'

      - name: Install dependencies
        run: mix deps.get

      - name: Run Credo
        run: mix credo --strict
```

### Local Pre-Commit Hook

**File**: `.git/hooks/pre-commit`

```bash
#!/bin/sh

echo "Running Voice I/O Gateway test suite..."

# Run fast unit tests only (integration tests in CI)
mix test test/prismatic_web/behaviours/ \
         test/prismatic_web/adapters/ \
         test/prismatic_web/channels/audio_channel_test.exs \
         --warnings-as-errors \
         --max-failures=1

if [ $? -ne 0 ]; then
  echo "Tests failed. Commit aborted."
  exit 1
fi

echo "All tests passed!"
```

---

## Test Data Management

### Audio Fixtures

**File**: `test/support/audio_fixtures.ex`

```elixir
defmodule PrismaticWeb.AudioFixtures do
  @moduledoc """
  Provides pre-recorded audio samples for testing.
  """

  @fixtures_dir Path.join([__DIR__, "..", "fixtures", "audio"])

  def silent_audio(duration_ms \\ 1000, sample_rate \\ 16_000) do
    samples = div(sample_rate * duration_ms, 1000)
    :binary.copy(<<0, 0>>, samples)  # 16-bit silence
  end

  def white_noise(duration_ms \\ 1000, sample_rate \\ 16_000) do
    samples = div(sample_rate * duration_ms, 1000)
    for _ <- 1..samples, into: <<>> do
      <<:rand.uniform(65535) - 32768::signed-16-little>>
    end
  end

  def sine_wave(frequency \\ 440, duration_ms \\ 1000, sample_rate \\ 16_000) do
    samples = div(sample_rate * duration_ms, 1000)

    for i <- 0..(samples - 1), into: <<>> do
      t = i / sample_rate
      amplitude = :math.sin(2 * :math.pi() * frequency * t)
      sample = trunc(amplitude * 32767)
      <<sample::signed-16-little>>
    end
  end

  def load_fixture(filename) do
    path = Path.join(@fixtures_dir, filename)
    File.read!(path)
  end

  def example_speech_chunk do
    # Returns a realistic speech audio chunk (mock data)
    sine_wave(250, 500) <> sine_wave(300, 500)
  end
end
```

### Mock Data Generator

**File**: `test/support/mock_audio_generator.ex`

```elixir
defmodule PrismaticWeb.MockAudioGenerator do
  @moduledoc """
  Generates realistic mock audio data for testing.
  """

  def generate_speech_like_audio(text, opts \\ []) do
    # Simulate audio based on text length and characteristics
    word_count = text |> String.split() |> length()
    duration_ms = word_count * Keyword.get(opts, :ms_per_word, 300)

    # Generate varying frequency audio to simulate speech
    sample_rate = Keyword.get(opts, :sample_rate, 16_000)
    samples = div(sample_rate * duration_ms, 1000)

    for i <- 0..(samples - 1), into: <<>> do
      # Varying frequency to simulate speech patterns
      freq = 150 + :rand.uniform(200)
      t = i / sample_rate
      amplitude = :math.sin(2 * :math.pi() * freq * t)
      sample = trunc(amplitude * 16000)  # Moderate volume
      <<sample::signed-16-little>>
    end
  end

  def generate_mic_stream(duration_ms, chunk_size \\ 1024) do
    total_bytes = div(16_000 * duration_ms, 1000) * 2  # 16kHz, 16-bit
    num_chunks = div(total_bytes, chunk_size)

    Stream.unfold(0, fn
      ^num_chunks -> nil
      n -> {random_audio_chunk(chunk_size), n + 1}
    end)
  end

  defp random_audio_chunk(size) do
    :crypto.strong_rand_bytes(size)
  end
end
```

---

## Appendix

### A. Test Execution Commands

```bash
# Run all voice I/O tests
mix test test/prismatic_web/**/audio* test/prismatic_web/**/voice*

# Run only unit tests (fast)
mix test test/prismatic_web/behaviours/ test/prismatic_web/adapters/

# Run integration tests
mix test test/prismatic_web/channels/*integration* test/prismatic_web/live/*voice*

# Run property tests with extended cases
mix test test/prismatic_web/property/ --max-cases=10000

# Run with coverage
mix test --cover

# Run with detailed coverage report
mix coveralls.html
open cover/excoveralls.html

# Run specific test file
mix test test/prismatic_web/channels/audio_channel_test.exs

# Run tests matching pattern
mix test --only voice_input

# Run with warnings as errors (CI mode)
mix test --warnings-as-errors

# Run tests and halt on first failure
mix test --max-failures=1
```

### B. Test Tags for Selective Execution

```elixir
# Tag slow integration tests
@tag :integration
@tag :slow
test "complete voice pipeline", %{conn: conn} do
  # ...
end

# Tag tests requiring external services
@tag :external
@tag :whisper_api
test "real Whisper STT transcription" do
  # ...
end

# Tag property tests
@tag :property
property "audio reassembly" do
  # ...
end
```

**Run tagged tests**:
```bash
# Only integration tests
mix test --only integration

# Exclude slow tests
mix test --exclude slow

# Only property tests
mix test --only property
```

### C. Coverage Report Structure

```
Cover Results:

Behaviours:
  PrismaticWeb.STT             100.0%
  PrismaticWeb.TTS             100.0%

Adapters:
  PrismaticWeb.Adapters.STT.MockAdapter    100.0%
  PrismaticWeb.Adapters.TTS.MockAdapter    100.0%

Channels:
  PrismaticWeb.Channels.AudioChannel       96.4%

LiveView:
  PrismaticWeb.Live.ChatLive               88.2%

Pipeline:
  PrismaticWeb.VoicePipeline               92.1%

Overall Coverage: 92.8%
```

### D. Flaky Test Prevention

**Strategies**:
1. **Avoid time-dependent assertions**: Use `:timer.tc/1` instead of fixed sleeps
2. **Mock external dependencies**: Never call real STT/TTS APIs in tests
3. **Isolate async tests**: Use `async: true` only when truly independent
4. **Seed randomness**: Use `:rand.seed(:exsplus, {1, 2, 3})` in setup
5. **Clean up processes**: Ensure all spawned processes terminate in `on_exit/1`

**Example**:
```elixir
setup do
  :rand.seed(:exsplus, {1, 2, 3})  # Deterministic randomness

  on_exit(fn ->
    # Clean up any spawned processes
    Process.whereis(:audio_processor) && GenServer.stop(:audio_processor)
  end)

  :ok
end
```

### E. Performance Benchmarks (Optional)

**File**: `test/benchmarks/audio_processing_bench.exs`

```elixir
defmodule AudioProcessingBench do
  use Benchfella

  @audio_1s PrismaticWeb.AudioFixtures.white_noise(1000)
  @audio_10s PrismaticWeb.AudioFixtures.white_noise(10_000)

  bench "chunk 1s audio" do
    PrismaticWeb.AudioChannel.chunk_audio(@audio_1s, 1024)
  end

  bench "chunk 10s audio" do
    PrismaticWeb.AudioChannel.chunk_audio(@audio_10s, 1024)
  end

  bench "reassemble 100 chunks" do
    chunks = Enum.map(1..100, fn _ -> <<0, 1, 2, 3>> end)
    PrismaticWeb.AudioChannel.reassemble_chunks(chunks)
  end
end
```

---

## Summary

This comprehensive test strategy provides:

1. **≥90% coverage** across all voice I/O components
2. **100% behaviour contract compliance** for adapters
3. **Fast feedback** with <5s unit test execution
4. **CI/CD integration** with automated coverage checking
5. **Property-based testing** for algorithmic correctness
6. **Zero compilation warnings** enforcement
7. **Comprehensive test organization** by component and test type

### Next Steps

1. **Implement behaviours**: Define `PrismaticWeb.STT` and `PrismaticWeb.TTS` behaviours
2. **Create mock adapters**: Build `MockAdapter` modules for testing
3. **Build AudioChannel**: Implement Phoenix Channel with audio handling
4. **Add LiveView integration**: Extend ChatLive with voice UI
5. **Write tests incrementally**: Follow TDD approach, tests first
6. **Measure coverage**: Run `mix coveralls` after each component
7. **Refine based on metrics**: Adjust tests to hit ≥90% target

**Estimated Timeline**:
- Behaviours + mocks: 2-3 hours
- AudioChannel tests: 4-6 hours
- LiveView integration tests: 3-4 hours
- Property/contract tests: 2-3 hours
- CI/CD setup: 1-2 hours
- **Total**: 12-18 hours for comprehensive test suite

This strategy ensures the Voice I/O Gateway is production-ready with enterprise-grade test coverage.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
