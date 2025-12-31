defmodule Sparkline.Analysis.WeakSignalDetectorTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.WeakSignalDetector

  describe "platform isolation - LinkedIn content" do
    test "LinkedIn content produces no Twitter/X references in evidence" do
      linkedin_content = """
      Just completed an amazing leadership workshop!
      The key insights on professional development were incredible.
      Sharing my journey in the business world.
      #Leadership #CareerGrowth #ProfessionalDevelopment
      """

      features = %{
        hashtags: ["Leadership", "CareerGrowth", "ProfessionalDevelopment"],
        mentions: [],
        platform: :linkedin
      }

      signals = WeakSignalDetector.detect(linkedin_content, features)

      # Ensure no signal descriptions contain "X" or "Twitter"
      for signal <- signals do
        refute String.contains?(signal.description, "Twitter"),
               "LinkedIn content should not reference Twitter in evidence: #{signal.description}"

        refute String.contains?(signal.description, " X "),
               "LinkedIn content should not reference X in evidence: #{signal.description}"

        refute String.contains?(signal.description, "tweet"),
               "LinkedIn content should not reference tweets in evidence: #{signal.description}"
      end
    end

    test "professional content generates platform-neutral evidence" do
      content = """
      Excited to share 5 key insights from my recent industry conference:
      1. Digital transformation is accelerating
      2. Remote work is here to stay
      3. AI is reshaping business processes
      4. Sustainability is becoming mandatory
      5. Continuous learning is essential
      """

      features = %{
        hashtags: [],
        mentions: ["@conference", "@speaker1", "@speaker2"],
        platform: :linkedin
      }

      signals = WeakSignalDetector.detect(content, features)

      # Find list format signal
      list_signal =
        Enum.find(
          signals,
          &(&1.type == :format &&
              String.contains?(&1.description, "List format"))
        )

      assert list_signal, "Should detect list format"
      assert list_signal.description == "List format improves readability and engagement"

      # Find network signal
      network_signal = Enum.find(signals, &(&1.type == :network))

      if network_signal do
        assert network_signal.description == "Multiple mentions may trigger network effects"
      end
    end
  end

  describe "platform isolation - X/Twitter content" do
    test "X content produces no LinkedIn references in evidence" do
      twitter_content = """
      Breaking: Major update just dropped! 🚨
      Thread incoming... 1/5
      This changes everything we know about viral content.
      RT if you agree!
      """

      features = %{
        hashtags: [],
        mentions: ["@user1", "@user2"],
        platform: :x
      }

      signals = WeakSignalDetector.detect(twitter_content, features)

      # Ensure no signal descriptions contain "LinkedIn"
      for signal <- signals do
        refute String.contains?(signal.description, "LinkedIn"),
               "X content should not reference LinkedIn in evidence: #{signal.description}"

        refute String.contains?(signal.description, "professional network"),
               "X content should not reference professional networks in evidence: #{signal.description}"
      end
    end

    test "thread format generates platform-neutral evidence" do
      content = "Thread: Here's what I learned today 1/10"

      features = %{
        hashtags: [],
        mentions: [],
        platform: :x
      }

      signals = WeakSignalDetector.detect(content, features)

      # Find thread format signal
      thread_signal =
        Enum.find(
          signals,
          &(&1.type == :format &&
              String.contains?(&1.description, "Thread"))
        )

      assert thread_signal, "Should detect thread format"
      assert thread_signal.description == "Thread format encourages continued reading"
      refute String.contains?(thread_signal.description, "Twitter")
      refute String.contains?(thread_signal.description, "X platform")
    end
  end

  describe "platform-neutral evidence generation" do
    test "emotional signals are content-based, not platform-based" do
      content = "This is absolutely amazing and mind-blowing! Incredible journey!"

      features = %{hashtags: [], mentions: [], platform: :linkedin}
      signals_linkedin = WeakSignalDetector.detect(content, features)

      features_x = %{hashtags: [], mentions: [], platform: :x}
      signals_x = WeakSignalDetector.detect(content, features_x)

      # Both platforms should generate same emotional signal
      emotional_linkedin = Enum.find(signals_linkedin, &(&1.type == :emotional))
      emotional_x = Enum.find(signals_x, &(&1.type == :emotional))

      assert emotional_linkedin
      assert emotional_x
      assert emotional_linkedin.description == emotional_x.description
      assert emotional_linkedin.description == "High emotional intensity detected"
    end

    test "timing signals are platform-agnostic" do
      content = "Breaking news: urgent update happening now!"

      for platform <- [:linkedin, :x, :instagram, :tiktok] do
        features = %{hashtags: [], mentions: [], platform: platform}
        signals = WeakSignalDetector.detect(content, features)

        timing_signal = Enum.find(signals, &(&1.type == :timing))
        assert timing_signal, "Should detect timing signal for #{platform}"

        assert timing_signal.description ==
                 "Time-sensitive content may drive immediate engagement"
      end
    end

    test "personal narrative signals are content-focused" do
      content = "Let me share my personal story and experience with you"

      features_linkedin = %{hashtags: [], mentions: [], platform: :linkedin}
      features_x = %{hashtags: [], mentions: [], platform: :x}

      signals_linkedin = WeakSignalDetector.detect(content, features_linkedin)
      signals_x = WeakSignalDetector.detect(content, features_x)

      personal_linkedin =
        Enum.find(
          signals_linkedin,
          &(&1.type == :emotional &&
              String.contains?(&1.description, "Personal"))
        )

      personal_x =
        Enum.find(
          signals_x,
          &(&1.type == :emotional &&
              String.contains?(&1.description, "Personal"))
        )

      assert personal_linkedin
      assert personal_x
      assert personal_linkedin.description == personal_x.description
      assert personal_linkedin.description == "Personal narrative increases relatability"
    end

    test "community signals use generic language" do
      content = "Join our amazing community! Together we can achieve great things."

      features = %{hashtags: [], mentions: [], platform: :linkedin}
      signals = WeakSignalDetector.detect(content, features)

      community_signal =
        Enum.find(
          signals,
          &(&1.type == :network &&
              String.contains?(&1.description, "Community"))
        )

      assert community_signal
      assert community_signal.description == "Community-building language detected"
      refute String.contains?(community_signal.description, "LinkedIn")
      refute String.contains?(community_signal.description, "Twitter")
      refute String.contains?(community_signal.description, "X ")
    end
  end

  describe "determinism and consistency" do
    test "same input produces identical output across multiple runs" do
      content = """
      Amazing news! Just launched something incredible.
      Here are 5 key points:
      1. Revolutionary approach
      2. Game-changing results
      3. Community-driven
      Thread continues below...
      """

      features = %{
        hashtags: ["innovation", "tech"],
        mentions: ["@partner1", "@partner2", "@partner3"],
        platform: :linkedin
      }

      # Run detection multiple times
      results =
        for _ <- 1..10 do
          WeakSignalDetector.detect(content, features)
        end

      # All results should be identical
      first_result = hd(results)

      for result <- tl(results) do
        assert length(result) == length(first_result)

        # Compare each signal
        Enum.zip(first_result, result)
        |> Enum.each(fn {signal1, signal2} ->
          assert signal1.type == signal2.type
          assert signal1.impact == signal2.impact
          assert signal1.confidence == signal2.confidence
          assert signal1.description == signal2.description
        end)
      end
    end

    test "signal ordering is consistent based on confidence" do
      content = """
      Thread: Breaking news about trending challenge!
      My personal journey with this amazing opportunity.
      Join our community!
      #viral #trending
      """

      features = %{
        hashtags: ["viral", "trending"],
        mentions: ["@user1", "@user2", "@user3", "@user4"],
        platform: :x
      }

      signals = WeakSignalDetector.detect(content, features)

      # Verify signals are sorted by confidence (descending)
      confidences = Enum.map(signals, & &1.confidence)
      assert confidences == Enum.sort(confidences, :desc)

      # Run again to ensure consistent ordering
      signals2 = WeakSignalDetector.detect(content, features)
      assert signals == signals2
    end
  end

  describe "regression tests - existing functionality" do
    test "hashtag optimization detection still works" do
      content = "Short and sweet #innovation #tech"

      features = %{
        hashtags: ["innovation", "tech"],
        mentions: [],
        platform: :x
      }

      signals = WeakSignalDetector.detect(content, features)

      hashtag_signal =
        Enum.find(
          signals,
          &(&1.type == :platform &&
              String.contains?(&1.description, "hashtag"))
        )

      assert hashtag_signal
      assert hashtag_signal.description == "Content is concise and hashtag-optimized"
    end

    test "call-to-action detection remains functional" do
      content = "Check out our latest product! Link in bio for exclusive access."
      features = %{hashtags: [], mentions: [], platform: :instagram}

      signals = WeakSignalDetector.detect(content, features)

      cta_signal =
        Enum.find(
          signals,
          &(&1.type == :platform &&
              String.contains?(&1.description, "call-to-action"))
        )

      assert cta_signal
      assert cta_signal.description == "Contains clear call-to-action directives"
    end

    test "professional tone detection works correctly" do
      content = "Leadership insights from my career in the business industry"
      features = %{hashtags: [], mentions: [], platform: :linkedin}

      signals = WeakSignalDetector.detect(content, features)

      prof_signal =
        Enum.find(
          signals,
          &(&1.type == :platform &&
              String.contains?(&1.description, "Professional"))
        )

      assert prof_signal
      assert prof_signal.description == "Professional and business-oriented tone detected"
    end

    test "multimedia indicators are detected" do
      content = "POV: You're watching this storytime trend with the viral sound"
      features = %{hashtags: [], mentions: [], platform: :tiktok}

      signals = WeakSignalDetector.detect(content, features)

      multimedia_signal =
        Enum.find(
          signals,
          &(&1.type == :platform &&
              String.contains?(&1.description, "multimedia"))
        )

      assert multimedia_signal

      assert multimedia_signal.description ==
               "Contains storytelling and multimedia content indicators"
    end

    test "maximum of 10 signals returned" do
      # Create content that would trigger many signals
      content = """
      Breaking urgent update! Amazing incredible shocking news!
      My personal journey and story - Thread 1/10
      Join our community together!
      Professional leadership business insights.
      POV: storytime with trending challenge
      Link in bio - swipe up now!
      #viral #trending #amazing #leadership #business
      """

      features = %{
        hashtags: ["viral", "trending", "amazing", "leadership", "business"],
        mentions: ["@user1", "@user2", "@user3", "@user4", "@user5"],
        platform: :linkedin
      }

      signals = WeakSignalDetector.detect(content, features)

      # Should return at most 10 signals
      assert length(signals) <= 10
    end
  end

  describe "edge cases and boundary conditions" do
    test "handles empty content gracefully" do
      signals = WeakSignalDetector.detect("", %{hashtags: [], mentions: []})
      assert signals == []
    end

    test "handles nil features gracefully" do
      content = "Some content here"
      signals = WeakSignalDetector.detect(content, %{})

      # Should still detect content-based signals
      assert is_list(signals)
    end

    test "handles very long content" do
      long_content = String.duplicate("This is amazing content. ", 500)
      features = %{hashtags: [], mentions: []}

      signals = WeakSignalDetector.detect(long_content, features)

      # Should detect high emotional intensity
      emotional_signal = Enum.find(signals, &(&1.type == :emotional))
      assert emotional_signal
      # Should be at max due to many "amazing"
      assert emotional_signal.confidence >= 0.9
    end

    test "handles special characters and emojis" do
      content = "Amazing news! 🚀 Check this out → Link in bio ✓ #trending 📌"
      features = %{hashtags: ["trending"], mentions: []}

      signals = WeakSignalDetector.detect(content, features)

      # Should still detect signals properly
      assert length(signals) > 0

      # Should detect list format from special characters
      format_signal = Enum.find(signals, &(&1.type == :format))
      assert format_signal
    end
  end
end
