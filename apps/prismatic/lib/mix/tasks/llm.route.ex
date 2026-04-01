defmodule Mix.Tasks.Llm.Route do
  @moduledoc """
  Show the routing decision for a given task profile.

  Loads the LLM configuration and task profile, then displays which
  providers match the required capabilities and which would be selected
  by the router.

  ## Usage

      mix llm.route              # defaults to :chat profile
      mix llm.route draft        # show routing for :draft profile
      mix llm.route review       # show routing for :review profile
      mix llm.route reason       # show routing for :reason profile

  ## Available Profiles

  draft, review, summarize, classify, extract, reason,
  tool_orchestrate, refactor, test_generate, embed, chat

  ## Output

  Shows task profile details, required capabilities, routing flags,
  provider priority list with capability match indicators, and the
  final selected provider.
  """

  @shortdoc "Show LLM routing decision for a task profile"

  use Mix.Task

  alias Prismatic.LLM.{Capabilities, Config, Health, TaskProfile}

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    Mix.Task.run("app.start")

    shell = Mix.shell()

    profile_id = parse_profile(args)
    profile = TaskProfile.get!(profile_id)
    config = Config.load()
    health_results = Health.check_all()

    shell.info("\n" <> String.duplicate("=", 60))
    shell.info("  LLM ROUTING DECISION")
    shell.info(String.duplicate("=", 60))

    print_profile(shell, profile, config)
    selected = print_provider_list(shell, config, profile, health_results)
    print_selection(shell, selected)

    :ok
  end

  @spec parse_profile([String.t()]) :: atom()
  defp parse_profile([]) do
    :chat
  end

  defp parse_profile([profile_str | _]) do
    available = TaskProfile.list()

    case Enum.find(available, fn p -> Atom.to_string(p) == profile_str end) do
      nil ->
        Mix.shell().info(
          IO.ANSI.yellow() <>
            "Unknown profile '#{profile_str}', falling back to :chat" <>
            IO.ANSI.reset()
        )

        :chat

      id ->
        id
    end
  end

  @spec print_profile(module(), TaskProfile.t(), Config.t()) :: :ok
  defp print_profile(shell, profile, config) do
    shell.info("")
    shell.info("  Task Profile:    #{profile.id} (#{profile.name})")
    shell.info("  Description:     #{profile.description || "-"}")

    caps_str =
      profile.required_capabilities
      |> Enum.map(&Atom.to_string/1)
      |> Enum.join(", ")

    shell.info("  Required Caps:   #{caps_str}")
    shell.info("  Prefer Local:    #{profile.prefer_local}")
    shell.info("  Require Privacy: #{profile.require_privacy}")

    cost_str =
      case profile.preferred_cost_class do
        nil -> "-"
        c -> Atom.to_string(c)
      end

    shell.info("  Cost Class:      #{cost_str}")
    shell.info("")
    shell.info("  Config Flags:")
    shell.info("    local_first:     #{config.local_first}")
    shell.info("    disable_remote:  #{config.disable_remote}")
    shell.info("    privacy_mode:    #{config.privacy_mode}")
    shell.info("    default_provider: #{config.default_provider}")
    shell.info("")
    :ok
  end

  @spec print_provider_list(module(), Config.t(), TaskProfile.t(), map()) ::
          atom() | nil
  defp print_provider_list(shell, config, profile, health_results) do
    separator = String.duplicate("-", 60)
    shell.info("  PROVIDER PRIORITY LIST")
    shell.info(separator)

    header = format_priority_row("#", "PROVIDER", "HEALTH", "CAPS MATCH", "ENABLED")
    shell.info(header)
    shell.info(separator)

    priorities = Config.effective_priorities(config)
    required = profile.required_capabilities

    selected =
      Enum.reduce(priorities, {1, nil}, fn provider_id, {idx, selected_acc} ->
        health_map = Map.get(health_results, provider_id, %{status: :unknown})
        health_status = Map.get(health_map, :status, :unknown)

        cap_set = Capabilities.for_provider(provider_id)
        caps_match = Capabilities.satisfies?(cap_set, required)

        enabled = Config.provider_enabled?(config, provider_id)
        healthy = health_status == :healthy

        provider_str = provider_id |> Atom.to_string() |> String.upcase()
        health_str = health_status |> Atom.to_string()
        caps_str = if caps_match, do: "YES", else: "no"
        enabled_str = if enabled, do: "YES", else: "no"

        selectable = healthy and caps_match and enabled
        marker = if selectable and is_nil(selected_acc), do: " <<", else: ""

        row = format_priority_row("#{idx}", provider_str, health_str, caps_str, enabled_str)
        colored_row = colorize_provider(health_status, caps_match, row <> marker)
        shell.info(colored_row)

        new_selected =
          if selectable and is_nil(selected_acc),
            do: provider_id,
            else: selected_acc

        {idx + 1, new_selected}
      end)
      |> elem(1)

    shell.info(separator)
    selected
  end

  @spec print_selection(module(), atom() | nil) :: :ok
  defp print_selection(shell, nil) do
    shell.info("")

    shell.info(
      IO.ANSI.red() <>
        "  No provider matches all requirements." <>
        IO.ANSI.reset()
    )

    shell.info("")
    :ok
  end

  defp print_selection(shell, provider_id) do
    shell.info("")

    shell.info(
      IO.ANSI.green() <>
        "  Selected: #{provider_id |> Atom.to_string() |> String.upcase()}" <>
        IO.ANSI.reset()
    )

    shell.info("")
    :ok
  end

  @spec format_priority_row(String.t(), String.t(), String.t(), String.t(), String.t()) ::
          String.t()
  defp format_priority_row(idx, provider, health, caps, enabled) do
    idx_col = String.pad_trailing(to_string(idx), 4)
    provider_col = String.pad_trailing(to_string(provider), 15)
    health_col = String.pad_trailing(to_string(health), 12)
    caps_col = String.pad_trailing(to_string(caps), 12)
    enabled_col = to_string(enabled)
    "  #{idx_col}#{provider_col} #{health_col} #{caps_col} #{enabled_col}"
  end

  @spec colorize_provider(atom(), boolean(), String.t()) :: String.t()
  defp colorize_provider(:healthy, true, text), do: IO.ANSI.green() <> text <> IO.ANSI.reset()
  defp colorize_provider(:healthy, false, text), do: IO.ANSI.yellow() <> text <> IO.ANSI.reset()
  defp colorize_provider(:degraded, _, text), do: IO.ANSI.yellow() <> text <> IO.ANSI.reset()
  defp colorize_provider(_, _, text), do: IO.ANSI.red() <> text <> IO.ANSI.reset()
end
