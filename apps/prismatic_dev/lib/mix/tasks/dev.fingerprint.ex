# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Fingerprint (fully tested).
defmodule Mix.Tasks.Dev.Fingerprint do
  @shortdoc "Print the versioned build fingerprint of this checkout"

  @moduledoc """
  Compute and print the build fingerprint owned by `Prismatic.Dev.Fingerprint`.

      mix dev.fingerprint                 # components table + keys
      mix dev.fingerprint --explain       # + the compile-config closure files
      mix dev.fingerprint --format json   # machine-readable
      mix dev.fingerprint --env test      # fingerprint for another Mix env
      mix dev.fingerprint --cwd PATH      # resolve repo root from PATH

  Run it from `apps/prismatic_dev` (`cd apps/prismatic_dev && mix dev.fingerprint`).
  The task hashes files and asks git for the tree id; it never compiles,
  loads or inspects any other umbrella app, and every git call runs with the
  discovery variables (`GIT_DIR`, ...) scrubbed.
  """

  use Mix.Task

  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint

  @impl Mix.Task
  def run(argv) do
    {opts, _positional, invalid} =
      OptionParser.parse(argv,
        strict: [explain: :boolean, format: :string, env: :string, cwd: :string]
      )

    if invalid != [] do
      Mix.shell().error("invalid options: #{inspect(invalid)} — see `mix help dev.fingerprint`")
      exit({:shutdown, 2})
    end

    with {:ok, mix_env} <- parse_env(Keyword.get(opts, :env)),
         {:ok, env} <- Env.resolve(resolve_opts(opts, mix_env)) do
      fingerprint = Fingerprint.compute(env.repo_root, env.mix_env)
      emit(fingerprint, opts)
    else
      {:error, reason} ->
        Mix.shell().error(reason)
        exit({:shutdown, 2})
    end
  end

  defp resolve_opts(opts, mix_env) do
    base = if mix_env, do: [mix_env: mix_env], else: []

    case Keyword.fetch(opts, :cwd) do
      {:ok, cwd} -> [{:cwd, cwd} | base]
      :error -> base
    end
  end

  # Closed set — never String.to_atom on user input.
  defp parse_env(nil), do: {:ok, nil}
  defp parse_env("dev"), do: {:ok, :dev}
  defp parse_env("test"), do: {:ok, :test}
  defp parse_env("prod"), do: {:ok, :prod}
  defp parse_env(other), do: {:error, "unknown --env #{inspect(other)} (dev|test|prod)"}

  defp emit(fingerprint, opts) do
    if Keyword.get(opts, :format) == "json" do
      fingerprint
      |> Fingerprint.to_map()
      |> Map.put(:build_seed_key, Fingerprint.build_seed_key(fingerprint))
      |> JSON.encode!()
      |> IO.puts()
    else
      text(fingerprint, Keyword.get(opts, :explain, false))
    end
  end

  defp text(fingerprint, explain?) do
    c = fingerprint.components
    shell = Mix.shell()

    shell.info("fingerprint v#{fingerprint.version}")
    shell.info("  key:            #{fingerprint.key}")
    shell.info("  build_seed_key: #{Fingerprint.build_seed_key(fingerprint)}")
    shell.info("")
    shell.info("component        value")
    shell.info("---------------  -----")
    shell.info("toolchain        #{toolchain_line(c.toolchain)}")
    shell.info("dependencies     #{c.dependencies || "(no mix.lock)"}")
    shell.info("compile_config   #{c.compile_config.hash || "(no config/config.exs)"}")
    shell.info("project          #{c.project}")
    shell.info("source_tree      #{source_line(c.source_tree)}")
    shell.info("mix_env          #{c.mix_env}")

    if explain? do
      shell.info("")
      shell.info("compile-config closure (#{length(c.compile_config.files)} files):")
      Enum.each(c.compile_config.files, &shell.info("  #{&1}"))
      shell.info("")
      shell.info("toolchain:")
      Enum.each(Enum.sort(c.toolchain), fn {k, v} -> shell.info("  #{k}: #{v || "-"}") end)
    end
  end

  defp toolchain_line(t) do
    "#{t.os} #{t.arch} otp=#{t.otp_release} erts=#{t.erts_version} elixir=#{t.elixir_version}"
  end

  defp source_line(%{tree: tree, dirty?: dirty?}) do
    "#{tree || "(no HEAD)"}#{if dirty?, do: " (dirty)", else: ""}"
  end
end
