defmodule PrismaticCer.LegalForms do
  @moduledoc """
  Czech Legal Forms Classification and UBO Transparency Analysis.

  Categorizes all Czech legal forms based on beneficial owner (UBO) transparency:
  - **HIGH TRANSPARENCY**: Direct UBO identification possible from OR.justice.cz
  - **LIMITED TRANSPARENCY**: Partial UBO data available, requires additional verification
  - **LOW TRANSPARENCY**: UBO not publicly available, requires direct company disclosure
  - **NO TRANSPARENCY**: Ownership structure not applicable or highly complex

  ## Risk Implications

  Legal forms with low/no transparency receive higher ownership risk scores because:
  1. Cannot verify ultimate beneficial owners from public registries
  2. Higher potential for hidden ownership structures
  3. Increased compliance burden per Czech AML Act (§7)
  4. Requires mandatory direct company disclosure

  ## Data Sources

  Based on:
  - Czech Commercial Code (Zákon č. 90/2012 Sb., o obchodních společnostech)
  - Civil Code (Zákon č. 89/2012 Sb., občanský zákoník)
  - ARES registry legal form codes
  - Justice.cz (OR) data availability analysis
  """

  @type transparency_level :: :high | :limited | :low | :none
  @type legal_form_info :: %{
          code: String.t() | nil,
          name: String.t(),
          transparency: transparency_level(),
          ubo_available: boolean(),
          requires_disclosure: boolean(),
          risk_penalty: float(),
          description: String.t()
        }

  # ============================================================================
  # HIGH TRANSPARENCY - Direct UBO identification from OR.justice.cz
  # ============================================================================

  @high_transparency_forms [
    # Společnost s ručením omezeným (s.r.o.)
    %{
      code: "112",
      name: "Společnost s ručením omezeným",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Společníci a podíly veřejně dostupné na OR.justice.cz"
    },
    # Veřejná obchodní společnost (v.o.s.)
    %{
      code: "113",
      name: "Veřejná obchodní společnost",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Všichni společníci veřejně dostupní na OR.justice.cz"
    },
    # Komanditní společnost (k.s.)
    %{
      code: "114",
      name: "Komanditní společnost",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Komplementáři a komanditisté veřejně dostupní na OR.justice.cz"
    },
    # Družstvo
    %{
      code: "121",
      name: "Družstvo",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.05,
      description: "Členové představenstva veřejní, členská základna může být rozsáhlá"
    },
    # Zapsaný spolek (z.s.)
    %{
      code: "701",
      name: "Zapsaný spolek",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Statutární orgány veřejně dostupné na OR.justice.cz"
    },
    # Zapsaný ústav (z.ú.)
    %{
      code: "703",
      name: "Zapsaný ústav",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Zakladatelé a správní rada veřejně dostupní"
    },
    # Nadace
    %{
      code: "706",
      name: "Nadace",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Správní rada a zakladatelé veřejně dostupní"
    },
    # Nadační fond
    %{
      code: "707",
      name: "Nadační fond",
      transparency: :high,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Správní orgány veřejně dostupné"
    }
  ]

  # ============================================================================
  # LIMITED TRANSPARENCY - Partial UBO data, requires additional verification
  # ============================================================================

  @limited_transparency_forms [
    # Evropská společnost (SE)
    %{
      code: "141",
      name: "Evropská společnost",
      transparency: :limited,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.25,
      description: "Mezinárodní struktura, UBO jen z dokumentace společnosti"
    },
    # Evropské hospodářské zájmové sdružení (EHZS)
    %{
      code: "145",
      name: "Evropské hospodářské zájmové sdružení",
      transparency: :limited,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.2,
      description: "Členové sdružení veřejní, ale konečné UBO závisí na členech"
    },
    # Evropské družstvo (SCE)
    %{
      code: "142",
      name: "Evropské družstvo",
      transparency: :limited,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.2,
      description: "Mezinárodní členská základna, UBO složité určit"
    }
  ]

  # ============================================================================
  # LOW TRANSPARENCY - UBO NOT publicly available, mandatory disclosure required
  # ============================================================================

  @low_transparency_forms [
    # Akciová společnost (a.s.)
    %{
      code: "110",
      name: "Akciová společnost",
      transparency: :low,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.35,
      description: "Akcionáři NEJSOU veřejní - nutná přímá disclosure od společnosti (§7 AML zákona)"
    },
    # Evropská akciová společnost (SE)
    %{
      code: "141",
      name: "Evropská akciová společnost",
      transparency: :low,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.4,
      description: "Mezinárodní akciová struktura - UBO disclosure povinná"
    },
    # Zahraniční osoba - organizační složka
    %{
      code: "801",
      name: "Organizační složka zahraniční osoby",
      transparency: :low,
      ubo_available: false,
      requires_disclosure: true,
      risk_penalty: 0.3,
      description: "UBO závisí na mateřské zahraniční společnosti"
    }
  ]

  # ============================================================================
  # NO TRANSPARENCY - Not applicable or special cases
  # ============================================================================

  @no_transparency_forms [
    # Fyzická osoba podnikající (OSVČ)
    %{
      code: "101",
      name: "Fyzická osoba podnikající",
      transparency: :none,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Fyzická osoba = UBO (jednoznačné)"
    },
    # Samostatně hospodařící rolník
    %{
      code: "102",
      name: "Samostatně hospodařící rolník",
      transparency: :none,
      ubo_available: true,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Fyzická osoba = UBO (jednoznačné)"
    },
    # Stát, státní organizace
    %{
      code: "325",
      name: "Stát",
      transparency: :none,
      ubo_available: false,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Státní subjekt - UBO není relevantní"
    },
    %{
      code: "331",
      name: "Příspěvková organizace",
      transparency: :none,
      ubo_available: false,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Státní/veřejný subjekt - UBO není relevantní"
    },
    %{
      code: "381",
      name: "Organizační složka státu",
      transparency: :none,
      ubo_available: false,
      requires_disclosure: false,
      risk_penalty: 0.0,
      description: "Státní subjekt - UBO není relevantní"
    }
  ]

  # Combine all forms
  @all_forms @high_transparency_forms ++
               @limited_transparency_forms ++
               @low_transparency_forms ++
               @no_transparency_forms

  # Create lookup maps
  @forms_by_code Map.new(@all_forms, fn form -> {form.code, form} end)
  @forms_by_name Map.new(@all_forms, fn form -> {String.downcase(form.name), form} end)

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Get legal form information by ARES code.

  ## Examples

      iex> PrismaticCer.LegalForms.get_by_code("112")
      %{
        code: "112",
        name: "Společnost s ručením omezeným",
        transparency: :high,
        ubo_available: true,
        requires_disclosure: false,
        risk_penalty: 0.0,
        description: "..."
      }

      iex> PrismaticCer.LegalForms.get_by_code("110")
      %{
        code: "110",
        name: "Akciová společnost",
        transparency: :low,
        ubo_available: false,
        requires_disclosure: true,
        risk_penalty: 0.35,
        description: "..."
      }
  """
  @spec get_by_code(String.t()) :: legal_form_info() | nil
  def get_by_code(code) when is_binary(code) do
    Map.get(@forms_by_code, code)
  end

  def get_by_code(_), do: nil

  @doc """
  Get legal form information by name (case-insensitive).

  ## Examples

      iex> PrismaticCer.LegalForms.get_by_name("Společnost s ručením omezeným")
      %{code: "112", name: "Společnost s ručením omezeným", ...}

      iex> PrismaticCer.LegalForms.get_by_name("akciová společnost")
      %{code: "110", name: "Akciová společnost", ...}
  """
  @spec get_by_name(String.t()) :: legal_form_info() | nil
  def get_by_name(name) when is_binary(name) do
    Map.get(@forms_by_name, String.downcase(name))
  end

  def get_by_name(_), do: nil

  @doc """
  Analyze legal form from company info and return risk penalty.

  Returns `{transparency_level, risk_penalty, requires_disclosure}`.

  ## Examples

      # s.r.o. - high transparency, no penalty
      iex> PrismaticCer.LegalForms.analyze_legal_form(%{legal_form: %{code: "112"}})
      {:high, 0.0, false}

      # a.s. - low transparency, 0.35 penalty, requires disclosure
      iex> PrismaticCer.LegalForms.analyze_legal_form(%{legal_form: %{code: "110"}})
      {:low, 0.35, true}
  """
  @spec analyze_legal_form(map()) :: {transparency_level(), float(), boolean()}
  def analyze_legal_form(company_info) when is_map(company_info) do
    legal_form = extract_legal_form(company_info)

    case legal_form do
      %{transparency: transparency, risk_penalty: penalty, requires_disclosure: requires} ->
        {transparency, penalty, requires}

      nil ->
        # Unknown legal form - assume low transparency for safety
        {:low, 0.25, true}
    end
  end

  @doc """
  Check if UBO can be identified from public registries for this legal form.

  ## Examples

      iex> PrismaticCer.LegalForms.ubo_publicly_available?("112")
      true  # s.r.o. - yes

      iex> PrismaticCer.LegalForms.ubo_publicly_available?("110")
      false  # a.s. - no
  """
  @spec ubo_publicly_available?(String.t() | map()) :: boolean()
  def ubo_publicly_available?(code) when is_binary(code) do
    case get_by_code(code) do
      %{ubo_available: available} -> available
      nil -> false
    end
  end

  def ubo_publicly_available?(company_info) when is_map(company_info) do
    case extract_legal_form(company_info) do
      %{ubo_available: available} -> available
      nil -> false
    end
  end

  @doc """
  Get all legal forms by transparency level.

  ## Examples

      iex> PrismaticCer.LegalForms.forms_by_transparency(:high)
      [%{name: "Společnost s ručením omezeným", ...}, ...]

      iex> PrismaticCer.LegalForms.forms_by_transparency(:low)
      [%{name: "Akciová společnost", ...}, ...]
  """
  @spec forms_by_transparency(transparency_level()) :: [legal_form_info()]
  def forms_by_transparency(level) when level in [:high, :limited, :low, :none] do
    Enum.filter(@all_forms, fn form -> form.transparency == level end)
  end

  @doc """
  Get compliance warning message for legal form.

  Returns detailed warning if UBO cannot be publicly verified.
  """
  @spec get_compliance_warning(map()) :: String.t() | nil
  def get_compliance_warning(company_info) when is_map(company_info) do
    case extract_legal_form(company_info) do
      %{transparency: :low, name: name, description: desc} ->
        """
        ⚠️ UPOZORNĚNÍ: #{name}

        #{desc}

        **POVINNÉ KROKY:**
        1. Vyžádejte přímou disclosure UBO od společnosti (§7 zákona AML)
        2. Ověřte vlastnickou strukturu z výpisu z obchodního rejstříku
        3. Získejte ověřenou dokumentaci o skutečných vlastnících
        4. Zdokumentujte nemožnost ověření UBO z veřejných zdrojů

        **COMPLIANCE DOPAD:** Zvýšená due diligence povinnost
        """

      %{transparency: :limited, name: name, description: desc} ->
        """
        ℹ️ INFO: #{name}

        #{desc}

        **DOPORUČENÉ KROKY:**
        1. Vyžádejte doplňující dokumentaci o vlastnické struktuře
        2. Ověřte mezinárodní registry dle jurisdikce
        3. Zdokumentujte zjištěné informace
        """

      _ ->
        nil
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  # Extract legal form from various company info structures
  defp extract_legal_form(%{legal_form: %{code: code}}) when is_binary(code) do
    get_by_code(code)
  end

  defp extract_legal_form(%{legal_form: %{name: name}}) when is_binary(name) do
    get_by_name(name)
  end

  defp extract_legal_form(%{legal_form: %{"code" => code}}) when is_binary(code) do
    get_by_code(code)
  end

  defp extract_legal_form(%{legal_form: %{"name" => name}}) when is_binary(name) do
    get_by_name(name)
  end

  defp extract_legal_form(%{"legal_form" => %{"code" => code}}) when is_binary(code) do
    get_by_code(code)
  end

  defp extract_legal_form(%{"legal_form" => %{"name" => name}}) when is_binary(name) do
    get_by_name(name)
  end

  defp extract_legal_form(_), do: nil
end
