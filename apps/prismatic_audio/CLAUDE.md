# CLAUDE.md - Prismatic Audio

## Overview

`prismatic_audio` provides audio processing capabilities for the Prismatic Platform, including transcription, audio analysis, and voice-related OSINT features.

## Purpose

- **Audio Transcription** - Speech-to-text conversion
- **Voice Analysis** - Speaker identification and analysis
- **Audio Processing** - Format conversion, noise reduction
- **OSINT Integration** - Audio-based intelligence gathering
- **Metadata Extraction** - Audio file metadata analysis

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticAudio` | Main API |
| `PrismaticAudio.Transcription` | Speech-to-text |
| `PrismaticAudio.Analysis` | Audio analysis |
| `PrismaticAudio.Processing` | Audio manipulation |

## Usage

```elixir
# Transcribe audio file
{:ok, transcript} = PrismaticAudio.transcribe("recording.mp3")

# Analyze audio
{:ok, analysis} = PrismaticAudio.analyze("audio.wav")
# => %{duration: 120.5, sample_rate: 44100, channels: 2}

# Extract metadata
{:ok, meta} = PrismaticAudio.extract_metadata("file.mp3")
```

## Supported Formats

- MP3, WAV, OGG, FLAC
- M4A, AAC, WMA
- WebM audio tracks

## Dependencies

- `prismatic_core` - Core utilities
- External transcription services (configurable)

## Configuration

```elixir
config :prismatic_audio,
  transcription_provider: :whisper,
  default_language: "en",
  temp_dir: "/tmp/prismatic_audio"
```

## Testing

```bash
cd apps/prismatic_audio
mix test
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
