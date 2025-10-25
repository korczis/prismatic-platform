defmodule PrismaticWeb.CatchLive do
  @moduledoc """
  Landing page for Prismatic Catch - Digital Due Diligence & Relationship Insights.

  Shows product overview, trust analysis features, pricing, and live demo.
  Integrates real backend for live trust score calculation and evidence analysis.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.Catch
  alias PrismaticWeb.LandingAI.RateLimiter
  alias PrismaticWeb.LandingAI.SessionManager
  alias PrismaticWeb.LandingAI.Telemetry

  require Logger

  @blackboard_topic "prismatic:catch_landing"

  @impl true
  def mount(_params, _session, socket) do
    # Generate unique demo case ID for this session
    demo_case_id = "demo-case-#{:erlang.unique_integer([:positive])}"

    # Generate or retrieve AI session ID for enhanced functionality
    {ai_session_id, socket} = SessionManager.get_or_create_session_id(socket)

    # Subscribe to real-time trust score updates
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, "catch:demo:#{demo_case_id}")
      Logger.info("Subscribed to demo case updates: #{demo_case_id}")

      # Subscribe to blackboard events for cross-module communication
      PrismaticWeb.Endpoint.subscribe(@blackboard_topic)

      # Subscribe to AI session events
      PrismaticWeb.Endpoint.subscribe("landing_ai:sessions:#{ai_session_id}")

      # Create AI session context in Blackboard for persistence
      SessionManager.create_session_context(ai_session_id, %{
        page_context: "catch_landing",
        demo_case_id: demo_case_id
      })

      # Emit telemetry for mount event
      :telemetry.execute(
        [:prismatic_web, :catch_landing, :mount],
        %{system_time: System.system_time()},
        %{
          demo_case_id: demo_case_id,
          ai_session_id: ai_session_id,
          connected: true
        }
      )

      Logger.debug("Catch landing mounted",
        demo_case_id: demo_case_id,
        ai_session_id: ai_session_id,
        blackboard_topic: @blackboard_topic
      )
    end

    # Initialize with demo data + enhanced AI state
    socket =
      socket
      |> assign(:page_title, "Prismatic Catch - Digital Due Diligence")
      |> assign(:demo_case_id, demo_case_id)
      |> assign(:demo_trust_score, 0.72)
      |> assign(:demo_contradictions, 3)
      |> assign(:demo_elapsed_days, 7)
      |> assign(:selected_plan, :free)
      |> assign(:demo_mode, :static)
      |> assign(:demo_evidence, [])
      |> assign(:demo_analyzing, false)
      |> assign(:demo_error, nil)
      # Enhanced AI Assistant state
      |> assign(:ai_session_id, ai_session_id)
      |> assign(:ai_chat_open, false)
      |> assign(:ai_messages, [])
      |> assign(:ai_processing, false)
      |> assign(:ai_stream_pid, nil)
      |> assign(:ai_error, nil)
      |> assign(:ai_context, %{
        session_type: :guest,
        context_type: :landing_page,
        features_discussed: [],
        message_count: 0,
        first_message_at: nil,
        last_activity_at: DateTime.utc_now()
      })
      |> assign_new(:demo_changeset, fn -> new_evidence_changeset() end)

    {:ok, socket}
  end

  @impl true
  def handle_event("start_live_demo", _params, socket) do
    Logger.info("Starting live demo")

    # Create a demo case with consent
    case create_demo_case(socket.assigns.demo_case_id) do
      {:ok, demo_case} ->
        Logger.info("Created demo case with ID: #{demo_case.id}")

        # Emit telemetry for demo activation
        :telemetry.execute(
          [:prismatic_web, :catch_landing, :demo_activated],
          %{count: 1, timestamp: System.system_time()},
          %{demo_case_id: demo_case.id, ai_session_id: socket.assigns.ai_session_id}
        )

        # Publish to blackboard for cross-module awareness
        PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          %{event: "demo_activated", payload: %{demo_case_id: demo_case.id}}
        )

        socket =
          socket
          |> assign(:demo_mode, :live)
          |> assign(:demo_case, demo_case)
          |> assign(:demo_case_id, demo_case.id)
          |> assign(:demo_evidence, [])
          |> assign(:demo_trust_score, 1.0)
          |> assign(:demo_contradictions, 0)
          |> assign(:demo_error, nil)
          |> put_flash(:info, "Živá ukázka aktivována - přidejte důkazy pro analýzu")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to create demo case: #{inspect(reason)}")

        socket =
          socket
          |> assign(:demo_error, "Nepodařilo se vytvořit demo případ")
          |> put_flash(:error, "Chyba při vytváření demo případu")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("add_demo_evidence", %{"evidence" => evidence_params}, socket) do
    Logger.info("Adding demo evidence: #{inspect(evidence_params)}")

    case add_evidence_to_demo(socket.assigns.demo_case_id, evidence_params) do
      {:ok, evidence} ->
        # Add evidence to list
        updated_evidence = [evidence | socket.assigns.demo_evidence]

        # Emit telemetry for evidence addition
        :telemetry.execute(
          [:prismatic_web, :catch_landing, :evidence_added],
          %{count: 1},
          %{
            demo_case_id: socket.assigns.demo_case_id,
            evidence_type: evidence_params["evidence_type"],
            source_count: length(updated_evidence)
          }
        )

        # Publish to blackboard
        PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          %{
            event: "evidence_added",
            payload: %{
              demo_case_id: socket.assigns.demo_case_id,
              evidence_count: length(updated_evidence)
            }
          }
        )

        # Trigger async trust analysis
        send(self(), {:analyze_trust, socket.assigns.demo_case_id})

        socket =
          socket
          |> assign(:demo_evidence, updated_evidence)
          |> assign(:demo_analyzing, true)
          |> assign(:demo_changeset, new_evidence_changeset())
          |> put_flash(:info, "Důkaz přidán - probíhá analýza...")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to add evidence: #{inspect(reason)}")

        socket = put_flash(socket, :error, "Chyba při přidávání důkazu")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("validate_evidence", %{"evidence" => evidence_params}, socket) do
    changeset =
      new_evidence_changeset()
      |> Ecto.Changeset.cast(evidence_params, [:text])
      |> Ecto.Changeset.validate_required([:text])
      |> Ecto.Changeset.validate_length(:text, min: 10, max: 1000)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :demo_changeset, changeset)}
  end

  @impl true
  def handle_event("reset_demo", _params, socket) do
    Logger.info("Resetting demo - cleaning up backend state")

    # Clean up backend demo case if exists
    if socket.assigns[:demo_case] do
      case_id = socket.assigns.demo_case.id
      Logger.info("Archiving demo case: #{case_id}")

      case Catch.get_case(case_id, socket.assigns.demo_case.created_by) do
        {:ok, demo_case} ->
          Catch.archive_case(demo_case)
          Logger.info("Demo case archived successfully")

        {:error, reason} ->
          Logger.warning("Failed to archive demo case: #{inspect(reason)}")
      end
    end

    # Generate new demo case ID for next live demo
    new_demo_case_id = "demo-case-#{:erlang.unique_integer([:positive])}"

    socket =
      socket
      |> assign(:demo_mode, :static)
      |> assign(:demo_case_id, new_demo_case_id)
      |> assign(:demo_case, nil)
      |> assign(:demo_evidence, [])
      |> assign(:demo_trust_score, 0.72)
      |> assign(:demo_contradictions, 3)
      |> assign(:demo_analyzing, false)
      |> assign(:demo_error, nil)
      |> assign(:demo_changeset, new_evidence_changeset())
      |> put_flash(:info, "Demo resetováno - backend vyčištěn")

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_ai_chat", _params, socket) do
    new_state = !socket.assigns.ai_chat_open

    socket =
      if new_state and Enum.empty?(socket.assigns.ai_messages) do
        # Add welcome message on first open
        welcome_message = %{
          role: :assistant,
          content:
            "Dobrý den! Jsem váš AI asistent pro Prismatic Catch. Mohu vám pomoci s:\n\n• Vysvětlením funkcí analýzy důvěry\n• Pochopením typů rozporů\n• Výběrem správného cenového plánu\n• Technickou podporou\n\nJak vám mohu pomoci?",
          timestamp: NaiveDateTime.utc_now()
        }

        socket
        |> assign(:ai_chat_open, new_state)
        |> assign(:ai_messages, [welcome_message])
      else
        assign(socket, :ai_chat_open, new_state)
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("send_ai_message", %{"message" => message}, socket) when byte_size(message) > 0 do
    trimmed_message = String.trim(message)
    session_id = socket.assigns.ai_session_id

    # Rate limiting check
    case RateLimiter.check_rate_limit(socket, session_id) do
      {:ok, socket} ->
        # Input validation
        cond do
          String.length(trimmed_message) < 1 ->
            {:noreply, put_flash(socket, :error, "Zpráva nesmí být prázdná")}

          String.length(trimmed_message) > 2000 ->
            {:noreply, put_flash(socket, :error, "Zpráva je příliš dlouhá (max 2000 znaků)")}

          true ->
            # Check session message limit
            case SessionManager.check_message_limit(session_id) do
              {:ok, :within_limit} ->
                process_ai_message(socket, trimmed_message)

              {:error, :limit_exceeded} ->
                error_message = """
                Dosáhli jste limitu zpráv pro toto sezení.
                Registrujte se zdarma pro neomezené využití AI asistenta.
                """

                socket =
                  socket
                  |> assign(:ai_error, error_message)
                  |> put_flash(:error, "Limit zpráv dosažen")

                {:noreply, socket}
            end
        end

      {:error, :rate_limited, retry_after_ms, socket} ->
        # Handle rate limiting
        retry_message = RateLimiter.format_rate_limit_message(retry_after_ms, :guest)

        socket =
          socket
          |> assign(:ai_error, retry_message)
          |> put_flash(:error, "Příliš mnoho požadavků")

        {:noreply, socket}

      {:error, :disabled, socket} ->
        # Rate limiting disabled, proceed
        process_ai_message(socket, trimmed_message)
    end
  end

  # Handle empty messages
  def handle_event("send_ai_message", _params, socket) do
    {:noreply, socket}
  end

  # Handle AI response success
  @impl true
  def handle_info({:ai_response_success, response_content}, socket) do
    ai_response = %{
      role: :assistant,
      content: response_content,
      timestamp: NaiveDateTime.utc_now()
    }

    socket =
      socket
      |> update(:ai_messages, &(&1 ++ [ai_response]))
      |> assign(:ai_processing, false)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:analyze_trust, case_id}, socket) do
    Logger.info("Analyzing trust for case: #{case_id}")

    case Catch.quick_trust_score(case_id) do
      {:ok, %{consistency_score: score, trust_shift_delta: _delta}} ->
        # Count contradictions from analysis
        contradictions_count =
          case Catch.analyze_trust(case_id) do
            {:ok, %{contradictions: contradictions}} -> length(contradictions)
            {:error, _} -> 0
          end

        socket =
          socket
          |> assign(:demo_trust_score, score)
          |> assign(:demo_contradictions, contradictions_count)
          |> assign(:demo_analyzing, false)
          |> put_flash(:info, "Analýza dokončena: skóre důvěry #{round(score * 100)}%")

        {:noreply, socket}

      {:error, :no_evidence} ->
        socket = assign(socket, :demo_analyzing, false)

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Trust analysis failed: #{inspect(reason)}")

        socket =
          socket
          |> assign(:demo_analyzing, false)
          |> put_flash(:error, "Chyba při analýze důvěry")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:trust_score_updated, score, contradictions}, socket) do
    Logger.info("Real-time trust score update: #{score}, contradictions: #{contradictions}")

    socket =
      socket
      |> assign(:demo_trust_score, score)
      |> assign(:demo_contradictions, contradictions)
      |> assign(:demo_analyzing, false)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:ai_response_error, _reason}, socket) do
    # Generate context-aware fallback response
    # Get last user message to determine appropriate fallback
    user_message =
      socket.assigns.ai_messages
      |> Enum.reverse()
      |> Enum.find(&(&1.role == :user))

    fallback_content =
      if user_message do
        generate_fallback_response(user_message.content)
      else
        generate_fallback_response("")
      end

    fallback_message = %{
      role: :assistant,
      content: fallback_content,
      timestamp: NaiveDateTime.utc_now()
    }

    socket =
      socket
      |> update(:ai_messages, &(&1 ++ [fallback_message]))
      |> assign(:ai_processing, false)

    {:noreply, socket}
  end

  # Catch-all for unknown messages (error resilience)
  @impl true
  def handle_info(msg, socket) do
    Logger.debug("CatchLive: Ignoring unknown message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Helper Functions

  defp process_ai_message(socket, user_message) do
    # Add user message to conversation
    user_msg = %{
      role: :user,
      content: user_message,
      timestamp: NaiveDateTime.utc_now()
    }

    socket =
      socket
      |> update(:ai_messages, &(&1 ++ [user_msg]))
      |> assign(:ai_processing, true)

    # Get session ID for telemetry
    session_id = socket.assigns[:ai_session_id]
    messages = socket.assigns.ai_messages

    # Spawn async task to call AI
    parent = self()

    Task.start(fn ->
      case call_openai_chat(messages) do
        {:ok, response} ->
          # Record conversation turn for analytics
          if session_id do
            SessionManager.record_conversation_turn(
              session_id,
              user_message,
              response
            )
          end

          send(parent, {:ai_response_success, response})

        {:error, reason} ->
          send(parent, {:ai_response_error, reason})
      end
    end)

    {:noreply, socket}
  end

  defp call_openai_chat(messages) do
    # Convert messages to OpenAI format
    openai_messages =
      Enum.map(messages, fn msg ->
        %{
          role: to_string(msg.role),
          content: msg.content
        }
      end)

    # Add system message for context
    system_message = %{
      role: "system",
      content: """
      Jsi AI asistent pro Prismatic Catch - platformu pro digitální due diligence a analýzu důvěry.
      Odpovídej profesionálně, stručně a v češtině.
      Zaměř se na funkce platformy: analýzu důkazů, detekci rozporů a vyhodnocení důvěryhodnosti vztahů.
      """
    }

    all_messages = [system_message | openai_messages]

    # Call OpenAI API
    opts = %{
      # Fast and cost-effective model
      model: "gpt-4o-mini",
      temperature: 0.7,
      max_tokens: 500,
      stream?: false
    }

    case PrismaticWeb.LLM.Providers.OpenAIAdapter.chat(all_messages, opts) do
      {:ok, %{content: content}} when is_binary(content) ->
        {:ok, content}

      {:ok, _response} ->
        {:error, :invalid_response}

      {:error, reason} ->
        Logger.error("OpenAI API error: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("AI chat error: #{inspect(error)}")
      {:error, :ai_unavailable}
  end

  defp generate_fallback_response(user_message) do
    message_lower = String.downcase(user_message)

    cond do
      String.contains?(message_lower, ["cena", "plán", "kolik", "platit", "tarif", "price", "pricing"]) ->
        """
        **Cenové plány Prismatic Catch:**

        **Free** - 0 Kč/měsíc
        • 3 případy měsíčně
        • Základní analýza důvěry
        • Detekce rozporů

        **Professional** - 990 Kč/měsíc
        • 50 případů měsíčně
        • Pokročilá analýza vztahů
        • API přístup

        **Enterprise** - Individuální cena
        • Neomezené případy
        • Dedikovaná podpora
        • On-premise řešení

        Chcete vědět více o konkrétním plánu?
        """

      String.contains?(message_lower, ["jak", "funguje", "použití", "začít", "how", "start"]) ->
        """
        **Jak Prismatic Catch funguje:**

        1. **Zadejte údaje** - IČO, jméno nebo email osoby/firmy
        2. **Automatická analýza** - Systém prohledá veřejné zdroje
        3. **Detekce rozporů** - AI najde nesrovnalosti ve výpovědích
        4. **Skóre důvěry** - Získáte přehledné hodnocení 0-100%

        **Klíčové funkce:**
        • Epistemická analýza konzistence
        • Analýza důkazů a zdrojů
        • Detekce logických rozporů
        • Grafová vizualizace vztahů

        Zkusit můžete hned zadáním IČO do vyhledávání nahoře.
        """

      String.contains?(message_lower, ["důvěra", "trust", "skóre", "score", "hodnocení"]) ->
        """
        **Skóre důvěry - jak to funguje?**

        Prismatic Catch analyzuje konzistenci výpovědí a dat z různých zdrojů:

        • **0-40%** - Nízká důvěra, významné rozpory
        • **41-70%** - Střední důvěra, menší nesrovnalosti
        • **71-100%** - Vysoká důvěra, konzistentní data

        Systém využívá:
        ✓ Veřejné registry (ARES, Justice.cz)
        ✓ Mediální zdroje
        ✓ Korporátní vazby
        ✓ Historii změn

        Každé tvrzení je verifikováno proti minimálně 3 nezávislým zdrojům.
        """

      String.contains?(message_lower, ["zdroje", "data", "sources", "odkud"]) ->
        """
        **Zdroje dat Prismatic Catch:**

        **Veřejné registry:**
        • ARES (Administrativní registr ekonomických subjektů)
        • Justice.cz (Sbírka listin, insolvenční rejstřík)
        • Katastr nemovitostí

        **Mediální zdroje:**
        • Veřejně dostupné články
        • Tiskové zprávy
        • Výroční zprávy

        **Ověřování:**
        • Cross-reference mezi zdroji
        • Časová konzistence
        • Detekce manipulace

        Všechna data jsou z veřejných zdrojů - neinvazivní due diligence.
        """

      String.contains?(message_lower, ["kontakt", "podpora", "support", "pomoc", "help"]) ->
        """
        **Potřebujete pomoc?**

        📧 **Email:** support@prismatic-platform.com
        📱 **Telefon:** +420 XXX XXX XXX
        🌐 **Web:** https://prismatic-platform.com

        **Další možnosti:**
        • Live chat (po-pá 9:00-17:00)
        • Dokumentace a návody
        • Video tutoriály
        • FAQ sekce

        Co konkrétně vás zajímá?
        """

      String.contains?(message_lower, ["api", "integrace", "integration"]) ->
        """
        **API a integrace:**

        Prismatic Catch nabízí RESTful API pro:
        • Automatizované prověrky
        • Hromadné analýzy
        • Integrace s CRM systémy
        • Webhook notifikace

        **Dostupné v plánu:**
        • Professional a vyšší
        • API klíče a dokumentace
        • Rate limiting dle plánu

        Zaujalo vás? Kontaktujte nás pro demo API.
        """

      String.contains?(message_lower, ["bezpečnost", "security", "gdpr", "ochrana", "privacy"]) ->
        """
        **Bezpečnost a ochrana dat:**

        ✓ **GDPR compliant** - Plná shoda s EU regulacemi
        ✓ **Šifrování** - AES-256 pro data at rest
        ✓ **TLS 1.3** - Bezpečný přenos dat
        ✓ **Audit trail** - Kompletní log všech akcí
        ✓ **2FA** - Dvoufaktorové ověření

        **Zásady:**
        • Minimalizace osobních dat
        • Právo na zapomenutí
        • Transparentnost zpracování
        • Žádné sledování uživatelů

        Analyzujeme pouze veřejně dostupná data.
        """

      # Default response
      true ->
        """
        Děkuji za váš dotaz! Jsem AI asistent Prismatic Catch.

        **Mohu vám pomoci s:**
        • Vysvětlením funkcí platformy
        • Informacemi o cenách a plánech
        • Návody k použití
        • Technickou podporou

        **Často kladené dotazy:**
        • "Kolik to stojí?"
        • "Jak to funguje?"
        • "Jaké jsou zdroje dat?"
        • "Je to bezpečné?"

        Zkuste se zeptat na cokoli kolem Prismatic Catch!
        """
    end
  end

  defp create_demo_case(_case_id) do
    # Create a demo case
    # Note: Ecto will auto-generate the ID, we use the session case_id for tracking
    Catch.create_case(%{
      title: "Demo: Živá analýza důvěry",
      note: "Interaktivní ukázka Prismatic Catch",
      consent: true,
      consent_text: "Demo případ - souhlas uživatele pro ukázku",
      created_by: Ecto.UUID.generate()
    })
  end

  defp add_evidence_to_demo(case_id, %{"text" => text}) when is_binary(text) do
    Catch.add_evidence(case_id, %{
      type: :text,
      extracted_text: text,
      meta: %{
        source: "demo_input",
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      }
    })
  end

  defp add_evidence_to_demo(_case_id, _params), do: {:error, :invalid_params}

  defp new_evidence_changeset do
    data = %{}
    types = %{text: :string}

    Ecto.Changeset.cast({data, types}, %{}, [:text])
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Hero Section - Flowbite Compliant -->
      <section class="bg-white dark:bg-gray-900">
        <div class="py-8 px-4 mx-auto max-w-screen-xl text-center lg:py-16 lg:px-12">
          <!-- Badge -->
          <div
            class="inline-flex justify-between items-center py-1 px-1 pr-4 mb-7 text-sm text-gray-700 bg-gray-100 rounded-full dark:bg-gray-800 dark:text-white hover:bg-gray-200 dark:hover:bg-gray-700"
            role="alert"
          >
            <span class="text-xs bg-blue-600 rounded-full text-white px-4 py-1.5 mr-3">Nové</span>
            <span class="text-sm font-medium">Epistemologický framework pro důvěru</span>
            <.icon name="hero-arrow-right" class="ml-2 w-5 h-5" />
          </div>
          
    <!-- Main Title -->
          <h1 class="mb-4 text-4xl font-extrabold tracking-tight leading-none text-gray-900 md:text-5xl lg:text-6xl dark:text-white">
            Prismatic <span class="text-blue-600 dark:text-blue-500">Catch</span>
          </h1>

          <p class="mb-4 text-2xl font-bold text-gray-600 lg:text-3xl dark:text-gray-400">
            Digital Due Diligence & Relationship Insights
          </p>

          <div class="mb-8 text-lg font-normal text-gray-500 lg:text-xl sm:px-16 xl:px-48 dark:text-gray-400 text-center space-y-2">
            <p>Epistemická analýza konzistence výpovědí.</p>
            <p>Měříme důvěru, ne drby.</p>
            <p>Nástroj pro ověření pravdy, ne pro sledování.</p>
          </div>
          
    <!-- CTA Buttons - Flowbite Style -->
          <div class="flex flex-col mb-8 lg:mb-16 space-y-4 sm:flex-row sm:justify-center sm:space-y-0 sm:space-x-4">
            <a
              href="/users/register"
              class="inline-flex justify-center items-center py-3 px-5 text-base font-medium text-center text-white rounded-lg bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 dark:focus:ring-blue-900"
            >
              <.icon name="hero-rocket-launch" class="mr-2 -ml-1 w-5 h-5" /> Začít zdarma
            </a>
            <a
              href="#demo"
              class="inline-flex justify-center items-center py-3 px-5 text-base font-medium text-center text-gray-900 rounded-lg border border-gray-300 hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 dark:text-white dark:border-gray-700 dark:hover:bg-gray-700 dark:focus:ring-gray-800"
            >
              <.icon name="hero-play-circle" class="mr-2 -ml-1 w-5 h-5" /> Ukázka
            </a>
          </div>
          
    <!-- Trust Gauge Hero -->
          <div class="mt-12">
            <.trust_gauge_hero score={@demo_trust_score} />
          </div>
        </div>
      </section>
      
    <!-- Features Section - Flowbite Grid -->
      <section class="bg-white dark:bg-gray-900">
        <div class="py-8 px-4 mx-auto max-w-screen-xl sm:py-16 lg:px-6">
          <div class="max-w-screen-md mb-8 lg:mb-16 text-center mx-auto">
            <h2 class="mb-4 text-4xl tracking-tight font-extrabold text-gray-900 dark:text-white">
              Jak to funguje
            </h2>
            <p class="text-gray-500 sm:text-xl dark:text-gray-400">
              Epistemologický framework pro důvěru
            </p>
          </div>

          <div class="space-y-8 md:grid md:grid-cols-2 lg:grid-cols-3 md:gap-12 md:space-y-0">
            <.feature_card
              icon="hero-document-text"
              title="1. Nahrání evidence"
              description="Screenshots, texty, URL, fotky. S explicitním souhlasem. Bez surveillance."
            />
            <.feature_card
              icon="hero-chart-bar"
              title="2. AI analýza"
              description="LLM detekuje časové, logické, sémantické a behaviorální rozpory."
            />
            <.feature_card
              icon="hero-shield-check"
              title="3. Trust Score"
              description="0-100% skóre konzistence s vysvětlením a citacemi zdrojů."
            />
          </div>
          
    <!-- Contradiction Types -->
          <div class="mt-16">
            <div class="max-w-screen-md mb-8 lg:mb-16 text-center mx-auto">
              <h3 class="mb-4 text-3xl tracking-tight font-bold text-gray-900 dark:text-white">
                4 typy rozporů
              </h3>
            </div>
            <div class="grid gap-6 md:grid-cols-2 lg:gap-12">
              <.contradiction_type_card
                type="Temporal"
                description="Timeline nemožnosti - člověk nemůže být na dvou místech najednou"
                severity="medium"
              />
              <.contradiction_type_card
                type="Logical"
                description="Vzájemně exkluzivní tvrzení - 'nikdy' vs 'někdy'"
                severity="high"
              />
              <.contradiction_type_card
                type="Semantic"
                description="Změny hodnot/závazků bez vysvětlení"
                severity="low"
              />
              <.contradiction_type_card
                type="Behavioral"
                description="Činy vs tvrzení - porušené závazky"
                severity="high"
              />
            </div>
          </div>
        </div>
      </section>
      
    <!-- Demo Section - Flowbite Grid -->
      <section id="demo" class="bg-gray-50 dark:bg-gray-800">
        <div class="py-8 px-4 mx-auto max-w-screen-xl lg:py-16 lg:px-6">
          <div class="text-center">
            <h2 class="text-3xl font-bold tracking-tight text-gray-900 dark:text-white sm:text-4xl">
              {if @demo_mode == :live, do: "Živá Ukázka", else: "Live Demo"}
            </h2>
            <p class="mt-4 text-lg text-gray-600 dark:text-gray-300">
              {if @demo_mode == :live,
                do: "Vyzkoušejte analýzu důvěry v reálném čase",
                else: "Příklad analýzy časového rozporu"}
            </p>

            <%= if @demo_mode == :static do %>
              <div class="mt-6">
                <button
                  phx-click="start_live_demo"
                  type="button"
                  aria-label="Spustit interaktivní živou ukázku analýzy důvěry"
                  class="inline-flex items-center gap-2 rounded-lg bg-blue-600 px-6 py-3 text-base font-semibold text-white shadow-lg hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:ring-offset-2 transition-all"
                >
                  <.icon name="hero-play" class="h-5 w-5" aria-hidden="true" /> Spustit živou ukázku
                </button>
              </div>
            <% end %>
          </div>

          <div class="mx-auto mt-16 max-w-4xl">
            <%= if @demo_mode == :static do %>
              <.demo_analysis
                score={@demo_trust_score}
                contradictions={@demo_contradictions}
                elapsed_days={@demo_elapsed_days}
              />
            <% else %>
              <.live_demo_interface
                case_id={@demo_case_id}
                evidence={@demo_evidence}
                trust_score={@demo_trust_score}
                contradictions={@demo_contradictions}
                analyzing={@demo_analyzing}
                changeset={@demo_changeset}
              />
            <% end %>
          </div>
        </div>
      </section>
      
    <!-- Pricing Section - Flowbite Grid -->
      <section class="bg-white dark:bg-gray-900">
        <div class="py-8 px-4 mx-auto max-w-screen-xl lg:py-16 lg:px-6">
          <div class="mx-auto max-w-screen-md text-center mb-8 lg:mb-12">
            <h2 class="mb-4 text-4xl tracking-tight font-extrabold text-gray-900 dark:text-white">
              Cenové plány
            </h2>
            <p class="mb-5 font-light text-gray-500 sm:text-xl dark:text-gray-400">
              Od osobního použití po enterprise
            </p>
          </div>

          <div class="space-y-8 lg:grid lg:grid-cols-3 sm:gap-6 xl:gap-10 lg:space-y-0">
            <.pricing_card
              name="Free"
              price="0 Kč"
              period="navždy"
              features={[
                "3 případy/měsíc",
                "10 evidencí/případ",
                "Základní trust score",
                "48h zpracování"
              ]}
              cta="Začít zdarma"
              highlighted={false}
            />
            <.pricing_card
              name="Pro"
              price="490 Kč"
              period="měsíc"
              features={[
                "Neomezené případy",
                "Neomezené evidence",
                "Pokročilá analýza rozporů",
                "Timeline vizualizace",
                "Export PDF",
                "Real-time zpracování",
                "Prioritní podpora"
              ]}
              cta="Koupit Pro"
              highlighted={true}
            />
            <.pricing_card
              name="Enterprise"
              price="Na míru"
              period=""
              features={[
                "Vše z Pro +",
                "White-label",
                "API přístup",
                "Custom thresholdy",
                "Audit trail",
                "SSO integrace",
                "SLA 99.9%",
                "Dedikovaný support"
              ]}
              cta="Kontaktovat"
              highlighted={false}
            />
          </div>
        </div>
      </section>
      
    <!-- Philosophy Section -->
      <section class="bg-blue-50 dark:bg-blue-900/20 py-24">
        <div class="mx-auto max-w-4xl px-4 sm:px-6 lg:px-8">
          <blockquote class="text-center">
            <p class="text-2xl font-medium text-gray-900 dark:text-white sm:text-3xl">
              "Prismatic měří teplotu vesmíru.<br /> Catch měří teplotu svědomí.<br /><br />
              Když se oba protnou, vzniká termometr integrity."
            </p>
            <footer class="mt-8">
              <p class="text-base text-gray-600 dark:text-gray-400">
                — Epistemologický framework
              </p>
            </footer>
          </blockquote>
        </div>
      </section>
      
    <!-- CTA Section -->
      <section class="relative isolate overflow-hidden bg-gray-900 py-24 sm:py-32">
        <div class="absolute inset-0 bg-grid-white/[0.05] bg-[size:20px_20px]"></div>
        <div class="relative mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <div class="text-center">
            <h2 class="text-3xl font-bold tracking-tight text-white sm:text-4xl">
              Připraveni ověřit pravdu?
            </h2>
            <p class="mx-auto mt-6 max-w-2xl text-lg leading-8 text-gray-300">
              Začněte zdarma. Bez kreditní karty. Export prvního případu na nás.
            </p>
            <div class="mt-10 flex items-center justify-center gap-x-6">
              <a
                href="/users/register"
                class="rounded-lg bg-blue-600 px-8 py-3 text-base font-semibold text-white shadow-lg hover:bg-blue-500 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:ring-offset-2 focus:ring-offset-gray-900 transition-all"
              >
                Začít zdarma
              </a>
              <a href="/contact" class="text-base font-semibold leading-7 text-white">
                Kontaktovat nás <span aria-hidden="true">→</span>
              </a>
            </div>
          </div>
        </div>
      </section>
      
    <!-- AI Chat Assistant - PREMIUM FEATURE -->
      <.ai_chat_panel
        open={@ai_chat_open}
        messages={@ai_messages}
        processing={@ai_processing}
      />
    </div>
    """
  end

  # Components

  defp trust_gauge_hero(assigns) do
    ~H"""
    <div class="w-full max-w-sm mx-auto bg-white border border-gray-200 rounded-lg shadow dark:bg-gray-800 dark:border-gray-700 p-6">
      <div class="text-center">
        <!-- Flowbite Badge -->
        <span class="inline-flex items-center gap-2 bg-blue-100 text-blue-800 text-sm font-medium px-3 py-1 rounded-full dark:bg-blue-900 dark:text-blue-300">
          <.icon name="hero-shield-check" class="w-4 h-4" /> Trust Score Demo
        </span>
        
    <!-- Trust Gauge -->
        <div class="mt-6 mb-6">
          <.trust_gauge score={@score} size="large" />
        </div>
        
    <!-- Stats Grid - Flowbite Card Style -->
        <div class="grid grid-cols-3 gap-3">
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{round(@score * 100)}%</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Důvěra</div>
          </div>
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">7</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Dnů</div>
          </div>
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-3">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">3</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Rozpory</div>
          </div>
        </div>

        <p class="mt-4 text-sm text-gray-500 dark:text-gray-400 font-medium">
          Real-time epistemická konzistence s AI analýzou
        </p>
      </div>
    </div>
    """
  end

  defp trust_gauge(assigns) do
    # Default size if not specified
    assigns = assign_new(assigns, :size, fn -> "medium" end)

    # Calculate gauge dimensions
    {radius, stroke_width, font_size} =
      case assigns.size do
        "small" -> {40, 8, "text-2xl"}
        "medium" -> {60, 10, "text-4xl"}
        "large" -> {80, 12, "text-5xl"}
      end

    circumference = 2 * :math.pi() * radius
    offset = circumference * (1 - assigns.score)

    # Color based on score
    {color_class, stroke_color} =
      cond do
        assigns.score >= 0.8 -> {"text-green-500", "stroke-green-500"}
        assigns.score >= 0.5 -> {"text-yellow-500", "stroke-yellow-500"}
        assigns.score >= 0.2 -> {"text-orange-500", "stroke-orange-500"}
        true -> {"text-red-500", "stroke-red-500"}
      end

    assigns =
      assigns
      |> assign(:radius, radius)
      |> assign(:stroke_width, stroke_width)
      |> assign(:font_size, font_size)
      |> assign(:circumference, circumference)
      |> assign(:offset, offset)
      |> assign(:color_class, color_class)
      |> assign(:stroke_color, stroke_color)

    ~H"""
    <div class="relative inline-flex items-center justify-center">
      <svg
        class="transform -rotate-90"
        width={(@radius + @stroke_width) * 2}
        height={(@radius + @stroke_width) * 2}
      >
        <!-- Background circle -->
        <circle
          cx={@radius + @stroke_width}
          cy={@radius + @stroke_width}
          r={@radius}
          stroke="currentColor"
          stroke-width={@stroke_width}
          fill="none"
          class="text-gray-200 dark:text-gray-700"
        />
        <!-- Progress circle -->
        <circle
          cx={@radius + @stroke_width}
          cy={@radius + @stroke_width}
          r={@radius}
          stroke="currentColor"
          stroke-width={@stroke_width}
          fill="none"
          class={@stroke_color}
          stroke-dasharray={@circumference}
          stroke-dashoffset={@offset}
          stroke-linecap="round"
          style="transition: stroke-dashoffset 0.5s ease"
        />
      </svg>
      <div class="absolute inset-0 flex items-center justify-center">
        <span class={"font-bold #{@font_size} #{@color_class}"}>
          {round(@score * 100)}%
        </span>
      </div>
    </div>
    """
  end

  defp feature_card(assigns) do
    ~H"""
    <div class="rounded-xl bg-white dark:bg-gray-800 p-6 shadow-md ring-1 ring-gray-200 dark:ring-gray-700 hover:shadow-lg hover:ring-blue-500 dark:hover:ring-blue-400 transition-all duration-300">
      <div class="flex justify-center items-center mb-4 w-12 h-12 rounded-full bg-gradient-to-br from-blue-100 to-indigo-100 dark:from-blue-900 dark:to-indigo-900">
        <.icon name={@icon} class="w-6 h-6 text-blue-600 dark:text-blue-300" />
      </div>
      <h3 class="mb-3 text-xl font-bold text-gray-900 dark:text-white">
        {@title}
      </h3>
      <p class="text-sm text-gray-600 dark:text-gray-400 leading-relaxed">
        {@description}
      </p>
    </div>
    """
  end

  defp contradiction_type_card(assigns) do
    severity_colors =
      case assigns.severity do
        "low" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-300"
        "medium" -> "bg-orange-100 text-orange-800 dark:bg-orange-900/30 dark:text-orange-300"
        "high" -> "bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      end

    assigns = assign(assigns, :severity_colors, severity_colors)

    ~H"""
    <div class="rounded-xl bg-white dark:bg-gray-800 p-6 shadow-md border border-gray-200 dark:border-gray-700 hover:shadow-xl hover:border-blue-300 dark:hover:border-blue-600 transition-all duration-300 hover:-translate-y-1 cursor-default">
      <div class="flex items-center justify-between mb-3">
        <h4 class="text-lg font-semibold text-gray-900 dark:text-white">
          {@type}
        </h4>
        <span class={"rounded-full px-3 py-1 text-xs font-semibold shadow-sm #{@severity_colors}"}>
          {String.upcase(@severity)}
        </span>
      </div>
      <p class="text-sm text-gray-600 dark:text-gray-300 leading-relaxed">
        {@description}
      </p>
    </div>
    """
  end

  defp demo_analysis(assigns) do
    trust_level =
      cond do
        assigns.score >= 0.8 -> "vysoká"
        assigns.score >= 0.5 -> "střední"
        assigns.score >= 0.2 -> "nízká"
        true -> "kritická"
      end

    assigns = assign(assigns, :trust_level, trust_level)

    ~H"""
    <div class="rounded-2xl bg-white dark:bg-gray-800 p-8 shadow-xl ring-1 ring-gray-200 dark:ring-gray-700">
      <div class="flex items-center justify-between">
        <h3 class="text-2xl font-bold text-gray-900 dark:text-white">
          Analýza konzistence
        </h3>
        <.trust_gauge score={@score} size="medium" />
      </div>

      <div class="mt-8 space-y-6">
        <!-- Summary -->
        <div class="rounded-lg bg-blue-50 dark:bg-blue-900/20 p-4">
          <p class="text-sm font-medium text-blue-900 dark:text-blue-100">
            Po {@elapsed_days} dnech s {@contradictions} rozpormi: důvěra {round(@score * 100)}% ({@trust_level}). Mírný časový pokles, několik rozporů.
          </p>
        </div>
        
    <!-- Example Contradictions -->
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white">
            Detekované rozpory
          </h4>
          <div class="mt-4 space-y-4">
            <div class="rounded-lg border border-orange-200 dark:border-orange-800 bg-orange-50 dark:bg-orange-900/20 p-4">
              <div class="flex items-start gap-3">
                <div class="flex-shrink-0">
                  <span class="inline-flex h-6 w-6 items-center justify-center rounded-full bg-orange-100 dark:bg-orange-900/50 text-xs font-medium text-orange-800 dark:text-orange-200">
                    1
                  </span>
                </div>
                <div class="flex-1">
                  <div class="flex items-center gap-2">
                    <span class="text-sm font-medium text-orange-900 dark:text-orange-100">
                      Temporal Contradiction
                    </span>
                    <span class="rounded-full bg-orange-200 dark:bg-orange-800 px-2 py-0.5 text-xs font-medium text-orange-800 dark:text-orange-200">
                      LOW
                    </span>
                  </div>
                  <div class="mt-2 space-y-2 text-sm text-gray-700 dark:text-gray-300">
                    <div>
                      <span class="font-medium">Výrok A:</span> "Sešli jsme se v pondělí v 18:00."
                    </div>
                    <div>
                      <span class="font-medium">Výrok B:</span> "To setkání proběhlo v úterý večer."
                    </div>
                    <div class="mt-3 rounded bg-white dark:bg-gray-800 p-3 text-xs">
                      <span class="font-medium">Vysvětlení:</span>
                      Dva různé dny pro stejné setkání bez doplňujícího vysvětlení.
                    </div>
                  </div>
                </div>
              </div>
            </div>

            <div class="rounded-lg border border-yellow-200 dark:border-yellow-800 bg-yellow-50 dark:bg-yellow-900/20 p-4">
              <div class="flex items-start gap-3">
                <div class="flex-shrink-0">
                  <span class="inline-flex h-6 w-6 items-center justify-center rounded-full bg-yellow-100 dark:bg-yellow-900/50 text-xs font-medium text-yellow-800 dark:text-yellow-200">
                    2
                  </span>
                </div>
                <div class="flex-1">
                  <div class="flex items-center gap-2">
                    <span class="text-sm font-medium text-yellow-900 dark:text-yellow-100">
                      Semantic Contradiction
                    </span>
                    <span class="rounded-full bg-yellow-200 dark:bg-yellow-800 px-2 py-0.5 text-xs font-medium text-yellow-800 dark:text-yellow-200">
                      LOW
                    </span>
                  </div>
                  <p class="mt-2 text-sm text-gray-700 dark:text-gray-300">
                    Změna závazku bez vysvětlení (demo příklad).
                  </p>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Recommendations -->
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white">
            Doporučení
          </h4>
          <ul class="mt-4 space-y-3">
            <li class="flex items-start gap-3">
              <.icon name="hero-light-bulb" class="h-5 w-5 flex-shrink-0 text-blue-600" />
              <span class="text-sm text-gray-700 dark:text-gray-300">
                Požádat o sdílení kalendářového záznamu pro ověření data setkání
              </span>
            </li>
            <li class="flex items-start gap-3">
              <.icon name="hero-document-text" class="h-5 w-5 flex-shrink-0 text-blue-600" />
              <span class="text-sm text-gray-700 dark:text-gray-300">
                Požádat o potvrzení místa nebo fotku z události
              </span>
            </li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp pricing_card(assigns) do
    ~H"""
    <div class={[
      "flex flex-col p-6 mx-auto max-w-lg text-center rounded-xl shadow-md ring-1 xl:p-8 hover:shadow-xl transition-all duration-300",
      if(@highlighted,
        do:
          "ring-2 ring-blue-600 bg-blue-50 dark:ring-blue-500 dark:bg-gray-800 hover:ring-blue-500 hover:shadow-blue-500/20",
        else:
          "ring-gray-200 bg-white dark:ring-gray-600 dark:bg-gray-800 hover:ring-blue-400 dark:hover:ring-blue-500"
      )
    ]}>
      <%= if @highlighted do %>
        <div class="mb-4">
          <span class="bg-blue-100 text-blue-800 text-xs font-semibold px-2.5 py-0.5 rounded dark:bg-blue-200 dark:text-blue-800">
            Nejpopulárnější
          </span>
        </div>
      <% end %>

      <h3 class="mb-4 text-2xl font-semibold text-gray-900 dark:text-white">
        {@name}
      </h3>

      <div class="flex justify-center items-baseline my-8">
        <span class="mr-2 text-5xl font-extrabold text-gray-900 dark:text-white">
          {@price}
        </span>
        <%= if @period != "" do %>
          <span class="text-gray-500 dark:text-gray-400">
            / {@period}
          </span>
        <% end %>
      </div>
      
    <!-- Features List -->
      <ul role="list" class="mb-8 space-y-4 text-left">
        <%= for feature <- @features do %>
          <li class="flex items-center space-x-3">
            <.icon name="hero-check" class="flex-shrink-0 w-5 h-5 text-green-500 dark:text-green-400" />
            <span class="text-base font-normal leading-tight text-gray-500 dark:text-gray-400">
              {feature}
            </span>
          </li>
        <% end %>
      </ul>
      
    <!-- CTA Button -->
      <a
        href={
          if @name == "Enterprise",
            do: "/contact",
            else: "/users/register?plan=#{String.downcase(@name)}"
        }
        class={[
          "text-white font-medium rounded-lg text-sm px-5 py-2.5 text-center",
          if(@highlighted,
            do:
              "bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-200 dark:focus:ring-blue-900",
            else:
              "bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-200 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          )
        ]}
      >
        {@cta}
      </a>
    </div>
    """
  end

  # Live Demo Components

  defp live_demo_interface(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Trust Score Display -->
      <div class="rounded-2xl bg-white dark:bg-gray-800 p-8 shadow-xl ring-1 ring-gray-200 dark:ring-gray-700">
        <div class="flex items-center justify-between">
          <div>
            <h3 class="text-2xl font-bold text-gray-900 dark:text-white">
              Trust Score
            </h3>
            <p class="mt-2 text-sm text-gray-600 dark:text-gray-300">
              Aktuální skóre důvěry: {length(@evidence)} důkazů
            </p>
          </div>
          <.trust_gauge score={@trust_score} size="large" />
        </div>

        <%= if @contradictions > 0 do %>
          <div class="mt-6 rounded-lg bg-orange-50 dark:bg-orange-900/20 p-4">
            <p class="text-sm font-medium text-orange-900 dark:text-orange-100">
              Detekováno rozporů: {@contradictions}
            </p>
          </div>
        <% end %>

        <%= if @analyzing do %>
          <div class="mt-6 rounded-lg bg-blue-50 dark:bg-blue-900/20 p-4">
            <div class="flex items-center gap-3">
              <div class="h-5 w-5 animate-spin rounded-full border-2 border-blue-600 border-t-transparent">
              </div>
              <p class="text-sm font-medium text-blue-900 dark:text-blue-100">
                Probíhá analýza důvěry...
              </p>
            </div>
          </div>
        <% end %>
      </div>
      <!-- Evidence Input Form -->
      <div class="rounded-2xl bg-white dark:bg-gray-800 p-8 shadow-xl ring-1 ring-gray-200 dark:ring-gray-700">
        <h4 class="text-lg font-semibold text-gray-900 dark:text-white">
          Přidat důkaz
        </h4>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-300">
          Zadejte text pro analýzu (minimálně 10 znaků)
        </p>

        <.form
          for={@changeset}
          phx-change="validate_evidence"
          phx-submit="add_demo_evidence"
          class="mt-6 space-y-4"
        >
          <div>
            <.input
              field={@changeset[:text]}
              type="textarea"
              placeholder="Například: 'Sešli jsme se v pondělí v 18:00 v kavárně.'"
              rows="4"
              class="w-full"
            />
          </div>

          <div class="flex items-center justify-between">
            <button
              type="submit"
              disabled={!@changeset.valid? || @analyzing}
              aria-label="Přidat nový důkaz do analýzy"
              aria-disabled={!@changeset.valid? || @analyzing}
              class="inline-flex items-center gap-2 rounded-lg bg-blue-600 px-6 py-2.5 text-sm font-semibold text-white shadow-sm hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:ring-offset-2 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
            >
              <.icon name="hero-plus" class="h-5 w-5" aria-hidden="true" /> Přidat důkaz
            </button>

            <button
              type="button"
              phx-click="reset_demo"
              aria-label="Resetovat demo a vymazat všechny důkazy"
              class="text-sm text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-gray-200 transition-colors focus:outline-none focus:ring-2 focus:ring-gray-400 rounded px-2 py-1"
            >
              Resetovat demo
            </button>
          </div>
        </.form>
      </div>
      <!-- Evidence List -->
      <%= if length(@evidence) > 0 do %>
        <div class="rounded-2xl bg-white dark:bg-gray-800 p-8 shadow-xl ring-1 ring-gray-200 dark:ring-gray-700">
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white">
            Přidané důkazy ({length(@evidence)})
          </h4>

          <div class="mt-6 space-y-4">
            <%= for {evidence, idx} <- Enum.with_index(@evidence, 1) do %>
              <div class="rounded-lg border border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900/50 p-4">
                <div class="flex items-start gap-3">
                  <div class="flex-shrink-0">
                    <span class="inline-flex h-8 w-8 items-center justify-center rounded-full bg-blue-100 dark:bg-blue-900/50 text-sm font-medium text-blue-800 dark:text-blue-200">
                      {idx}
                    </span>
                  </div>
                  <div class="flex-1">
                    <p class="text-sm text-gray-700 dark:text-gray-300">
                      {evidence.extracted_text}
                    </p>
                    <p class="mt-2 text-xs text-gray-500 dark:text-gray-400">
                      Typ: {evidence.type} • Přidáno: {format_timestamp(evidence.inserted_at)}
                    </p>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp format_timestamp(%NaiveDateTime{} = timestamp) do
    Calendar.strftime(timestamp, "%d.%m.%Y %H:%M")
  end

  defp format_timestamp(%DateTime{} = timestamp) do
    timestamp
    |> DateTime.to_naive()
    |> format_timestamp()
  end

  defp format_timestamp(_), do: "N/A"

  # AI Chat Panel Component - PREMIUM FLOWBITE DESIGN
  defp ai_chat_panel(assigns) do
    ~H"""
    <!-- Floating AI Chat Button -->
    <div class="fixed bottom-6 right-6 z-50">
      <%= if !@open do %>
        <button
          phx-click="toggle_ai_chat"
          type="button"
          aria-label="Otevřít AI asistenta pro pomoc s Prismatic Catch"
          class="group flex items-center gap-3 rounded-full bg-gradient-to-r from-blue-600 to-indigo-600 px-6 py-4 text-white shadow-2xl hover:shadow-blue-500/50 focus:outline-none focus:ring-4 focus:ring-blue-300 transition-all duration-300 hover:scale-110"
        >
          <.icon name="hero-chat-bubble-left-right" class="h-6 w-6" aria-hidden="true" />
          <span class="font-semibold">AI Asistent</span>
          <span class="flex h-3 w-3" aria-hidden="true">
            <span class="animate-ping absolute inline-flex h-3 w-3 rounded-full bg-blue-300 opacity-75">
            </span>
            <span class="relative inline-flex rounded-full h-3 w-3 bg-blue-400"></span>
          </span>
        </button>
      <% end %>
    </div>
    <!-- Chat Panel - Premium Flowbite Design -->
    <%= if @open do %>
      <div class="fixed bottom-6 right-6 z-50 w-96 max-w-[calc(100vw-3rem)] animate-slide-up">
        <div class="flex flex-col h-[600px] max-h-[calc(100vh-3rem)] rounded-2xl bg-white dark:bg-gray-800 shadow-2xl ring-1 ring-gray-200 dark:ring-gray-700 overflow-hidden">
          <!-- Header -->
          <div class="flex items-center justify-between bg-gradient-to-r from-blue-600 to-indigo-600 px-6 py-4">
            <div class="flex items-center gap-3">
              <div class="flex h-10 w-10 items-center justify-center rounded-full bg-white/20 backdrop-blur-sm">
                <.icon name="hero-sparkles" class="h-6 w-6 text-white" />
              </div>
              <div>
                <h3 class="text-lg font-bold text-white">AI Asistent</h3>
                <p class="text-xs text-blue-100">Prismatic Catch</p>
              </div>
            </div>

            <button
              phx-click="toggle_ai_chat"
              type="button"
              aria-label="Zavřít AI asistenta"
              class="rounded-lg p-2 text-white hover:bg-white/20 focus:outline-none focus:ring-2 focus:ring-white transition-colors"
            >
              <.icon name="hero-x-mark" class="h-5 w-5" aria-hidden="true" />
            </button>
          </div>
          <!-- Messages Container -->
          <div
            id="chat-messages"
            class="flex-1 overflow-y-auto p-4 space-y-4 bg-gray-50 dark:bg-gray-900"
          >
            <%= for message <- @messages do %>
              <div class={[
                "flex",
                if(message.role == :user, do: "justify-end", else: "justify-start")
              ]}>
                <div class={[
                  "max-w-[85%] rounded-2xl px-4 py-3 shadow-md",
                  if(message.role == :user,
                    do: "bg-gradient-to-r from-blue-600 to-indigo-600 text-white rounded-br-none",
                    else:
                      "bg-white dark:bg-gray-800 text-gray-900 dark:text-white ring-1 ring-gray-200 dark:ring-gray-700 rounded-bl-none"
                  )
                ]}>
                  <%= if message.role == :assistant do %>
                    <div class="flex items-start gap-2 mb-2">
                      <div class="flex-shrink-0 flex h-6 w-6 items-center justify-center rounded-full bg-blue-100 dark:bg-blue-900">
                        <.icon name="hero-sparkles" class="h-4 w-4 text-blue-600 dark:text-blue-400" />
                      </div>
                      <span class="text-xs font-semibold text-gray-700 dark:text-gray-300">AI</span>
                    </div>
                  <% end %>

                  <div class="text-sm leading-relaxed whitespace-pre-wrap">
                    {message.content}
                  </div>

                  <div class={[
                    "mt-2 text-xs",
                    if(message.role == :user,
                      do: "text-blue-100",
                      else: "text-gray-500 dark:text-gray-400"
                    )
                  ]}>
                    {format_timestamp(message.timestamp)}
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @processing do %>
              <div class="flex justify-start">
                <div class="max-w-[85%] rounded-2xl rounded-bl-none bg-white dark:bg-gray-800 px-4 py-3 shadow-md ring-1 ring-gray-200 dark:ring-gray-700">
                  <div class="flex items-center gap-2">
                    <div class="flex gap-1">
                      <div class="h-2 w-2 rounded-full bg-blue-600 animate-bounce"></div>
                      <div class="h-2 w-2 rounded-full bg-blue-600 animate-bounce animation-delay-200">
                      </div>
                      <div class="h-2 w-2 rounded-full bg-blue-600 animate-bounce animation-delay-400">
                      </div>
                    </div>
                    <span class="text-xs text-gray-500 dark:text-gray-400">AI píše...</span>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
          <!-- Input Form -->
          <div class="border-t border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 p-4">
            <form
              phx-submit="send_ai_message"
              class="flex items-end gap-2"
              aria-label="Formulář pro odeslání zprávy AI asistentovi"
            >
              <div class="flex-1">
                <label for="ai-message-input" class="sr-only">Vaše zpráva pro AI asistenta</label>
                <textarea
                  id="ai-message-input"
                  name="message"
                  rows="2"
                  placeholder="Zeptejte se na cokoliv..."
                  aria-label="Zadejte vaši zprávu pro AI asistenta"
                  class="block w-full rounded-lg border-gray-300 dark:border-gray-600 bg-gray-50 dark:bg-gray-900 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:border-blue-500 focus:ring-blue-500 resize-none text-sm"
                  required
                ></textarea>
              </div>

              <button
                type="submit"
                disabled={@processing}
                aria-label="Odeslat zprávu AI asistentovi"
                aria-disabled={@processing}
                class="flex-shrink-0 inline-flex items-center justify-center h-10 w-10 rounded-lg bg-gradient-to-r from-blue-600 to-indigo-600 text-white shadow-lg hover:shadow-blue-500/50 focus:outline-none focus:ring-4 focus:ring-blue-300 transition-all duration-300 hover:scale-105 disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:scale-100"
              >
                <.icon name="hero-paper-airplane" class="h-5 w-5" aria-hidden="true" />
              </button>
            </form>

            <p class="mt-2 text-xs text-gray-500 dark:text-gray-400 text-center">
              AI může dělat chyby. Ověřte si důležité informace.
            </p>
          </div>
        </div>
      </div>
    <% end %>
    """
  end
end
