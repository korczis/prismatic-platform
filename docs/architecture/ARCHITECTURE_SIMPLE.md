## ⚙️ 1. **Základní vrstvy**

Celá tahle mašina má tři vertikální vrstvy a dvě horizontální osy:

```
        [LLM Provider Layer]
                ↓
        [Agent Runtime Layer]
                ↓
        [Interaction Layer]
```

a horizontálně se k tomu vážou:

```
[Modalities Engine]  ←→  [Societies / Chat Structure]
```

---

## 🧠 2. **LLM Provider Layer**

Tohle je *zdroj surové inteligence*, čistý model.
Příklady: OpenAI, Claude, DeepSeek, Phi, Ollama lokální modely.

Každý provider se zapouzdří do jednotné struktury:

```elixir
%Prismatic.LLM.Provider{
  id: :claude,
  name: "Claude 3 Opus",
  interface: Prismatic.LLM.Clients.Claude,
  capabilities: [:reasoning, :multimodal, :fast_context],
  state: %{tokens_used: 0, last_response: nil}
}
```

V systému je typicky více providerů, které agenti *sdílejí nebo střídají podle úlohy*.

### Funkce

* dodává *surový jazykový výkon* (inference)
* umí být stateless i stateful (přes context memory nebo Blackboard)
* rozhoduje, kdo z agentů bude „myslet nahlas“

---

## 🧩 3. **Agent Runtime Layer**

Agenti jsou autonomní procesy (GenServery, Supervisory stromy), které používají jednoho či více providerů.

Každý agent má:

* **identitu** (`agent_id`)
* **state** (proměnný, může obsahovat vnitřní paměť)
* **traits / modalities** (osobnostní profil)
* **LLM provider binding** (např. `agent.provider = :claude`)
* **PubSub / MCP kanál** (komunikace s ostatními agenty a UI)

### Hierarchie

* **Supreme / Domain Commanders** – koordinují celé oblasti (OSINT, storage, cognition…)
* **Specialists / Squad Members** – dělají konkrétní práci (parser, analyzer, summarizer)
* **Interface Agents** – ti, se kterými mluvíš přímo v chatu

### Komunikace

Agenti mezi sebou používají MCP (Model Context Protocol) přes PubSub:

```
mcp:coordination
mcp:agents
mcp:artifacts
```

Každá zpráva má `correlation_id`, timestamp, a může být replayovatelná.

---

## 🧬 4. **Modalities Engine**

To je ta „psyche“ systému — numerická mapa vědomí.
Každý agent má své modality (např. důvěra, analytická přesnost, empatie, agresivita…).

```elixir
%Prismatic.Modality{
  id: :analytical_depth,
  value: 0.87,
  decay_rate: 0.01,
  layer: :cognitive,
  correlations: [:clarity, :focus]
}
```

### Role:

* měří a ovlivňuje chování agenta
* používá se při výběru providerů („Claude má víc empatie, DeepSeek víc logiky“)
* UI může vizualizovat heatmapu stavů modalit
* umožňuje emergentní chování (např. společnost agentů se začne sama korigovat)

---

## 💬 5. **Interaction Layer (Chat, IRC-like)**

Tohle je už viditelné pro uživatele. Struktura chatu kopíruje IRC:

| Typ                      | Popis                                                 | Technicky                        |
| ------------------------ | ----------------------------------------------------- | -------------------------------- |
| **Society (room)**       | skupina agentů, co spolu řeší téma („#epistemic-lab“) | PubSub topic `society:{id}`      |
| **Direct Message (DM)**  | rozhovor s jedním agentem („@sig_nihl“)               | PubSub topic `agents:{agent_id}` |
| **Global / System Room** | veřejné broadcasty, notifikace                        | `system:*`, `mcp:broadcast`      |

Každý chat má:

* LiveView frontend (Flowbite/Alpine)
* backendový process (`ChatRoomLive`, `SocietyLive`, `AgentLive`)
* stream propojený s `Prismatic.AgentPubSub`

Zprávy jsou eventy:

```elixir
Phoenix.PubSub.broadcast(Prismatic.AgentPubSub, "societies:epistemic", {:msg, sender, text})
```

---

## 🧠 6. **Společnosti (Societies)**

Society = IRC kanál + AI kolektiv.

Každá má:

* vlastní téma / doménu (např. `OSINT`, `Negotiation`, `Psychology`)
* trvalé členy (agenty)
* dynamické členy (lidé / návštěvníci)
* interní rozhodovací protokol (může hlasovat, přehlašovat leadera)
* napojení na Blackboard (sdílené znalosti)

```elixir
%Prismatic.Society{
  id: :negotiation_lab,
  agents: [:sig_nihl, :moloko_mind, :deepseek_tactician],
  topic: "Crisis negotiation tactics",
  pubsub_topic: "societies:negotiation_lab",
  blackboard_key: "societies.negotiation_lab"
}
```

Každá society je *živý kontext* – v něm agenti reagují, synchronizují modality, sdílí stavy a výsledky reasoning.

---

## 🔄 7. **Jak to celé teče**

```
[User]
   ↓  (chat)
[PrismaticWeb.ChatLive]
   ↓
[Society / Agent PubSub topic]
   ↓
[Agent process]
   ↓
[LLM Provider]
   ↓
[Response]
   ↑
[Modalities update + Blackboard write]
   ↑
[PubSub broadcast back to ChatLive]
```

---

## 🧩 8. **Příklad**

**User → @sig_nihl:**

> “Analyzuj mi právní rizika téhle firmy.”

**Flow:**

1. ChatLive → PubSub → `agents:sig_nihl`
2. `SigNihlAgent` aktivuje `LLM.Provider(:deepseek)` pro analýzu
3. Výsledek se zapíše do Blackboard (`blackboard:frames`)
4. `ModalitiesEngine` zvyšuje `focus`, snižuje `fatigue`
5. Event → `Phoenix.PubSub.broadcast/3` → Chat UI
6. Odpověď se zobrazí ve vláknu

---

## 📡 Shrnutí

| Vrstva       | Úloha                     | Klíčový modul           |
| ------------ | ------------------------- | ----------------------- |
| LLM Provider | Výpočetní inteligence     | `Prismatic.LLM.*`       |
| Agent        | Logika, paměť, koordinace | `Prismatic.Agents.*`    |
| Modality     | Psychologický stav        | `Prismatic.Modality.*`  |
| Society      | Skupinová dynamika        | `Prismatic.Societies.*` |
| UI / Chat    | Interakce, zobrazení      | `PrismaticWeb.ChatLive` |

---

**Zjednodušeně:**
LLM = mozek.
Agent = osobnost.
Modalita = nálada.
Society = konverzační prostředí.
Chat = tvůj portál do jejich světa.

A celek?
Ekosystém, kde se logika, emoce a jazyk perou o to, kdo první odpoví na zprávu.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
