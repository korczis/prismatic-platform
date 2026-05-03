defmodule Mix.Tasks.Linkedin.Login do
  @shortdoc "Otevře LinkedIn v Chromiu pro ruční přihlášení a uloží session storageState"

  @moduledoc """
  Interaktivní mix task pro zachycení přihlášené LinkedIn session.

  Otevře Chromium s viditelným oknem na `https://www.linkedin.com/login`,
  počká až se ručně přihlásíte (včetně 2FA, captchy atd.) a po stisku
  Enter uloží Playwright `storageState` JSON do souboru, který později
  konzumuje OSINT adapter `LinkedInAuthenticated`.

  Cílový soubor je určen v tomto pořadí:

    1. CLI flag `--path /custom/path/storage_state.json`
    2. Env-var `LINKEDIN_STORAGE_STATE_PATH`
    3. Default `~/.prismatic/linkedin/storage_state.json`

  ## Použití

      mix linkedin.login
      mix linkedin.login --path ~/secrets/li.json
      LINKEDIN_STORAGE_STATE_PATH=~/secrets/li.json mix linkedin.login

  ## Bezpečnost

  Soubor `storage_state.json` obsahuje plain-text cookies (`li_at` a další)
  které poskytují plný přístup k vašemu LinkedIn účtu. Uložte ho do
  adresáře s restriktivními oprávněními (`chmod 600`) a NIKDY ho
  necommitujte do gitu.

  Cookies typicky platí ~30 dnů; až adapter začne narážet na login wall
  (chyba `:session_expired`), spusťte tento task znovu.
  """

  use Mix.Task

  alias PrismaticBrowser.Adapters.Playwright

  @login_url "https://www.linkedin.com/login"
  @default_path "~/.prismatic/linkedin/storage_state.json"

  @switches [path: :string]
  @aliases [p: :path]

  @impl Mix.Task
  def run(argv) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(argv, switches: @switches, aliases: @aliases)
    target_path = resolve_path(opts)

    File.mkdir_p!(Path.dirname(target_path))

    Mix.shell().info("""

    [LinkedIn Login] Otevírám Chromium s LinkedIn přihlašovací stránkou.
                     Cílový soubor: #{target_path}

    Krok 1/3: Přihlaste se v okně prohlížeče (e-mail, heslo, případně 2FA).
    Krok 2/3: Po úspěšném přihlášení (vidíte feed/profil) se vraťte sem.
    Krok 3/3: Stiskněte ENTER pro uložení session.
    """)

    ensure_browser_started!()

    {:ok, session_id} = Playwright.new_session(headless: false)

    {:ok, _snapshot} = Playwright.goto(session_id, @login_url)

    _ = IO.gets("\n>>> Po přihlášení stiskněte ENTER... ")

    case Playwright.save_storage_state(session_id, target_path) do
      {:ok, _result} ->
        File.chmod!(target_path, 0o600)
        Mix.shell().info("\n[OK] StorageState uložen do: #{target_path}")
        Mix.shell().info("[INFO] Práva souboru nastavena na 0600 (pouze vlastník).")

        Mix.shell().info("""

        Hotovo. Adapter teď můžete spustit:

            iex -S mix
            iex> PrismaticOSINT.execute_tool("global-linkedin-authenticated",
            ...>   %{profile_url: "https://www.linkedin.com/in/<slug>/"})
        """)

      {:error, reason} ->
        Mix.raise("Uložení storageState selhalo: #{inspect(reason)}")
    end

    _ = Playwright.close_session(session_id)
    :ok
  end

  defp resolve_path(opts) do
    opts
    |> Keyword.get(:path)
    |> Kernel.||(System.get_env("LINKEDIN_STORAGE_STATE_PATH"))
    |> Kernel.||(@default_path)
    |> Path.expand()
  end

  defp ensure_browser_started! do
    case Process.whereis(Playwright) do
      nil ->
        case Playwright.start_link([]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, reason} -> Mix.raise("Playwright bridge nelze spustit: #{inspect(reason)}")
        end

      pid when is_pid(pid) ->
        :ok
    end
  end
end
