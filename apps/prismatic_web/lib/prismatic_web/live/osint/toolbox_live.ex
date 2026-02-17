defmodule PrismaticWeb.Osint.ToolboxLive do
  @moduledoc """
  OSINT Toolbox LiveView - Unified access to all OSINT source adapters.

  Provides a searchable, filterable grid of all OSINT intelligence sources
  across Czech, Global, EU, UK, US, Sanctions, and Universal categories.
  Each tool can be executed directly from the UI with real-time results.

  Path: /osint/toolbox
  """

  use PrismaticWeb, :live_view

  require Logger

  @type tool :: %{
          name: String.t(),
          module: module(),
          category: String.t(),
          input_type: String.t(),
          description: String.t(),
          available: boolean(),
          api_style: :search | :provider
        }

  # Czech adapters - Source behaviour with search/2
  @czech_adapters [
    {"Ares", "Czech ARES business registry - company search by name, ICO, person"},
    {"Cedr", "Central registry of subsidies (CEDR) - subsidy and grant data"},
    {"Cnb", "Czech National Bank - regulated entity search"},
    {"CommercialRegister", "Commercial register - company filings and documents"},
    {"CommercialRegisterFallback", "Commercial register fallback - alternative data source"},
    {"CourtCases", "Czech court case records and judicial decisions"},
    {"Ctu", "Czech Telecommunication Office - telecom regulatory data"},
    {"Cuzk", "Czech cadastral office - land and property registry"},
    {"DatoveSchranky", "Data mailbox registry - electronic delivery system"},
    {"Dph", "VAT payer registry - value added tax verification"},
    {"Eru", "Energy Regulatory Office - energy sector entities"},
    {"Executors", "Czech executors registry - enforcement proceedings"},
    {"HlidacStatu", "Hlidac Statu - Czech government transparency watchdog"},
    {"Infodeska", "Official notice boards - municipal and government announcements"},
    {"Isir", "Insolvency registry - bankruptcy and insolvency proceedings"},
    {"Isvs", "Information systems of public administration registry"},
    {"Justice", "Czech Justice ministry - comprehensive legal entity data"},
    {"NespolehlivyPlatce", "Unreliable VAT payer list - tax fraud detection"},
    {"OrRegistry", "Trade registry (OR) - business entity registration"},
    {"Podnikatel", "Podnikatel.cz - business information aggregator"},
    {"RegistrSmluv", "Contract registry - public procurement contracts"},
    {"RejstrikFirem", "Business register - company registration data"},
    {"Res", "Register of economic subjects - statistical business data"},
    {"Rzp", "Trade licensing registry - business license verification"},
    {"SmartRouter", "Intelligent multi-source query router"},
    {"Sukl", "State Institute for Drug Control - pharmaceutical registry"},
    {"Szif", "State Agricultural Intervention Fund - agricultural subsidies"},
    {"Uohs", "Office for Protection of Competition - antitrust decisions"},
    {"VerejneZakazky", "Public procurement registry - government tenders"}
  ]

  # Global adapters - Provider behaviour with init/1 + run/2
  @global_adapters [
    {"Abuseipdb", "AbuseIPDB - IP address abuse and threat reports"},
    {"Ahmia", "Ahmia - Tor hidden service search engine"},
    {"AlienvaultOtx", "AlienVault OTX - open threat exchange intelligence"},
    {"BeneficialOwnershipRegistry", "Beneficial ownership - ultimate owner identification"},
    {"Bgpview", "BGPView - BGP routing and ASN intelligence"},
    {"Binaryedge", "BinaryEdge - internet-wide scanning and threat intelligence"},
    {"BingVisualSearch", "Bing Visual Search - reverse image search"},
    {"Bitcoinabuse", "Bitcoin Abuse - cryptocurrency fraud reporting"},
    {"BlockchainCom", "Blockchain.com - Bitcoin blockchain explorer"},
    {"Builtwith", "BuiltWith - website technology profiler"},
    {"Censys", "Censys - internet-wide scanning and certificate search"},
    {"Chainalysis", "Chainalysis - cryptocurrency investigation and compliance"},
    {"Clearbit", "Clearbit - company and person enrichment API"},
    {"Coingecko", "CoinGecko - cryptocurrency market data"},
    {"Coinmarketcap", "CoinMarketCap - crypto market intelligence"},
    {"CommonCrawl", "Common Crawl - web archive and crawl data"},
    {"CourtRecords", "Court records - international judicial database search"},
    {"Crtsh", "crt.sh - certificate transparency log search"},
    {"Crunchbase", "Crunchbase - startup and company funding data"},
    {"CrystalBlockchain", "Crystal Blockchain - crypto transaction analysis"},
    {"Dehashed", "DeHashed - leaked credentials and data breach search"},
    {"Dnsdumpster", "DNSDumpster - DNS reconnaissance and subdomain finder"},
    {"Domainbigdata", "DomainBigData - domain ownership intelligence"},
    {"Duckduckgo", "DuckDuckGo - privacy-focused search engine"},
    {"Elliptic", "Elliptic - crypto compliance and risk assessment"},
    {"Emailrep", "EmailRep - email address reputation scoring"},
    {"Etherscan", "Etherscan - Ethereum blockchain explorer"},
    {"ExifTool", "ExifTool - image metadata extraction and analysis"},
    {"ExploitDb", "Exploit-DB - vulnerability and exploit database"},
    {"Fullcontact", "FullContact - identity resolution and enrichment"},
    {"Gdelt", "GDELT Project - global event and media monitoring"},
    {"GithubCode", "GitHub Code - source code search across repositories"},
    {"GitlabCode", "GitLab Code - source code search on GitLab"},
    {"GoogleCustomSearch", "Google Custom Search - programmable web search"},
    {"GoogleSafebrowsing", "Google Safe Browsing - URL threat detection"},
    {"GoogleVision", "Google Vision - image recognition and analysis"},
    {"Greynoise", "GreyNoise - internet background noise analysis"},
    {"Hibp", "Have I Been Pwned - data breach notification service"},
    {"Hunter", "Hunter.io - email finder and domain search"},
    {"Intelligencex", "IntelligenceX - historical and darknet data search"},
    {"Ip2location", "IP2Location - IP geolocation and proxy detection"},
    {"Ipdata", "ipdata - IP address intelligence and geolocation"},
    {"Ipinfo", "IPinfo - IP address data and geolocation API"},
    {"Ipqualityscore", "IPQualityScore - fraud detection and IP reputation"},
    {"Ipstack", "ipstack - real-time IP to geolocation API"},
    {"LinkedinSalesNavigator", "LinkedIn Sales Navigator - professional network search"},
    {"MalwareBazaar", "MalwareBazaar - malware sample sharing platform"},
    {"Maxmind", "MaxMind - IP geolocation and fraud detection"},
    {"Newsapi", "NewsAPI - global news aggregation and search"},
    {"NpmRegistry", "npm Registry - Node.js package intelligence"},
    {"Numverify", "numverify - phone number validation and lookup"},
    {"Nvd", "NVD - National Vulnerability Database"},
    {"Onyphe", "ONYPHE - cyber defense search engine"},
    {"OpenCorporates", "OpenCorporates - global corporate registry search"},
    {"Passivetotal", "PassiveTotal - threat intelligence and enrichment"},
    {"Phishtank", "PhishTank - phishing URL verification"},
    {"PhoneReputation", "Phone Reputation - phone number fraud scoring"},
    {"Pipl", "Pipl - people search and identity verification"},
    {"Publicwww", "PublicWWW - source code search engine"},
    {"Pulsedive", "Pulsedive - threat intelligence aggregator"},
    {"Pypi", "PyPI - Python package intelligence"},
    {"Ripestat", "RIPEstat - internet routing and network data"},
    {"Robtex", "Robtex - DNS and network intelligence"},
    {"Securitytrails", "SecurityTrails - DNS and domain intelligence"},
    {"Shodan", "Shodan - internet-connected device search engine"},
    {"Snyk", "Snyk - vulnerability database for dependencies"},
    {"SocialSearcher", "Social Searcher - social media monitoring"},
    {"Spamhaus", "Spamhaus - IP and domain blocklist intelligence"},
    {"Spyonweb", "SpyOnWeb - website analytics and tracking intelligence"},
    {"Sslmate", "SSLMate - certificate transparency monitoring"},
    {"TeamCymru", "Team Cymru - network security intelligence"},
    {"Threatcrowd", "ThreatCrowd - open source threat intelligence"},
    {"Threatfox", "ThreatFox - IOC sharing platform"},
    {"Tineye", "TinEye - reverse image search engine"},
    {"TwilioLookup", "Twilio Lookup - phone number intelligence"},
    {"Urlhaus", "URLhaus - malicious URL sharing"},
    {"Urlscan", "urlscan.io - URL scanning and analysis"},
    {"Viewdns", "ViewDNS - DNS and IP intelligence tools"},
    {"Virustotal", "VirusTotal - file and URL malware analysis"},
    {"Walletexplorer", "WalletExplorer - Bitcoin wallet clustering"},
    {"WaybackMachine", "Wayback Machine - web archive historical search"},
    {"Whoisology", "Whoisology - WHOIS history and reverse lookups"},
    {"Zoomeye", "ZoomEye - cyberspace search engine"},
    {"Zoominfo", "ZoomInfo - B2B contact and company intelligence"}
  ]

  # Sanctions adapters - Source behaviour with search/2
  @sanctions_adapters [
    {"EuSanctions", "EU Consolidated Sanctions List - European Union sanctions"},
    {"OfacSdn", "OFAC SDN List - US Treasury sanctions database"},
    {"UnSanctions", "UN Security Council Sanctions - international sanctions"}
  ]

  # EU adapters - Source behaviour with search/2
  @eu_adapters [
    {"Ebr", "European Business Register - EU-wide company search"}
  ]

  # UK adapters - Source behaviour with search/2
  @uk_adapters [
    {"CompaniesHouse", "UK Companies House - British company registry"}
  ]

  # US adapters - Source behaviour with search/2
  @us_adapters [
    {"SecEdgar", "SEC EDGAR - US securities filings and disclosures"}
  ]

  # Universal adapters - Source behaviour with search/2
  @universal_adapters [
    {"EmailIntelligence", "Multi-source email intelligence aggregator"},
    {"EmailIntelligenceRateLimited", "Rate-limited email intelligence with backpressure"}
  ]

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    tools = build_tool_registry()
    categories = tools |> Enum.map(& &1.category) |> Enum.uniq() |> Enum.sort()

    socket =
      socket
      |> assign(:page_title, "OSINT Toolbox")
      |> assign(:tools, tools)
      |> assign(:categories, categories)
      |> assign(:selected_category, nil)
      |> assign(:search_query, "")
      |> assign(:selected_tool, nil)
      |> assign(:tool_input, "")
      |> assign(:tool_running, false)
      |> assign(:tool_results, nil)
      |> assign(:tool_error, nil)
      |> assign(:filtered_tools, tools)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # -- Event Handlers --

  @impl true
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_event("search", %{"value" => query}, socket) do
    filtered = filter_tools(socket.assigns.tools, socket.assigns.selected_category, query)
    {:noreply, socket |> assign(:search_query, query) |> assign(:filtered_tools, filtered)}
  end

  def handle_event("filter_category", %{"category" => ""}, socket) do
    filtered = filter_tools(socket.assigns.tools, nil, socket.assigns.search_query)
    {:noreply, socket |> assign(:selected_category, nil) |> assign(:filtered_tools, filtered)}
  end

  def handle_event("filter_category", %{"category" => category}, socket) do
    filtered = filter_tools(socket.assigns.tools, category, socket.assigns.search_query)

    {:noreply,
     socket |> assign(:selected_category, category) |> assign(:filtered_tools, filtered)}
  end

  def handle_event("select_tool", %{"tool" => tool_name}, socket) do
    tool = Enum.find(socket.assigns.tools, &(&1.name == tool_name))

    {:noreply,
     socket
     |> assign(:selected_tool, tool)
     |> assign(:tool_results, nil)
     |> assign(:tool_error, nil)}
  end

  def handle_event("run_tool", %{"input" => input}, socket) do
    tool = socket.assigns.selected_tool

    if is_nil(tool) do
      {:noreply, assign(socket, :tool_error, "No tool selected")}
    else
      pid = self()

      Task.start(fn ->
        result = execute_tool(tool, input)
        send(pid, {:tool_result, result})
      end)

      {:noreply,
       socket
       |> assign(:tool_running, true)
       |> assign(:tool_input, input)
       |> assign(:tool_results, nil)
       |> assign(:tool_error, nil)}
    end
  end

  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:tool_results, nil)
     |> assign(:tool_error, nil)}
  end

  # -- Info Handlers --

  @impl true
  @spec handle_info(term(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info({:tool_result, {:ok, results}}, socket) do
    {:noreply, socket |> assign(:tool_running, false) |> assign(:tool_results, results)}
  end

  def handle_info({:tool_result, {:error, reason}}, socket) do
    {:noreply,
     socket |> assign(:tool_running, false) |> assign(:tool_error, format_error(reason))}
  end

  def handle_info({:tool_result, other}, socket) do
    {:noreply, socket |> assign(:tool_running, false) |> assign(:tool_results, other)}
  end

  # -- Render --

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <div class="mb-6">
        <h1 class="text-2xl font-bold text-white">OSINT Toolbox</h1>
        <p class="text-gray-400 mt-1">
          <%= length(@tools) %> intelligence sources across <%= length(@categories) %> categories
        </p>
      </div>

      <!-- Search and Filter Bar -->
      <div class="flex flex-col lg:flex-row gap-4 mb-6">
        <input
          type="text"
          phx-keyup="search"
          phx-debounce="300"
          value={@search_query}
          placeholder="Search tools by name or description..."
          class="flex-1 bg-gray-800 border-gray-700 text-white rounded-lg px-4 py-2 focus:ring-blue-500 focus:border-blue-500"
        />
        <div class="flex flex-wrap gap-2">
          <button
            phx-click="filter_category"
            phx-value-category=""
            class={[
              "px-3 py-2 rounded-lg text-sm font-medium",
              if(@selected_category == nil,
                do: "bg-blue-600 text-white",
                else: "bg-gray-700 text-gray-300 hover:bg-gray-600"
              )
            ]}
          >
            All (<%= length(@tools) %>)
          </button>
          <%= for category <- @categories do %>
            <button
              phx-click="filter_category"
              phx-value-category={category}
              class={[
                "px-3 py-2 rounded-lg text-sm font-medium",
                if(@selected_category == category,
                  do: "bg-blue-600 text-white",
                  else: "bg-gray-700 text-gray-300 hover:bg-gray-600"
                )
              ]}
            >
              <%= category_display_name(category) %> (<%= Enum.count(@tools, &(&1.category == category)) %>)
            </button>
          <% end %>
        </div>
      </div>

      <!-- Stats Bar -->
      <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 mb-6">
        <div class="bg-gray-800 rounded-lg p-3 border border-gray-700">
          <div class="text-2xl font-bold text-white"><%= length(@filtered_tools) %></div>
          <div class="text-xs text-gray-400">Showing</div>
        </div>
        <div class="bg-gray-800 rounded-lg p-3 border border-gray-700">
          <div class="text-2xl font-bold text-green-400">
            <%= Enum.count(@filtered_tools, & &1.available) %>
          </div>
          <div class="text-xs text-gray-400">Available</div>
        </div>
        <div class="bg-gray-800 rounded-lg p-3 border border-gray-700">
          <div class="text-2xl font-bold text-yellow-400">
            <%= Enum.count(@filtered_tools, &(!&1.available)) %>
          </div>
          <div class="text-xs text-gray-400">Unavailable</div>
        </div>
        <div class="bg-gray-800 rounded-lg p-3 border border-gray-700">
          <div class="text-2xl font-bold text-blue-400"><%= length(@categories) %></div>
          <div class="text-xs text-gray-400">Categories</div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Tool Grid (left 2 cols) -->
        <div class="lg:col-span-2">
          <%= if @filtered_tools == [] do %>
            <div class="bg-gray-800/50 rounded-lg border border-gray-700 border-dashed p-12 text-center">
              <p class="text-gray-500 text-lg">No tools match your search</p>
              <p class="text-gray-600 text-sm mt-2">Try adjusting your search query or category filter</p>
            </div>
          <% else %>
            <div class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-3">
              <%= for tool <- @filtered_tools do %>
                <div
                  phx-click="select_tool"
                  phx-value-tool={tool.name}
                  class={[
                    "p-3 rounded-lg border cursor-pointer transition-all",
                    if(@selected_tool && @selected_tool.name == tool.name,
                      do: "border-blue-500 bg-gray-800 ring-1 ring-blue-500/50",
                      else: "border-gray-700 bg-gray-900 hover:border-gray-500 hover:bg-gray-800/80"
                    )
                  ]}
                >
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-sm font-semibold text-white truncate pr-2">
                      <%= tool.name %>
                    </span>
                    <span class={["text-xs px-2 py-0.5 rounded shrink-0", category_badge_class(tool.category)]}>
                      <%= tool.category %>
                    </span>
                  </div>
                  <p class="text-xs text-gray-400 line-clamp-2 mb-2"><%= tool.description %></p>
                  <div class="flex items-center justify-between">
                    <div class="flex items-center gap-2">
                      <span class={[
                        "w-2 h-2 rounded-full",
                        if(tool.available, do: "bg-green-500", else: "bg-yellow-500")
                      ]}>
                      </span>
                      <span class="text-xs text-gray-500">
                        <%= if tool.available, do: "Ready", else: "Not loaded" %>
                      </span>
                    </div>
                    <span class="text-xs text-gray-600"><%= tool.input_type %></span>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>

        <!-- Execution Panel (right col) -->
        <div class="lg:col-span-1">
          <%= if @selected_tool do %>
            <div class="bg-gray-800 rounded-lg border border-gray-700 p-4 sticky top-4">
              <div class="flex items-center justify-between mb-2">
                <h3 class="text-lg font-semibold text-white"><%= @selected_tool.name %></h3>
                <span class={["text-xs px-2 py-0.5 rounded", category_badge_class(@selected_tool.category)]}>
                  <%= @selected_tool.category %>
                </span>
              </div>
              <p class="text-sm text-gray-400 mb-1"><%= @selected_tool.description %></p>
              <div class="flex items-center gap-4 text-xs text-gray-500 mb-4">
                <span>Input: <span class="text-gray-300"><%= @selected_tool.input_type %></span></span>
                <span>API: <span class="text-gray-300"><%= @selected_tool.api_style %></span></span>
                <span class={if @selected_tool.available, do: "text-green-400", else: "text-yellow-400"}>
                  <%= if @selected_tool.available, do: "Available", else: "Not loaded" %>
                </span>
              </div>

              <form phx-submit="run_tool" class="space-y-3">
                <div>
                  <label class="block text-sm text-gray-300 mb-1">
                    Input (<%= @selected_tool.input_type %>)
                  </label>
                  <input
                    type="text"
                    name="input"
                    value={@tool_input}
                    placeholder={input_placeholder(@selected_tool.input_type)}
                    class="w-full bg-gray-900 border-gray-600 text-white rounded-lg px-3 py-2 text-sm focus:ring-blue-500 focus:border-blue-500"
                  />
                </div>
                <button
                  type="submit"
                  disabled={@tool_running or not @selected_tool.available}
                  class="w-full bg-blue-600 hover:bg-blue-700 disabled:bg-gray-600 disabled:cursor-not-allowed text-white font-medium rounded-lg px-4 py-2 text-sm transition-colors"
                >
                  <%= cond do %>
                    <% @tool_running -> %>
                      Running...
                    <% not @selected_tool.available -> %>
                      Module Not Loaded
                    <% true -> %>
                      Run Tool
                  <% end %>
                </button>
              </form>

              <%= if @tool_error do %>
                <div class="mt-4 p-3 bg-red-900/30 border border-red-700 rounded-lg">
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-sm font-medium text-red-400">Error</span>
                    <button phx-click="clear_results" class="text-xs text-red-500 hover:text-red-400">
                      Dismiss
                    </button>
                  </div>
                  <p class="text-sm text-red-300 break-all"><%= @tool_error %></p>
                </div>
              <% end %>

              <%= if @tool_results do %>
                <div class="mt-4">
                  <div class="flex items-center justify-between mb-2">
                    <h4 class="text-sm font-medium text-gray-300">Results</h4>
                    <button phx-click="clear_results" class="text-xs text-gray-500 hover:text-gray-400">
                      Clear
                    </button>
                  </div>
                  <pre class="bg-gray-900 rounded-lg p-3 text-xs text-green-400 overflow-auto max-h-96 whitespace-pre-wrap break-all"><%= format_results(@tool_results) %></pre>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="bg-gray-800/50 rounded-lg border border-gray-700 border-dashed p-8 text-center sticky top-4">
              <svg
                class="w-12 h-12 mx-auto text-gray-600 mb-3"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="1.5"
                  d="M21 21l-5.197-5.197m0 0A7.5 7.5 0 105.196 5.196a7.5 7.5 0 0010.607 10.607z"
                />
              </svg>
              <p class="text-gray-500 font-medium">Select a tool to begin</p>
              <p class="text-gray-600 text-sm mt-1">Click any tool card to configure and run it</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # -- Private: Tool Registry --

  @spec build_tool_registry() :: [tool()]
  defp build_tool_registry do
    czech = build_category_tools(@czech_adapters, "czech", [:Czech], :search)
    global = build_category_tools(@global_adapters, "global", [:Global], :provider)
    sanctions = build_category_tools(@sanctions_adapters, "sanctions", [:Sanctions], :search)
    eu = build_category_tools(@eu_adapters, "eu", [:EU], :search)
    uk = build_category_tools(@uk_adapters, "uk", [:UK], :search)
    us = build_category_tools(@us_adapters, "us", [:US], :search)
    universal = build_category_tools(@universal_adapters, "universal", [:Universal], :search)

    (czech ++ global ++ sanctions ++ eu ++ uk ++ us ++ universal)
    |> Enum.sort_by(& &1.name)
  end

  @spec build_category_tools([{String.t(), String.t()}], String.t(), [atom()], :search | :provider) ::
          [tool()]
  defp build_category_tools(adapter_list, category, namespace_parts, api_style) do
    Enum.map(adapter_list, fn {module_name, description} ->
      module =
        Module.concat([PrismaticOsintSources, Adapters] ++ namespace_parts ++ [String.to_atom(module_name)])

      %{
        name: humanize_name(module_name),
        module: module,
        category: category,
        input_type: infer_input_type(module_name),
        description: description,
        available: Code.ensure_loaded?(module),
        api_style: api_style
      }
    end)
  end

  # -- Private: Tool Execution --

  @spec execute_tool(tool(), String.t()) :: {:ok, term()} | {:error, term()}
  defp execute_tool(tool, input) do
    try do
      case tool.api_style do
        :search ->
          apply(tool.module, :search, [input, []])

        :provider ->
          case apply(tool.module, :init, [[]]) do
            {:ok, state} ->
              apply(tool.module, :run, [input, state])

            {:error, reason} ->
              {:error, "Init failed: #{inspect(reason)}"}
          end
      end
    rescue
      e ->
        Logger.warning("OSINT Toolbox: execution error for #{tool.name}: #{Exception.message(e)}")
        {:error, Exception.message(e)}
    catch
      :exit, reason ->
        {:error, "Process exited: #{inspect(reason)}"}

      kind, reason ->
        {:error, "#{kind}: #{inspect(reason)}"}
    end
  end

  # -- Private: Filtering --

  @spec filter_tools([tool()], String.t() | nil, String.t()) :: [tool()]
  defp filter_tools(tools, nil, ""), do: tools

  defp filter_tools(tools, nil, query) do
    q = String.downcase(query)

    Enum.filter(tools, fn t ->
      String.contains?(String.downcase(t.name), q) or
        String.contains?(String.downcase(t.description), q)
    end)
  end

  defp filter_tools(tools, category, query) do
    tools
    |> Enum.filter(&(&1.category == category))
    |> filter_tools(nil, query)
  end

  # -- Private: Formatting --

  @spec humanize_name(String.t()) :: String.t()
  defp humanize_name(name) do
    name
    |> String.replace(~r/([A-Z]+)([A-Z][a-z])/, "\\1 \\2")
    |> String.replace(~r/([a-z\d])([A-Z])/, "\\1 \\2")
    |> String.trim()
  end

  @spec infer_input_type(String.t()) :: String.t()
  defp infer_input_type(name) do
    downcased = String.downcase(name)

    cond do
      String.contains?(downcased, ["email", "emailrep", "hunter", "hibp", "fullcontact"]) ->
        "email"

      String.contains?(downcased, [
        "dns",
        "crt",
        "ssl",
        "whois",
        "domain",
        "builtwith",
        "urlscan",
        "publicwww",
        "securitytrails",
        "spyonweb",
        "sslmate",
        "viewdns"
      ]) ->
        "domain"

      String.contains?(downcased, [
        "shodan",
        "censys",
        "bgp",
        "ip2",
        "ipdata",
        "ipinfo",
        "ipstack",
        "ipquality",
        "abuseipdb",
        "greynoise",
        "onyphe",
        "ripestat",
        "maxmind",
        "spamhaus",
        "teamcymru",
        "robtex",
        "binaryedge"
      ]) ->
        "ip"

      String.contains?(downcased, ["numverify", "twilio", "phone"]) ->
        "phone"

      String.contains?(downcased, [
        "bitcoin",
        "ethereum",
        "etherscan",
        "blockchain",
        "wallet",
        "chainalysis",
        "crystal",
        "elliptic",
        "coingecko",
        "coinmarket"
      ]) ->
        "crypto"

      String.contains?(downcased, ["virus", "malware", "threat", "exploit", "urlhaus", "phish"]) ->
        "hash/url"

      String.contains?(downcased, ["social", "linkedin", "tineye", "bing", "exif", "google"]) ->
        "query"

      true ->
        "text"
    end
  end

  @spec format_results(term()) :: String.t()
  defp format_results(results) when is_map(results) do
    case Jason.encode(results, pretty: true) do
      {:ok, json} -> json
      {:error, _} -> inspect(results, pretty: true, limit: 500)
    end
  end

  defp format_results(results) when is_list(results) do
    case Jason.encode(results, pretty: true) do
      {:ok, json} -> json
      {:error, _} -> inspect(results, pretty: true, limit: 500)
    end
  end

  defp format_results(results) do
    inspect(results, pretty: true, limit: 500)
  end

  @spec format_error(term()) :: String.t()
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason, pretty: true, limit: 200)

  @spec category_badge_class(String.t()) :: String.t()
  defp category_badge_class("czech"), do: "bg-blue-900 text-blue-300"
  defp category_badge_class("global"), do: "bg-purple-900 text-purple-300"
  defp category_badge_class("sanctions"), do: "bg-red-900 text-red-300"
  defp category_badge_class("eu"), do: "bg-yellow-900 text-yellow-300"
  defp category_badge_class("uk"), do: "bg-green-900 text-green-300"
  defp category_badge_class("us"), do: "bg-indigo-900 text-indigo-300"
  defp category_badge_class("universal"), do: "bg-cyan-900 text-cyan-300"
  defp category_badge_class(_), do: "bg-gray-700 text-gray-300"

  @spec category_display_name(String.t()) :: String.t()
  defp category_display_name("czech"), do: "Czech"
  defp category_display_name("global"), do: "Global"
  defp category_display_name("sanctions"), do: "Sanctions"
  defp category_display_name("eu"), do: "EU"
  defp category_display_name("uk"), do: "UK"
  defp category_display_name("us"), do: "US"
  defp category_display_name("universal"), do: "Universal"
  defp category_display_name(other), do: String.capitalize(other)

  @spec input_placeholder(String.t()) :: String.t()
  defp input_placeholder("email"), do: "user@example.com"
  defp input_placeholder("domain"), do: "example.com"
  defp input_placeholder("ip"), do: "8.8.8.8"
  defp input_placeholder("phone"), do: "+420123456789"
  defp input_placeholder("crypto"), do: "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa"
  defp input_placeholder("hash/url"), do: "https://example.com or file hash"
  defp input_placeholder("query"), do: "Search query..."
  defp input_placeholder(_), do: "Enter search term..."
end
