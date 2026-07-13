defmodule Mix.Tasks.Prismatic.Docs.Open do
  @moduledoc """
  Build the documentation portal if needed, then open it in the local
  browser.

  ## Usage

      mix prismatic.docs.open              # build only if doc/index.html is missing
      mix prismatic.docs.open --force      # always rebuild first
      mix prismatic.docs.open --rebuild    # alias for --force

  This does not start (or assume the availability of) the Phoenix server —
  it only resolves the URL `PrismaticWeb.Plugs.ExDocStatic` is expected to
  serve `doc/` at (`PHX_HOST`/`PORT` env vars, defaulting to
  `localhost`/`4000`) and attempts to open it with the platform's browser
  launcher (`open` on macOS, `xdg-open` on Linux). If no launcher is
  available or it fails, the URL is printed so it can be opened manually —
  this task never hard-fails just because a browser couldn't be launched.

  Rebuild logic is shared with `mix prismatic.docs.build` via
  `Prismatic.Docs.PortalBuild.build/0`, called directly in-process rather
  than via `Mix.Task.run/2` — `Mix.Tasks.Prismatic.Docs.Build` itself calls
  `System.halt/1` on completion, so invoking it as a sub-task here would
  terminate the VM before this task could open the browser.

  ## Exit codes

      0 - portal available (built if necessary) and URL printed
      1 - rebuild was needed but produced invalid output
      2 - unexpected error
  """

  @shortdoc "Build (if needed) and open the documentation portal in a browser"

  use Mix.Task

  alias Prismatic.Docs.{PortalBuild, PortalOutput}

  @impl Mix.Task
  @spec run(list(String.t())) :: no_return()
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [force: :boolean, rebuild: :boolean],
        aliases: [f: :force]
      )

    force? = Keyword.get(opts, :force, false) or Keyword.get(opts, :rebuild, false)
    index_path = Path.join(PortalOutput.doc_dir(), "index.html")

    if force? or not File.regular?(index_path) do
      rebuild!()
    end

    url = PortalBuild.browser_url()
    IO.puts("🌐 Documentation portal: #{url}")
    open_browser(url)

    System.halt(0)
  rescue
    e in File.Error ->
      IO.puts("❌ Unexpected error opening documentation portal: #{Exception.message(e)}")
      System.halt(2)
  end

  @spec rebuild!() :: :ok
  defp rebuild! do
    case PortalBuild.build() do
      {:ok, _meta} ->
        :ok

      {:error, {:validation, missing}} ->
        IO.puts("❌ ExDoc build produced incomplete output, doc/ left untouched:")
        Enum.each(missing, &IO.puts("  - #{&1}"))
        System.halt(1)

      {:error, {:exception, message}} ->
        IO.puts("❌ Unexpected error building documentation portal: #{message}")
        System.halt(2)
    end
  end

  @spec open_browser(String.t()) :: :ok
  defp open_browser(url) do
    case :os.type() do
      {:unix, :darwin} -> try_open("open", url)
      {:unix, _os_name} -> try_open("xdg-open", url)
      _other -> print_manual(url)
    end
  end

  @spec try_open(String.t(), String.t()) :: :ok
  defp try_open(cmd, url) do
    case System.cmd(cmd, [url], stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {_output, _exit_code} -> print_manual(url)
    end
  rescue
    ErlangError -> print_manual(url)
  end

  @spec print_manual(String.t()) :: :ok
  defp print_manual(url) do
    IO.puts("   (could not auto-open a browser; please open the URL above manually: #{url})")
  end
end
