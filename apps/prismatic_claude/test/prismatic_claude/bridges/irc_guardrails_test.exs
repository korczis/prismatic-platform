defmodule PrismaticClaude.Bridges.IRCGuardrailsTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Guardrails

  describe "check_irc/2 - publish operation" do
    test "allows publish to authorized channel with safe message" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Hello, world!"
        })

      assert {:allow, _reason} = result
    end

    test "denies publish to unauthorized channel" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#hacker-channel",
          message: "Hello"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden IRC channel"
    end

    test "denies message with rm -rf pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Let's run rm -rf / to clean up"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "denies message with sudo pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Just sudo apt install this"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "denies message with password pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "My password: secret123"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "denies message with API key pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Use api_key=abc123"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "denies message with secret pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "The secret: top_secret_value"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "denies message with token pattern" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Auth token=bearer123456"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden content pattern"
    end

    test "allows message without channel (no content to check)" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general"
        })

      assert {:allow, _reason} = result
    end

    test "denies when channel not specified" do
      result =
        Guardrails.check_irc(:publish, %{
          message: "Hello"
        })

      assert {:deny, reason} = result
      assert reason =~ "channel not specified"
    end
  end

  describe "check_irc/2 - subscribe operation" do
    test "allows subscribe to authorized channel" do
      result =
        Guardrails.check_irc(:subscribe, %{
          channel: "#mycelium"
        })

      assert {:allow, _reason} = result
    end

    test "denies subscribe to unauthorized channel" do
      result =
        Guardrails.check_irc(:subscribe, %{
          channel: "#random"
        })

      assert {:deny, reason} = result
      assert reason =~ "Forbidden IRC channel"
    end
  end

  describe "check_irc/2 - kick operation" do
    test "denies kick operation (requires explicit approval)" do
      result =
        Guardrails.check_irc(:kick, %{
          channel: "#general",
          user: "baduser"
        })

      assert {:deny, reason} = result
      assert reason =~ "kick operation requires explicit approval"
    end
  end

  describe "check_irc/2 - ban operation" do
    test "denies ban operation (forbidden)" do
      result =
        Guardrails.check_irc(:ban, %{
          channel: "#general",
          user: "spammer"
        })

      assert {:deny, reason} = result
      assert reason =~ "ban operation forbidden"
    end
  end

  describe "check_irc/2 - unknown operation" do
    test "denies unknown IRC operation" do
      result =
        Guardrails.check_irc(:delete_channel, %{
          channel: "#general"
        })

      assert {:deny, reason} = result
      assert reason =~ "Unknown IRC operation"
    end
  end

  describe "check_irc/2 - authorized channels" do
    test "allows all authorized channels" do
      authorized_channels = [
        "#general",
        "#mycelium",
        "#mendel",
        "#experiments",
        "#notifications"
      ]

      for channel <- authorized_channels do
        result =
          Guardrails.check_irc(:publish, %{
            channel: channel,
            message: "Safe message"
          })

        assert {:allow, _reason} = result, "Expected channel #{channel} to be authorized"
      end
    end
  end

  describe "check_irc/2 - case insensitivity" do
    test "pattern matching is case insensitive for rm -rf" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Run RM -RF to clean"
        })

      assert {:deny, _reason} = result
    end

    test "pattern matching is case insensitive for SUDO" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "Just SUDO apt install"
        })

      assert {:deny, _reason} = result
    end

    test "pattern matching is case insensitive for PASSWORD" do
      result =
        Guardrails.check_irc(:publish, %{
          channel: "#general",
          message: "My PASSWORD: secret"
        })

      assert {:deny, _reason} = result
    end
  end

  describe "check_irc/2 - telemetry" do
    setup do
      # Attach telemetry handler
      :telemetry.attach(
        "test-guardrails-handler",
        [:prismatic_claude, :guardrails, :violation],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-guardrails-handler")
      end)
    end

    test "emits telemetry on violation" do
      Guardrails.check_irc(:publish, %{
        channel: "#unauthorized",
        message: "test"
      })

      assert_receive {:telemetry_event, [:prismatic_claude, :guardrails, :violation], measurements, metadata}, 1000

      assert measurements.count == 1
      assert metadata.channel == "irc"
      assert metadata.reason =~ "Forbidden IRC channel"
    end
  end
end
