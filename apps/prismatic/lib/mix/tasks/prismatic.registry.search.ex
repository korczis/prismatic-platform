defmodule Mix.Tasks.Prismatic.Registry.Search do
  @moduledoc """
  Search Czech registries for comprehensive due diligence.

  ## Usage

      # Search for person or business
      mix prismatic.registry.search "Martin Pavlik"
      mix prismatic.registry.search "Padeliky Brno"

      # Specific search types
      mix prismatic.registry.search "Martin Pavlik" --type person
      mix prismatic.registry.search "12345678" --type business --ico

      # Only some registries (the default --type auto)
      mix prismatic.registry.search "REDACTED HOLDING" --registries ares,justice

      # Output formats
      mix prismatic.registry.search "Martin Pavlik" --format json
      mix prismatic.registry.search "Martin Pavlik" --format detailed
      mix prismatic.registry.search "Martin Pavlik" --output report.json

  ## Options

      --type TYPE        Search type: person, business, auto (default)
      --format FORMAT    Output format: summary (default), detailed, json
      --output FILE      Save results to file
      --timeout SECONDS  Seconds each registry gets, 1-300 (default: 60);
                         for --type business, the whole lookup
      --verbose          Verbose output with debugging information
      --ico              The query is an IČO (for business searches)
      --registries LIST  Read only these of ares,justice,isir,cuzk (--type auto)

  An option is refused where it would have no effect: `--ico` outside
  `--type business`, `--registries` outside `--type auto`. `--parallel` and
  `--limit` were removed (GitLab #2094): every search already runs its
  registries in parallel, and nothing read the limit.

  `--type property` is refused before any request. ČÚZK, the cadastre, has no
  public search: `nahlizenidokn.cuzk.cz` answers every request with a
  bot-protection challenge, and reading it needs paid ČÚZK WSDP access, which
  this task does not have.

  The public register client spaces its requests through
  `Prismatic.OSINT.CzechLegal.Clients.RateLimiter` (GitLab #2094 item 12).
  The task does not start the application, so it starts that limiter itself.

  A source that could not be read is reported as such (`NOT READ`, or
  `ares_error` / `justice_error` in JSON); it is never shown as empty. In
  `--type auto` and `--type person`, `--timeout` is what each registry gets
  (in `--type business` it bounds the whole lookup):
  a registry that does not answer in time is reported as not read and the
  others are still shown. The whole search gets 5 s more
  before it is abandoned.

  ISIR returns at most 50 debtors per request. When it states more, the
  output says how many it stated and that only the first ones were returned.

  ## Examples

      # Basic person search
      mix prismatic.registry.search "Martin Pavlik"

      # Business search with IČO
      mix prismatic.registry.search "12345678" --type business --ico

      # Detailed JSON output
      mix prismatic.registry.search "Martin Pavlik" --format json --output martin_pavlik_report.json
  """

  use Mix.Task

  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JsonSafe
  alias Prismatic.Registries.JusticeClient

  @shortdoc "Search Czech registries for due diligence"

  @types %{"auto" => :auto, "person" => :person, "business" => :business, "property" => :property}
  @formats %{"summary" => :summary, "detailed" => :detailed, "json" => :json}
  @registries %{"ares" => :ares, "justice" => :justice, "isir" => :isir, "cuzk" => :cuzk}
  @switches [
    type: :string,
    format: :string,
    output: :string,
    registries: :string,
    timeout: :integer,
    verbose: :boolean,
    ico: :boolean,
    help: :boolean
  ]
  @aliases [t: :type, f: :format, o: :output, r: :registries, v: :verbose, h: :help]
  @transcript_key {__MODULE__, :transcript}
  # The per-registry deadline is enforced inside CzechRegistryClient, which
  # keeps the answers of the registries that did answer. The task's own
  # deadline is longer, so it never fires first and throws those away.
  @search_grace_ms 5_000

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    case parse_args(args) do
      :help ->
        print_usage()

      {:ok, query, options} ->
        # Start applications required for HTTP requests
        Application.ensure_all_started(:req)
        Application.ensure_all_started(:floki)
        start_rate_limiter()

        if options.verbose do
          Mix.shell().info("Starting Czech registry search...")
          Mix.shell().info("Query: #{query}")
          Mix.shell().info("Options: #{inspect(options)}")
        end

        query
        |> perform_search(options)
        |> output_results(options)

      {:error, message} ->
        Mix.raise(message <> "\n\n" <> usage())
    end

    :ok
  end

  @doc """
  Parses the command line into `{:ok, query, options}`, `:help`, or
  `{:error, message}`.

  `options` is a map with every key present, so the rest of the task reads one
  shape: `:type`, `:format`, `:output`, `:registries`, `:timeout` (ms),
  `:verbose` and `:ico`.
  """
  @spec parse_args([String.t()]) :: {:ok, String.t(), map()} | :help | {:error, String.t()}
  def parse_args(args) do
    {parsed, positional, invalid} = OptionParser.parse(args, strict: @switches, aliases: @aliases)

    cond do
      Keyword.get(parsed, :help, false) ->
        :help

      invalid != [] ->
        {:error, "Unknown or malformed option: " <> Enum.map_join(invalid, ", ", &elem(&1, 0))}

      true ->
        with {:ok, query} <- query(positional),
             {:ok, type} <- choice(parsed, :type, "auto", @types),
             :ok <- searchable(type),
             :ok <- ico_flag(Keyword.get(parsed, :ico, false), type),
             :ok <- registries_flag(Keyword.has_key?(parsed, :registries), type),
             {:ok, format} <- choice(parsed, :format, "summary", @formats),
             {:ok, registries} <- registries(Keyword.get(parsed, :registries)),
             {:ok, timeout} <- timeout(Keyword.get(parsed, :timeout, 60)) do
          {:ok, query,
           %{
             type: type,
             format: format,
             output: Keyword.get(parsed, :output),
             registries: registries,
             timeout: timeout,
             verbose: Keyword.get(parsed, :verbose, false),
             ico: Keyword.get(parsed, :ico, false)
           }}
        end
    end
  end

  # `--ico` was silently ignored for every type but business.
  defp ico_flag(true, type) when type != :business do
    {:error, "--ico only applies to --type business (got --type #{type})"}
  end

  defp ico_flag(_ico, _type), do: :ok

  # Only the comprehensive search reads a chosen set of registries; the person
  # and business searches read fixed sources.
  defp registries_flag(true, type) when type != :auto do
    {:error, "--registries only applies to --type auto (got --type #{type})"}
  end

  defp registries_flag(_given, _type), do: :ok

  # Refused before any request: the search could only ever end in the same
  # error, after a request to a host known to answer with a bot challenge.
  defp searchable(:property) do
    {:error,
     "--type property cannot be searched: ČÚZK (nahlizenidokn.cuzk.cz) has no public " <>
       "search and answers every request with a bot-protection challenge. Reading the " <>
       "cadastre needs paid ČÚZK WSDP access, which this task does not have."}
  end

  defp searchable(_type), do: :ok

  defp query([query]) do
    case String.trim(query) do
      "" -> {:error, "Search query cannot be empty"}
      trimmed -> {:ok, trimmed}
    end
  end

  defp query([]), do: {:error, "Missing search query"}

  defp query(many) do
    {:error, "Expected one search query, got #{length(many)} (quote a query that has spaces)"}
  end

  # User input is mapped through an explicit table, never turned into an atom.
  defp choice(parsed, key, default, allowed) do
    value = Keyword.get(parsed, key, default)

    case Map.fetch(allowed, value) do
      {:ok, atom} ->
        {:ok, atom}

      :error ->
        {:error,
         "Invalid #{key} '#{value}'. Valid: #{allowed |> Map.keys() |> Enum.sort() |> Enum.join(", ")}"}
    end
  end

  defp registries(nil), do: {:ok, [:ares, :justice, :isir, :cuzk]}

  defp registries(list) do
    names = list |> String.split(",") |> Enum.map(&String.trim/1)

    case Enum.reject(names, &Map.has_key?(@registries, &1)) do
      [] ->
        {:ok, Enum.map(names, &Map.fetch!(@registries, &1))}

      invalid ->
        valid = @registries |> Map.keys() |> Enum.sort() |> Enum.join(", ")
        {:error, "Invalid registries: #{Enum.join(invalid, ", ")}. Valid: #{valid}"}
    end
  end

  defp timeout(seconds) when seconds > 0 and seconds <= 300, do: {:ok, seconds * 1000}
  defp timeout(_seconds), do: {:error, "Timeout must be between 1 and 300 seconds"}

  # The public register client waits for its turn in this limiter (GitLab
  # #2094 item 12). The application supervises it (OSINTSupervisor), but this
  # task does not start the application; when it is already running, the
  # running one is used. A limiter started here is linked to the task process
  # and stops with it.
  defp start_rate_limiter do
    case RateLimiter.start_link([]) do
      {:ok, _pid} ->
        :ok

      {:error, {:already_started, _pid}} ->
        :ok

      {:error, reason} ->
        Mix.raise("Could not start the Czech legal rate limiter: #{inspect(reason)}")
    end
  end

  defp perform_search(query, options) do
    start_time = System.monotonic_time(:millisecond)

    if options.verbose do
      Mix.shell().info("Performing #{options.type} search for: #{query}")
    end

    result = run_with_timeout(fn -> search(query, options) end, search_deadline(options))
    duration = System.monotonic_time(:millisecond) - start_time

    if options.verbose do
      Mix.shell().info("Search completed in #{duration}ms")
    end

    case result do
      {:ok, data} ->
        Map.put(data, :search_metadata, %{
          query: query,
          type: options.type,
          duration_ms: duration,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      {:error, {:not_registered, ico}} ->
        Mix.raise(
          "Not registered: ARES and the public register (or.justice.cz) both answered and " <>
            "neither lists IČO #{ico}."
        )

      {:error, reason} ->
        Mix.raise("Search failed — the registries could not be read: #{inspect(reason)}")
    end
  end

  defp search(query, %{type: :auto, registries: registries, timeout: timeout}) do
    CzechRegistryClient.comprehensive_search(query, registries: registries, timeout: timeout)
  end

  defp search(query, %{type: :person, timeout: timeout}),
    do: CzechRegistryClient.search_person(query, timeout: timeout)

  defp search(query, %{type: :business, ico: true}), do: search_business_by_ico(query)
  defp search(query, %{type: :business}), do: CzechRegistryClient.search_business(query)

  defp search_deadline(%{type: type, timeout: timeout}) when type in [:auto, :person],
    do: timeout + @search_grace_ms

  defp search_deadline(%{timeout: timeout}), do: timeout

  defp run_with_timeout(fun, timeout) do
    task = Task.async(fun)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} -> result
      nil -> {:error, {:timeout, "no answer within #{div(timeout, 1000)}s"}}
    end
  end

  # ARES and the public register are read independently. Whichever could not
  # be read is carried as `ares_error` / `justice_error` and shown, so a
  # missing answer is never mistaken for an empty one. (ARES answers HTTP 404
  # for struck-off subjects, which the public register still lists.)
  defp search_business_by_ico(ico) do
    ares = AresClient.get_by_ico(ico)
    justice = JusticeClient.get_commercial_details(ico)

    case {ares, justice} do
      # Both answered and neither knows the IČO: a confirmed absence.
      {{:error, :not_found}, {:error, :not_found}} ->
        {:error, {:not_registered, ico}}

      {{:error, ares_reason}, {:error, justice_reason}} ->
        {:error, %{ares: ares_reason, justice: justice_reason}}

      _at_least_one ->
        ares_data = ok_value(ares)
        justice_data = ok_value(justice)

        {:ok,
         %{
           ares: ares_data,
           ares_error: error_text(ares),
           justice: justice_data,
           justice_error: error_text(justice),
           consolidated: merge_business_data(ares_data || %{}, justice_data)
         }}
    end
  end

  defp ok_value({:ok, value}), do: value
  defp ok_value({:error, _reason}), do: nil

  defp error_text({:ok, _value}), do: nil
  defp error_text({:error, reason}), do: inspect(reason)

  defp merge_business_data(ares_data, justice_data) do
    basic_info = (justice_data && justice_data.basic_info) || %{}
    pick = fn key -> Map.get(ares_data, key) || Map.get(basic_info, key) end

    %{
      ico: pick.(:ico),
      name: pick.(:name),
      address: pick.(:address),
      legal_form: pick.(:legal_form),
      registration_date: pick.(:registration_date),
      business_activities: Map.get(ares_data, :business_activities),
      statutory_representatives: justice_data && justice_data.statutory_representatives,
      court_registration: justice_data && justice_data.court_registration
    }
  end

  # Every line of a summary/detailed report goes through `say/1`, which prints
  # it and keeps it, so `--output` saves exactly what was shown.
  defp output_results(results, options) do
    Process.put(@transcript_key, [])

    case options.format do
      :summary -> output_summary(results, options)
      :detailed -> output_detailed(results, options)
      :json -> output_json(results, options)
    end

    if options.output do
      save_to_file(results, options.output, options)
    end
  end

  defp say(line) do
    Process.put(@transcript_key, [line | Process.get(@transcript_key, [])])
    Mix.shell().info(line)
  end

  defp transcript do
    @transcript_key |> Process.get([]) |> Enum.reverse() |> Enum.join("\n")
  end

  defp output_summary(results, options) do
    say("=== CZECH REGISTRY SEARCH SUMMARY ===")
    say("")

    if metadata = Map.get(results, :search_metadata) do
      say("Query: #{metadata.query}")
      say("Type: #{metadata.type}")
      say("Duration: #{metadata.duration_ms}ms")
      say("Timestamp: #{metadata.timestamp}")
      say("")
    end

    case results do
      %{summary: summary} ->
        output_comprehensive_summary(summary, results, options)

      %{ares: _ares, consolidated: _consolidated} ->
        output_business_summary(results, options)

      %{consolidated_entities: _entities} ->
        output_business_matches(results)

      %{business_connections: _} ->
        output_person_summary(results, options)

      _ ->
        say("Results: #{inspect(results)}")
    end
  end

  defp output_comprehensive_summary(summary, results, options) do
    say("📊 COMPREHENSIVE SEARCH RESULTS")
    say("Registries answered: #{registry_list(summary.registries_answered)}")
    say("Registries NOT read: #{registry_list(summary.registries_failed)}")
    say("Total matches in the registries that answered: #{summary.total_matches}")

    if match?(%{status: :success, truncated: true}, results[:isir]) do
      say("ISIR's list is incomplete; the total counts only the debtors it returned.")
    end

    if match?(%{status: :success, truncated: true}, results[:ares]) do
      say("ARES's list is incomplete; the total counts only the subjects it returned.")
    end

    say("No risk level is computed; a registry that was not read says nothing about the subject.")
    say("")

    if summary.key_findings != [] do
      say("🔍 KEY FINDINGS:")

      Enum.each(summary.key_findings, fn finding ->
        say("  • #{finding}")
      end)

      say("")
    end

    # Show results from each registry
    Enum.each([:ares, :justice, :isir, :cuzk], fn registry ->
      if registry_data = results[registry] do
        output_registry_summary(registry, registry_data, options)
      end
    end)
  end

  defp output_registry_summary(registry, data, _options) do
    registry_name = registry_display_name(registry)

    case data do
      %{status: :success, data: registry_results} ->
        count = Enum.count(registry_results)
        say("#{registry_name}: #{count} results#{truncation_note(short_name(registry), data)}")

        if count > 0 and count <= 3 do
          Enum.each(registry_results, fn result ->
            summary = format_result_summary(result, registry)
            say("  • #{summary}")
          end)
        end

      %{status: :error, reason: reason} ->
        say("#{registry_name}: Error - #{inspect(reason)}")

      _ ->
        say("#{registry_name}: No data")
    end
  end

  defp output_business_summary(results, _options) do
    say("🏢 BUSINESS SEARCH RESULTS")

    if ares_data = Map.get(results, :ares) do
      say("Company: #{ares_data.name}")
      say("IČO: #{ares_data.ico}")
      say("Legal form: #{format_legal_form(ares_data.legal_form)}")
      say("Address: #{format_address(ares_data.address)}")

      if ares_data.vat_payer do
        say("VAT payer: Yes (DIČ: #{ares_data.dic})")
      end

      say("Registration date: #{ares_data.registration_date}")
    else
      say("ARES: NOT READ (#{Map.get(results, :ares_error)})")
    end

    say("")

    if justice_data = Map.get(results, :justice) do
      registration = justice_data.court_registration
      say("📋 Public register (or.justice.cz):")
      say("Name: #{justice_data.basic_info.name}")
      say("Legal form: #{format_legal_form(justice_data.basic_info.legal_form)}")
      say("File: #{registration.file_mark}, #{registration.court_name}")
      say("Registered: #{registration.registration_date}")

      if justice_data.statutory_representatives != [] do
        say("Statutory representatives:")

        Enum.each(justice_data.statutory_representatives, fn rep ->
          say("  • #{rep.name} (#{rep.function})")
        end)
      end
    else
      say("📋 Public register (or.justice.cz): NOT READ (#{Map.get(results, :justice_error)})")
    end
  end

  # Result of a business search by name: what each register returned.
  defp output_business_matches(results) do
    say("🏢 BUSINESS SEARCH RESULTS")

    ares_note =
      truncation_note("ARES", %{
        truncated: Map.get(results, :ares_truncated),
        stated_count: Map.get(results, :ares_stated_count)
      })

    say("ARES matches: #{length(results.ares_matches)}#{ares_note}")

    results.ares_matches
    |> Enum.take(10)
    |> Enum.each(&say("  • #{format_result_summary(&1, :ares)}"))

    say("Public register matches: #{length(results.justice_matches)}")

    results.justice_matches
    |> Enum.take(10)
    |> Enum.each(&say("  • #{format_detailed_item(&1, :justice)}"))
  end

  defp output_person_summary(results, _options) do
    say("👤 PERSON SEARCH RESULTS")

    if results.business_connections != [] do
      note =
        truncation_note("ARES", %{
          truncated: Map.get(results, :business_connections_truncated),
          stated_count: Map.get(results, :business_connections_stated_count)
        })

      say("Business connections: #{Enum.count(results.business_connections)}#{note}")

      Enum.take(results.business_connections, 3)
      |> Enum.each(fn business ->
        say("  • #{business.name} (#{business.ico})")
      end)
    end

    if results.court_records != [] do
      say("Court records: #{Enum.count(results.court_records)}")
    end

    if results.insolvency_records != [] do
      count = Enum.count(results.insolvency_records)

      note =
        truncation_note("ISIR", %{
          truncated: Map.get(results, :insolvency_truncated),
          stated_count: Map.get(results, :insolvency_stated_count)
        })

      say("⚠️  Insolvency records: #{count}#{note}")
    end

    if results.property_ownership != [] do
      say("Property ownership: #{Enum.count(results.property_ownership)} properties")
    end

    # An empty section above means "none found" only for a source that is
    # not listed here.
    Enum.each(Map.get(results, :errors, []), fn %{source: source, reason: reason} ->
      say("#{person_source_name(source)}: #{unread_source_note(reason)}")
    end)
  end

  # A source this client cannot query at all (InfoSoud has no party-name
  # search, GitLab #2124) was not checked; one whose lookup failed was not read.
  defp unread_source_note(:not_implemented),
    do: "NOT CHECKED (this lookup is not implemented; the source says nothing about the person)"

  defp unread_source_note(reason), do: "NOT READ (#{inspect(reason)})"

  # ISIR lists at most 50 debtors per request and ARES 100 subjects (GitLab
  # #2122); a list either of them cut off is not printed as if it were complete.
  defp truncation_note(source, %{truncated: true, stated_count: stated})
       when is_integer(stated) do
    " (#{source} stated #{stated}; only the first ones were returned, the list is incomplete)"
  end

  defp truncation_note(source, %{truncated: true}),
    do: " (#{source} cut the list off; it is incomplete)"

  defp truncation_note(_source, _data), do: ""

  defp short_name(registry), do: registry |> to_string() |> String.upcase()

  defp registry_list([]), do: "none"
  defp registry_list(registries), do: Enum.map_join(registries, ", ", &registry_display_name/1)

  defp output_detailed(results, options) do
    output_summary(results, options)
    say("")
    say("=== DETAILED RESULTS ===")
    say("")

    # The comprehensive result also has `:ares` and `:justice` keys (status
    # wrappers, not records), so it is matched first; a business lookup is
    # recognised by its `:consolidated` key.
    case results do
      %{summary: _summary} ->
        output_detailed_comprehensive(results)

      %{ares: ares, justice: justice, consolidated: _}
      when not is_nil(ares) and not is_nil(justice) ->
        output_detailed_business(ares, justice)

      _ ->
        say(inspect(results, pretty: true, limit: :infinity))
    end
  end

  # ARES leaves a field nil when its record does not carry it; print that, not an empty value.
  defp format_known(nil), do: "unknown (not in the ARES record)"
  defp format_known(value), do: to_string(value)

  defp output_detailed_business(ares_data, justice_data) do
    say("📊 DETAILED BUSINESS ANALYSIS")
    say("")

    say("ARES Data:")
    say("  Name: #{ares_data.name}")
    say("  IČO: #{ares_data.ico}")
    say("  DIČ: #{format_known(ares_data.dic)}")
    say("  VAT Payer: #{format_known(ares_data.vat_payer)}")
    say("  Status: #{format_known(ares_data.status)}")
    say("  Registration: #{format_known(ares_data.registration_date)}")
    say("  Address: #{format_address(ares_data.address)}")

    # nil means the ARES record carries no CZ-NACE codes: say so instead of raising on it.
    case ares_data.business_activities do
      [_ | _] = activities ->
        say("  Business Activities:")

        Enum.each(activities, fn activity ->
          main_indicator = if activity.main, do: " (MAIN)", else: ""
          say("    • #{activity.name || activity.code}#{main_indicator}")
        end)

      _none_or_unknown ->
        say("  Business Activities: not in the ARES record")
    end

    say("")
    say("Justice.cz Data:")

    if justice_data.statutory_representatives != [] do
      say("  Statutory Representatives:")

      Enum.each(justice_data.statutory_representatives, fn rep ->
        say("    • #{rep.name}")
        say("      Function: #{rep.function}")
        say("      From: #{rep.from_date}")
        if to_date = Map.get(rep, :to_date), do: say("      To: #{to_date}")
      end)
    end

    if justice_data.share_capital do
      say(
        "  Share Capital: #{justice_data.share_capital.amount} #{justice_data.share_capital.currency}"
      )
    end
  end

  defp output_detailed_comprehensive(results) do
    Enum.each([:ares, :justice, :isir, :cuzk], fn registry ->
      if registry_data = results[registry] do
        say("#{String.upcase(to_string(registry))} REGISTRY:")

        case registry_data do
          %{status: :success, data: data} ->
            if data == [] do
              say("  No results found")
            else
              Enum.each(data, fn item ->
                say("  • #{format_detailed_item(item, registry)}")
              end)
            end

          %{status: :error, reason: reason} ->
            say("  Error: #{inspect(reason)}")

          _ ->
            say("  No data available")
        end

        say("")
      end
    end)
  end

  defp output_json(results, _options) do
    Mix.shell().info(encode_json(results))
  end

  # Results carry tuples (error reasons) and Decimal amounts, which Jason
  # cannot encode as they are.
  defp encode_json(results) do
    results |> JsonSafe.convert() |> Jason.encode!(pretty: true)
  end

  defp save_to_file(results, filename, options) do
    content =
      case options.format do
        :json -> encode_json(results)
        _text -> transcript() <> "\n"
      end

    case File.write(filename, content) do
      :ok ->
        Mix.shell().info("Results saved to: #{filename}")

      {:error, reason} ->
        Mix.raise("Failed to save #{filename}: #{:file.format_error(reason)}")
    end
  end

  # Utility functions

  # Names of the comprehensive search's registries. Its :justice entry is the
  # public register (JusticeClient.search_commercial_register/1), not court
  # records (GitLab #2094 item 13).
  defp registry_display_name(:ares), do: "ARES (Business Registry)"
  defp registry_display_name(:justice), do: "Justice.cz (Public Register)"
  defp registry_display_name(:isir), do: "ISIR (Insolvency Registry)"
  defp registry_display_name(:cuzk), do: "ČÚZK (Property Registry)"
  defp registry_display_name(registry), do: String.upcase(to_string(registry))

  # In a person search, :justice is JusticeClient.search_court_decisions/1,
  # the InfoSoud court-decision lookup, not the public register. It is not
  # implemented (GitLab #2124), so it is always printed as NOT CHECKED.
  defp person_source_name(:justice), do: "Justice.cz (Court Decisions, InfoSoud)"
  defp person_source_name(source), do: registry_display_name(source)

  defp format_result_summary(result, :ares) do
    "#{result.name} (IČO: #{result.ico})"
  end

  defp format_result_summary(result, :justice) do
    "#{result.name} - #{result.court}"
  end

  defp format_result_summary(result, :isir) do
    "Case #{result.case_number}: #{result.debtor} (#{result.status})"
  end

  defp format_result_summary(result, :cuzk) do
    "#{result.address} - Owner: #{result.owner}"
  end

  defp format_result_summary(result, _registry) do
    inspect(result)
  end

  defp format_detailed_item(item, :ares) do
    "#{item.name} (IČO: #{item.ico}, DIČ: #{item.dic}) - #{format_address(item.address)}"
  end

  defp format_detailed_item(item, :justice) do
    state = if Map.get(item, :struck_off), do: "struck off (#{item.status})", else: "registered"
    "#{item.name} (IČO: #{item.ico}) - Court: #{item.court} - Status: #{state}"
  end

  defp format_detailed_item(item, :isir) do
    "Case: #{item.case_number} - Debtor: #{item.debtor} - Status: #{item.status} - Court: #{item.court}"
  end

  defp format_detailed_item(item, :cuzk) do
    "Address: #{item.address} - Parcel: #{item.parcel_number} - Owner: #{item.owner} - Area: #{item.area}"
  end

  defp format_detailed_item(item, _registry) do
    inspect(item)
  end

  defp format_legal_form(nil), do: "N/A"

  defp format_legal_form(%{name: name}), do: name

  defp format_legal_form(legal_form) when is_binary(legal_form), do: legal_form

  defp format_legal_form(_), do: "N/A"

  defp format_address(nil), do: "N/A"

  defp format_address(%{full_address: address}) when is_binary(address), do: address

  defp format_address(%{street: street, city: city}) when is_binary(street) and is_binary(city) do
    "#{street}, #{city}"
  end

  defp format_address(address) when is_binary(address), do: address

  defp format_address(_), do: "N/A"

  defp print_usage, do: Mix.shell().info(usage())

  defp usage do
    """
    Usage: mix prismatic.registry.search QUERY [OPTIONS]

    Search Czech registries for comprehensive due diligence.

    Examples:
      mix prismatic.registry.search "Martin Pavlik"
      mix prismatic.registry.search "REDACTED HOLDING" --type business
      mix prismatic.registry.search "25725882" --type business --ico
      mix prismatic.registry.search "Martin Pavlik" --format json --output report.json

    Options:
      --type TYPE        Search type: person, business, auto (default)
      --format FORMAT    Output format: summary (default), detailed, json
      --output FILE      Save results to file
      --timeout SECONDS  Seconds each registry gets, 1-300 (default: 60); a
                         registry slower than that is reported as not read
                         (--type business: the whole lookup)
      --verbose          Verbose output with debugging information
      --ico              The query is an IČO (for business searches)
      --registries LIST  Read only these of ares,justice,isir,cuzk (--type auto)
      --help             Show this help message

    --type property is refused: ČÚZK has no public search.
    """
  end
end
