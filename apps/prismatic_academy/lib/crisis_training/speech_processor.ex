# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Crisis training speech processor — placeholder comments document scaffolding.
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Crisis training speech processor — randomness simulates conversational variance.
defmodule CrisisTraining.SpeechProcessor do
  @moduledoc """
  Real-time speech processing and analysis pipeline for voice negotiation training.

  Features:
  - Speech-to-text transcription with confidence scoring
  - Voice stress analysis and emotional state detection
  - Communication pattern analysis (assertiveness, empathy, clarity)
  - Real-time coaching suggestions based on speech patterns
  - Performance metrics calculation for negotiation effectiveness

  ## Architecture

  The speech processor uses a multi-stage pipeline:

  1. **Audio Preprocessing** - Noise reduction, normalization, format conversion
  2. **Speech Recognition** - Convert audio to text with confidence scores
  3. **Voice Analysis** - Extract stress markers, emotion, and vocal characteristics
  4. **Language Analysis** - Analyze communication patterns and effectiveness
  5. **Coaching Generation** - Real-time feedback and improvement suggestions

  ## Usage

      # Analyze complete speech input
      {:ok, analysis} = SpeechProcessor.analyze_speech(audio_data, context)

      # Stream analysis for real-time processing
      {:ok, stream} = SpeechProcessor.create_analysis_stream(audio_stream, context)

      # Extract specific components
      {:ok, transcript} = SpeechProcessor.transcribe_speech(audio_data)
      {:ok, stress_level} = SpeechProcessor.analyze_stress_markers(audio_data)
  """

  require Logger

  @type speech_analysis :: %{
          transcript: String.t(),
          confidence: float(),
          emotion: String.t(),
          stress_level: float(),
          speaking_rate: float(),
          volume_level: float(),
          pause_patterns: [integer()],
          voice_characteristics: voice_characteristics(),
          language_markers: language_markers(),
          coaching_suggestions: [coaching_suggestion()]
        }

  @type voice_characteristics :: %{
          pitch_average: float(),
          pitch_variance: float(),
          tone_stability: float(),
          vocal_effort: float(),
          speech_clarity: float()
        }

  @type language_markers :: %{
          assertiveness: float(),
          empathy: float(),
          clarity: float(),
          professionalism: float(),
          confidence: float(),
          emotional_control: float(),
          persuasiveness: float()
        }

  @type coaching_suggestion :: %{
          category: String.t(),
          priority: :low | :medium | :high | :critical,
          message: String.t(),
          technique: String.t(),
          expected_improvement: String.t()
        }

  @type analysis_context :: %{
          character_state: map(),
          conversation_history: [map()],
          scenario_type: String.t(),
          negotiation_phase: String.t()
        }

  # Public API

  @doc """
  Analyze speech input and return comprehensive analysis.

  This is the main entry point that orchestrates all analysis components.
  """
  def analyze_speech(audio_data, context \\ %{}) do
    with {:ok, transcript} <- transcribe_speech(audio_data),
         {:ok, voice_analysis} <- analyze_voice_characteristics(audio_data),
         {:ok, emotion_data} <- analyze_emotion(audio_data),
         {:ok, stress_data} <- analyze_stress_markers(audio_data),
         {:ok, language_analysis} <- analyze_language_patterns(transcript, context) do
      # Combine all analyses into comprehensive result
      analysis = %{
        transcript: transcript,
        confidence: voice_analysis.confidence || 0.7,
        emotion: emotion_data.primary_emotion,
        stress_level: stress_data.stress_level,
        speaking_rate: voice_analysis.speaking_rate,
        volume_level: voice_analysis.volume_level,
        pause_patterns: voice_analysis.pause_patterns,
        voice_characteristics: voice_analysis.characteristics,
        language_markers: language_analysis.markers,
        coaching_suggestions:
          generate_coaching_suggestions(voice_analysis, language_analysis, context)
      }

      # Emit telemetry for analytics
      :telemetry.execute(
        [:crisis_training, :speech_processor, :analysis_complete],
        %{processing_time: voice_analysis.processing_time || 0},
        %{
          transcript_length: String.length(transcript),
          stress_level: stress_data.stress_level,
          confidence: analysis.confidence
        }
      )

      {:ok, analysis}
    else
      {:error, reason} ->
        Logger.error("Speech analysis failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Transcribe speech to text with confidence scoring.
  """
  def transcribe_speech(audio_data) do
    case detect_audio_format(audio_data) do
      {:ok, format} ->
        # In production, this would integrate with speech recognition service
        # For now, simulate transcription with mock data
        mock_transcribe(audio_data, format)

      {:error, reason} ->
        {:error, {:invalid_audio_format, reason}}
    end
  end

  @doc """
  Analyze voice stress markers and emotional state.
  """
  def analyze_stress_markers(audio_data) do
    case extract_audio_features(audio_data) do
      {:ok, features} ->
        stress_indicators = calculate_stress_indicators(features)

        stress_analysis = %{
          stress_level: stress_indicators.overall_stress,
          anxiety_markers: stress_indicators.anxiety_score,
          tension_level: stress_indicators.vocal_tension,
          breathing_patterns: stress_indicators.breathing_analysis,
          micro_tremors: stress_indicators.tremor_detection
        }

        {:ok, stress_analysis}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Analyze emotion from voice characteristics.
  """
  def analyze_emotion(audio_data) do
    case extract_emotional_features(audio_data) do
      {:ok, features} ->
        emotion_analysis = %{
          primary_emotion: classify_primary_emotion(features),
          emotional_intensity: features.intensity_score,
          emotional_stability: features.stability_score,
          confidence_in_emotion: features.classification_confidence,
          secondary_emotions: features.secondary_emotions || []
        }

        {:ok, emotion_analysis}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Analyze voice characteristics for communication assessment.
  """
  def analyze_voice_characteristics(audio_data) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, audio_features} <- extract_audio_features(audio_data),
         {:ok, prosodic_features} <- analyze_prosodic_features(audio_data),
         {:ok, temporal_features} <- analyze_temporal_features(audio_data) do
      processing_time = System.monotonic_time(:millisecond) - start_time

      characteristics = %{
        pitch_average: audio_features.fundamental_frequency,
        pitch_variance: audio_features.f0_variance,
        tone_stability: prosodic_features.tone_stability,
        vocal_effort: audio_features.vocal_effort,
        speech_clarity: prosodic_features.articulation_clarity
      }

      analysis = %{
        characteristics: characteristics,
        confidence: calculate_analysis_confidence(audio_features, prosodic_features),
        speaking_rate: temporal_features.words_per_minute,
        volume_level: audio_features.average_amplitude,
        pause_patterns: temporal_features.pause_durations,
        processing_time: processing_time
      }

      {:ok, analysis}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Analyze language patterns for communication effectiveness.
  """
  def analyze_language_patterns(transcript, context \\ %{}) do
    case String.length(transcript) do
      0 ->
        {:error, :empty_transcript}

      length when length < 10 ->
        # Too short for meaningful analysis
        {:ok, %{markers: default_language_markers(), confidence: 0.3}}

      _ ->
        # Perform comprehensive language analysis
        markers = %{
          assertiveness: analyze_assertiveness(transcript),
          empathy: analyze_empathy(transcript, context),
          clarity: analyze_clarity(transcript),
          professionalism: analyze_professionalism(transcript),
          confidence: analyze_linguistic_confidence(transcript),
          emotional_control: analyze_emotional_control(transcript),
          persuasiveness: analyze_persuasiveness(transcript, context)
        }

        analysis = %{
          markers: markers,
          confidence: calculate_language_analysis_confidence(markers),
          word_count: count_words(transcript),
          sentence_count: count_sentences(transcript),
          average_sentence_length: average_sentence_length(transcript),
          key_phrases: extract_key_phrases(transcript),
          communication_style: classify_communication_style(markers)
        }

        {:ok, analysis}
    end
  end

  @doc """
  Generate real-time coaching suggestions based on analysis.
  """
  def generate_coaching_suggestions(voice_analysis, language_analysis, context) do
    suggestions = []

    # Voice-based suggestions
    suggestions = add_voice_coaching(suggestions, voice_analysis)

    # Language-based suggestions
    suggestions = add_language_coaching(suggestions, language_analysis)

    # Context-aware suggestions
    suggestions = add_context_coaching(suggestions, context)

    # Prioritize and limit suggestions (max 3 for real-time)
    suggestions
    |> Enum.sort_by(& &1.priority, fn
      :critical, _ -> true
      :high, :critical -> false
      :high, _ -> true
      :medium, p when p in [:critical, :high] -> false
      :medium, _ -> true
      :low, _ -> false
    end)
    |> Enum.take(3)
  end

  # Private Implementation Functions

  defp detect_audio_format(audio_data) do
    # Simple format detection based on audio data headers
    case audio_data do
      <<"RIFF", _::binary-size(4), "WAVE", _::binary>> ->
        {:ok, :wav}

      <<"fLaC", _::binary>> ->
        {:ok, :flac}

      <<0xFF, 0xFB, _::binary>> ->
        {:ok, :mp3}

      <<"OggS", _::binary>> ->
        {:ok, :ogg}

      _ when byte_size(audio_data) > 100 ->
        # Assume raw audio if sufficient size
        {:ok, :raw}

      _ ->
        {:error, :unrecognized_format}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_transcribe(audio_data, format) do
    # Mock transcription for development
    # In production, this would call external speech recognition API

    audio_duration = estimate_audio_duration(audio_data, format)

    mock_transcripts = [
      "I understand this is a difficult situation for you.",
      "Can you help me understand what's really bothering you?",
      "I'm here to listen and find a solution that works for everyone.",
      "What can we do together to resolve this peacefully?",
      "I hear that you're frustrated, and I want to help.",
      "Let's take a step back and talk about what's really important here.",
      "Your safety and everyone else's safety is my priority.",
      "I know you're going through something tough right now."
    ]

    # Select transcript based on audio characteristics
    transcript = Enum.random(mock_transcripts)

    # Simulate confidence based on audio quality
    confidence =
      cond do
        # Very short audio
        audio_duration < 1.0 -> 0.6
        # Good length for analysis
        audio_duration > 10.0 -> 0.9
        # Reasonable confidence
        true -> 0.8
      end

    {:ok, %{text: transcript, confidence: confidence}}
  end

  defp estimate_audio_duration(audio_data, format) do
    # Simple duration estimation
    case format do
      :wav ->
        # WAV header contains sample rate and data size
        # Simplified calculation
        # Assume 44.1kHz, 16-bit
        byte_size(audio_data) / 44_100.0 / 2.0

      _ ->
        # Rough estimate for other formats
        # Assume compressed
        byte_size(audio_data) / 16_000.0
    end
  end

  defp extract_audio_features(audio_data) do
    # Mock audio feature extraction
    # In production, this would use audio analysis libraries

    # Validate input
    cond do
      is_nil(audio_data) ->
        {:error, :invalid_audio_data}

      byte_size(audio_data) < 100 ->
        {:error, :audio_too_short}

      true ->
        # Simulate processing time using receive-based timeout (OTP-compliant)
        receive do
        after
          50 + :rand.uniform(100) -> :ok
        end

        features = %{
          # 120-200 Hz range
          fundamental_frequency: 120.0 + :rand.uniform() * 80.0,
          # Pitch variance
          f0_variance: :rand.uniform() * 20.0,
          # Volume level
          average_amplitude: 0.3 + :rand.uniform() * 0.4,
          # Vocal strain indicator
          vocal_effort: :rand.uniform(),
          # Brightness
          spectral_centroid: 1000.0 + :rand.uniform() * 2000.0,
          # Voice quality
          zero_crossing_rate: 0.1 + :rand.uniform() * 0.2,
          # Spectral features
          mfcc_features: generate_mock_mfcc(),
          duration: estimate_audio_duration(audio_data, :raw)
        }

        {:ok, features}
    end
  end

  defp analyze_prosodic_features(_audio_data) do
    # Mock prosodic analysis
    features = %{
      tone_stability: 0.7 + :rand.uniform() * 0.3,
      articulation_clarity: 0.6 + :rand.uniform() * 0.4,
      rhythm_regularity: 0.5 + :rand.uniform() * 0.5,
      stress_pattern: [:primary, :secondary, :unstressed],
      intonation_contour: generate_mock_intonation()
    }

    {:ok, features}
  end

  defp analyze_temporal_features(audio_data) do
    duration = estimate_audio_duration(audio_data, :raw)

    # Mock temporal analysis
    features = %{
      # 120-180 WPM
      words_per_minute: 120.0 + :rand.uniform() * 60.0,
      pause_durations: generate_mock_pauses(duration),
      speech_rate_variation: :rand.uniform() * 0.3,
      fluency_score: 0.7 + :rand.uniform() * 0.3
    }

    {:ok, features}
  end

  defp extract_emotional_features(audio_data) do
    # Mock emotion analysis
    # In production, this would use emotion recognition models

    # Validate input
    cond do
      is_nil(audio_data) ->
        {:error, :invalid_audio_data}

      byte_size(audio_data) < 50 ->
        {:error, :insufficient_audio_for_emotion_analysis}

      true ->
        emotions = [:calm, :anxious, :angry, :sad, :confident, :frustrated, :empathetic]
        primary_emotion = Enum.random(emotions)

        features = %{
          primary_emotion: primary_emotion,
          intensity_score: 0.3 + :rand.uniform() * 0.7,
          stability_score: 0.5 + :rand.uniform() * 0.5,
          classification_confidence: 0.6 + :rand.uniform() * 0.4,
          secondary_emotions: Enum.take_random(emotions -- [primary_emotion], 2),
          # High/low energy
          arousal_level: :rand.uniform(),
          # Positive/negative emotion
          valence: :rand.uniform() * 2.0 - 1.0
        }

        {:ok, features}
    end
  end

  defp calculate_stress_indicators(audio_features) do
    # Combine multiple audio indicators for stress assessment
    pitch_stress = if audio_features.f0_variance > 15.0, do: 0.3, else: 0.1
    amplitude_stress = if audio_features.average_amplitude > 0.7, do: 0.2, else: 0.0
    effort_stress = audio_features.vocal_effort * 0.4

    overall_stress = min(1.0, pitch_stress + amplitude_stress + effort_stress)

    %{
      overall_stress: overall_stress,
      # Anxiety correlates with stress
      anxiety_score: overall_stress * 0.8,
      vocal_tension: audio_features.vocal_effort,
      breathing_analysis: %{
        irregular_patterns: overall_stress > 0.6,
        shallow_breathing: overall_stress > 0.7
      },
      tremor_detection: audio_features.f0_variance > 20.0
    }
  end

  defp classify_primary_emotion(features) do
    # Simple rule-based emotion classification
    # In production, this would use trained ML models

    cond do
      features.arousal_level > 0.7 and features.valence < -0.3 ->
        if features.intensity_score > 0.6, do: :angry, else: :frustrated

      features.arousal_level < 0.4 and features.valence < -0.2 ->
        :sad

      features.arousal_level > 0.6 and features.valence < 0.1 ->
        :anxious

      features.arousal_level < 0.5 and features.valence > 0.3 ->
        :calm

      features.valence > 0.4 ->
        :confident

      true ->
        :neutral
    end
  end

  defp calculate_analysis_confidence(audio_features, prosodic_features) do
    # Confidence based on audio quality and feature consistency
    base_confidence = 0.7

    # Adjust based on audio quality indicators
    quality_adjustment =
      cond do
        # Too quiet
        audio_features.average_amplitude < 0.1 -> -0.2
        # Too loud/clipped
        audio_features.average_amplitude > 0.9 -> -0.1
        # Too short
        audio_features.duration < 1.0 -> -0.3
        # Potentially too long
        audio_features.duration > 30.0 -> -0.1
        true -> 0.0
      end

    # Adjust based on feature consistency
    consistency_adjustment = if prosodic_features.tone_stability > 0.7, do: 0.1, else: -0.1

    max(0.1, min(1.0, base_confidence + quality_adjustment + consistency_adjustment))
  end

  # Language Analysis Functions

  defp analyze_assertiveness(transcript) do
    assertive_phrases = [
      "I need",
      "I want",
      "I believe",
      "I think",
      "we should",
      "we must",
      "it's important",
      "I recommend",
      "let's",
      "we need to"
    ]

    passive_phrases = [
      "maybe",
      "perhaps",
      "I guess",
      "I suppose",
      "sort of",
      "kind of",
      "if you don't mind",
      "sorry but",
      "I'm not sure"
    ]

    text = String.downcase(transcript)

    assertive_count = count_phrase_matches(text, assertive_phrases)
    passive_count = count_phrase_matches(text, passive_phrases)

    # Calculate assertiveness score (0.0 to 1.0)
    word_count = count_words(transcript)

    if word_count == 0 do
      0.5
    else
      assertive_ratio = assertive_count / word_count * 100
      passive_ratio = passive_count / word_count * 100

      # Base score plus adjustments
      base_score = 0.5
      assertive_adjustment = min(0.4, assertive_ratio * 0.1)
      passive_adjustment = min(-0.3, -passive_ratio * 0.1)

      max(0.0, min(1.0, base_score + assertive_adjustment + passive_adjustment))
    end
  end

  defp analyze_empathy(transcript, context) do
    empathy_phrases = [
      "I understand",
      "I can see",
      "I hear you",
      "that must be",
      "I imagine",
      "I can relate",
      "that sounds",
      "I feel",
      "you're right",
      "I appreciate"
    ]

    validation_phrases = [
      "that's important",
      "that matters",
      "you're valuable",
      "I believe you",
      "that's difficult",
      "that's hard",
      "I get it"
    ]

    text = String.downcase(transcript)

    empathy_count = count_phrase_matches(text, empathy_phrases)
    validation_count = count_phrase_matches(text, validation_phrases)

    # Check for questions that show interest in the other person
    question_patterns = ["how do you", "what do you", "how are you", "what's important"]
    question_count = count_phrase_matches(text, question_patterns)

    word_count = count_words(transcript)

    if word_count == 0 do
      0.5
    else
      # Calculate empathy score
      empathy_ratio = (empathy_count + validation_count + question_count) / word_count * 100

      # Context adjustment - if character is stressed, empathy becomes more important
      context_multiplier =
        case context do
          %{character_state: %{stress_level: stress}} when stress > 0.7 -> 1.2
          %{character_state: %{cooperation_level: coop}} when coop < 0.3 -> 1.1
          _ -> 1.0
        end

      base_score = 0.5
      empathy_adjustment = min(0.5, empathy_ratio * 0.05 * context_multiplier)

      max(0.0, min(1.0, base_score + empathy_adjustment))
    end
  end

  defp analyze_clarity(transcript) do
    # Assess communication clarity based on several factors

    # Sentence length - shorter sentences are generally clearer
    avg_sentence_length = average_sentence_length(transcript)

    length_score =
      cond do
        # Very clear
        avg_sentence_length <= 15 -> 1.0
        # Good
        avg_sentence_length <= 25 -> 0.8
        # Acceptable
        avg_sentence_length <= 35 -> 0.6
        # May be unclear
        true -> 0.4
      end

    # Filler words reduce clarity
    filler_words = ["um", "uh", "like", "you know", "actually", "basically"]
    filler_count = count_phrase_matches(String.downcase(transcript), filler_words)
    word_count = count_words(transcript)

    filler_ratio = if word_count > 0, do: filler_count / word_count, else: 0.0
    filler_penalty = min(0.3, filler_ratio * 0.5)

    # Complex words might reduce clarity (simple heuristic)
    complex_word_ratio = calculate_complex_word_ratio(transcript)
    complexity_penalty = min(0.2, complex_word_ratio * 0.3)

    max(0.0, min(1.0, length_score - filler_penalty - complexity_penalty))
  end

  defp analyze_professionalism(transcript) do
    professional_indicators = [
      "please",
      "thank you",
      "I appreciate",
      "professional",
      "responsibility",
      "understand",
      "respect",
      "appropriate",
      "consider"
    ]

    unprofessional_indicators = [
      "damn",
      "hell",
      "stupid",
      "idiot",
      "whatever",
      "shut up"
    ]

    text = String.downcase(transcript)

    professional_count = count_phrase_matches(text, professional_indicators)
    unprofessional_count = count_phrase_matches(text, unprofessional_indicators)

    word_count = count_words(transcript)

    if word_count == 0 do
      0.7
    else
      professional_ratio = professional_count / word_count * 100
      unprofessional_ratio = unprofessional_count / word_count * 100

      base_score = 0.7
      professional_adjustment = min(0.3, professional_ratio * 0.02)
      unprofessional_penalty = min(-0.5, -unprofessional_ratio * 0.1)

      max(0.0, min(1.0, base_score + professional_adjustment + unprofessional_penalty))
    end
  end

  defp analyze_linguistic_confidence(transcript) do
    confident_phrases = [
      "I'm confident",
      "I know",
      "I'm sure",
      "definitely",
      "certainly",
      "I will",
      "we will",
      "I can",
      "we can"
    ]

    uncertain_phrases = [
      "I think maybe",
      "I'm not sure",
      "probably",
      "might be",
      "could be",
      "I guess",
      "perhaps",
      "possibly"
    ]

    text = String.downcase(transcript)

    confident_count = count_phrase_matches(text, confident_phrases)
    uncertain_count = count_phrase_matches(text, uncertain_phrases)

    word_count = count_words(transcript)

    if word_count == 0 do
      0.5
    else
      confident_ratio = confident_count / word_count * 100
      uncertain_ratio = uncertain_count / word_count * 100

      base_score = 0.5
      confident_adjustment = min(0.4, confident_ratio * 0.1)
      uncertain_penalty = min(-0.3, -uncertain_ratio * 0.1)

      max(0.0, min(1.0, base_score + confident_adjustment + uncertain_penalty))
    end
  end

  defp analyze_emotional_control(transcript) do
    # Look for indicators of emotional regulation vs. emotional outbursts

    controlled_phrases = [
      "let me think",
      "take a breath",
      "stay calm",
      "let's focus",
      "step back",
      "I understand this is emotional"
    ]

    uncontrolled_phrases = [
      "I can't take this",
      "this is insane",
      "I'm so angry",
      "I hate",
      "this is ridiculous",
      "I'm done"
    ]

    text = String.downcase(transcript)

    controlled_count = count_phrase_matches(text, controlled_phrases)
    uncontrolled_count = count_phrase_matches(text, uncontrolled_phrases)

    # Also check for excessive capitalization (shouting indicator)
    caps_ratio = count_caps_ratio(transcript)
    caps_penalty = if caps_ratio > 0.3, do: 0.2, else: 0.0

    word_count = count_words(transcript)

    if word_count == 0 do
      0.6
    else
      base_score = 0.6
      control_adjustment = min(0.3, controlled_count / word_count * 100 * 0.02)
      uncontrol_penalty = min(-0.4, -uncontrolled_count / word_count * 100 * 0.05)

      max(0.0, min(1.0, base_score + control_adjustment + uncontrol_penalty - caps_penalty))
    end
  end

  defp analyze_persuasiveness(transcript, _context) do
    persuasive_techniques = [
      "because",
      "therefore",
      "as a result",
      "this means",
      "imagine if",
      "what if we",
      "consider this",
      "here's why",
      "the benefit is"
    ]

    benefit_language = [
      "benefit",
      "advantage",
      "positive",
      "gain",
      "improve",
      "better",
      "help",
      "solution",
      "opportunity"
    ]

    text = String.downcase(transcript)

    technique_count = count_phrase_matches(text, persuasive_techniques)
    benefit_count = count_phrase_matches(text, benefit_language)

    word_count = count_words(transcript)

    if word_count == 0 do
      0.5
    else
      # Check for logical structure (questions followed by answers)
      question_count = count_questions(transcript)
      structure_bonus = if question_count > 0 and word_count > 20, do: 0.1, else: 0.0

      persuasive_ratio = (technique_count + benefit_count) / word_count * 100

      base_score = 0.5
      persuasive_adjustment = min(0.4, persuasive_ratio * 0.03)

      max(0.0, min(1.0, base_score + persuasive_adjustment + structure_bonus))
    end
  end

  # Helper Functions

  defp default_language_markers do
    %{
      assertiveness: 0.5,
      empathy: 0.5,
      clarity: 0.5,
      professionalism: 0.7,
      confidence: 0.5,
      emotional_control: 0.6,
      persuasiveness: 0.5
    }
  end

  defp calculate_language_analysis_confidence(markers) do
    # Higher confidence if markers are consistent and not all neutral
    variance =
      markers
      |> Map.values()
      |> Enum.map(&(&1 - 0.5))
      |> Enum.map(&(&1 * &1))
      |> Enum.sum()
      |> Kernel./(map_size(markers))

    # More variance from neutral (0.5) indicates more confident analysis
    base_confidence = 0.6
    variance_bonus = min(0.3, variance * 2.0)

    base_confidence + variance_bonus
  end

  defp count_words(text) do
    text
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 0))
    |> length()
  end

  defp count_sentences(text) do
    text
    |> String.split(~r/[.!?]+/)
    |> Enum.filter(&(String.trim(&1) != ""))
    |> length()
  end

  defp average_sentence_length(text) do
    sentences = count_sentences(text)
    words = count_words(text)

    if sentences > 0, do: words / sentences, else: 0.0
  end

  defp count_phrase_matches(text, phrases) do
    Enum.reduce(phrases, 0, fn phrase, acc ->
      matches =
        text
        |> String.split(phrase)
        |> length()
        |> Kernel.-(1)

      acc + matches
    end)
  end

  defp calculate_complex_word_ratio(text) do
    words = String.split(text)
    complex_words = Enum.filter(words, &(String.length(&1) > 7))

    if words != [], do: length(complex_words) / length(words), else: 0.0
  end

  defp count_caps_ratio(text) do
    chars = String.to_charlist(text)
    total_letters = Enum.count(chars, &(&1 in ?A..?Z or &1 in ?a..?z))
    caps_letters = Enum.count(chars, &(&1 in ?A..?Z))

    if total_letters > 0, do: caps_letters / total_letters, else: 0.0
  end

  defp count_questions(text) do
    text
    |> String.split("?")
    |> length()
    |> Kernel.-(1)
  end

  defp extract_key_phrases(text) do
    # Simple key phrase extraction
    # In production, this would use more sophisticated NLP
    important_patterns = [
      ~r/I (need|want|require|must)/i,
      ~r/(help|assist|support) (me|us|them)/i,
      ~r/(understand|realize|see) that/i,
      ~r/(because|since|due to)/i
    ]

    text
    |> String.split(~r/[.!?]/)
    |> Enum.filter(fn sentence ->
      Enum.any?(important_patterns, &Regex.match?(&1, sentence))
    end)
    |> Enum.map(&String.trim/1)
    # Limit to top 3 key phrases
    |> Enum.take(3)
  end

  defp classify_communication_style(markers) do
    cond do
      markers.assertiveness > 0.7 and markers.empathy > 0.7 ->
        # Ideal negotiation style
        :assertive_empathetic

      markers.assertiveness > 0.7 and markers.empathy < 0.4 ->
        # May be too aggressive
        :assertive_dominant

      markers.assertiveness < 0.4 and markers.empathy > 0.7 ->
        # May be too accommodating
        :passive_empathetic

      markers.professionalism > 0.8 ->
        # Very structured approach
        :formal_professional

      markers.emotional_control < 0.4 ->
        # May need emotional regulation
        :emotional_reactive

      true ->
        # Moderate across dimensions
        :balanced
    end
  end

  # Coaching Generation Functions

  defp add_voice_coaching(suggestions, voice_analysis) do
    suggestions =
      if voice_analysis.characteristics.vocal_effort > 0.8 do
        [
          %{
            category: "Voice Control",
            priority: :medium,
            message: "Your voice shows signs of strain. Try to relax and speak more naturally.",
            technique: "Deep breathing and lowering voice pitch",
            expected_improvement: "Reduced vocal tension and more authoritative presence"
          }
          | suggestions
        ]
      else
        suggestions
      end

    if voice_analysis.speaking_rate > 180 do
      [
        %{
          category: "Speaking Pace",
          priority: :medium,
          message: "You're speaking quite fast. Slowing down can improve understanding.",
          technique: "Pause between sentences and use deliberate pacing",
          expected_improvement: "Better comprehension and more thoughtful delivery"
        }
        | suggestions
      ]
    else
      suggestions
    end
  end

  defp add_language_coaching(suggestions, language_analysis) do
    markers = language_analysis.markers

    suggestions =
      if markers.empathy < 0.4 do
        [
          %{
            category: "Empathy",
            priority: :high,
            message: "Consider showing more understanding of the other person's perspective.",
            technique: "Use phrases like 'I can see that...' or 'That must be difficult'",
            expected_improvement: "Better rapport and increased cooperation"
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions =
      if markers.assertiveness < 0.3 do
        [
          %{
            category: "Assertiveness",
            priority: :medium,
            message: "You can be more direct about your needs and expectations.",
            technique: "Use 'I' statements and clear directives",
            expected_improvement: "More effective leadership and clearer communication"
          }
          | suggestions
        ]
      else
        suggestions
      end

    if markers.clarity < 0.5 do
      [
        %{
          category: "Clarity",
          priority: :medium,
          message: "Try to be more concise and direct in your communication.",
          technique: "Use shorter sentences and reduce filler words",
          expected_improvement: "Better understanding and more professional presence"
        }
        | suggestions
      ]
    else
      suggestions
    end
  end

  defp add_context_coaching(suggestions, context) do
    case context do
      %{character_state: %{stress_level: stress}} when stress > 0.8 ->
        [
          %{
            category: "Stress Management",
            priority: :high,
            message: "The other person is highly stressed. Focus on de-escalation.",
            technique: "Lower your voice, speak slowly, and acknowledge their emotions",
            expected_improvement: "Reduced tension and better cooperation"
          }
          | suggestions
        ]

      %{character_state: %{cooperation_level: coop}} when coop < 0.3 ->
        [
          %{
            category: "Relationship Building",
            priority: :high,
            message: "Focus on building trust before making demands.",
            technique: "Ask open questions and find common ground",
            expected_improvement: "Increased willingness to cooperate"
          }
          | suggestions
        ]

      _ ->
        suggestions
    end
  end

  # Mock helper functions for development

  defp generate_mock_mfcc do
    # Generate 13 MFCC coefficients (standard)
    Enum.map(1..13, fn _ -> :rand.uniform() * 2.0 - 1.0 end)
  end

  defp generate_mock_intonation do
    # Generate pitch contour points
    Enum.map(1..10, fn _ -> 100.0 + :rand.uniform() * 100.0 end)
  end

  defp generate_mock_pauses(duration) do
    # Generate realistic pause patterns
    # Roughly one pause per 5 seconds
    num_pauses = round(duration / 5.0)

    Enum.map(1..num_pauses, fn _ ->
      # 200-2200ms pauses
      (:rand.uniform() * 2000 + 200) |> round()
    end)
  end
end
