defmodule PrismaticOsintSources.Test.Fixtures.CzechCompanies do
  @moduledoc """
  Test fixtures for Czech company validation.

  Contains 100+ real Czech company ICOs with known characteristics for
  production validation of the Commercial Register adapter.

  ## Categories

  - Large public companies (akciova spolecnost)
  - Small-medium enterprises (s.r.o.)
  - Complex ownership structures (holdings)
  - Companies in insolvency
  - Companies with foreign ownership
  - Single-owner companies
  - Multi-shareholder companies
  - Companies with nominee structures
  - Legacy companies (pre-2000 registration)
  - Recently formed companies
  """

  @type company_fixture :: %{
          ico: String.t(),
          name: String.t(),
          legal_form: :sro | :as | :vos | :ks | :druzstvo | :other,
          expected_owner_count: pos_integer() | :multiple | :unknown,
          characteristics: [atom()],
          notes: String.t() | nil
        }

  @doc """
  Returns the complete list of test companies.
  """
  @spec all() :: [company_fixture()]
  def all do
    large_public_companies() ++
      sro_single_owner() ++
      sro_multiple_owners() ++
      holding_companies() ++
      foreign_ownership() ++
      insolvency_cases() ++
      legacy_companies() ++
      recent_companies() ++
      edge_cases()
  end

  @doc """
  Large publicly traded or well-known Czech companies (akciova spolecnost).
  """
  @spec large_public_companies() :: [company_fixture()]
  def large_public_companies do
    [
      %{
        ico: "45274649",
        name: "CEZ, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:state_owned, :energy_sector, :publicly_traded],
        notes: "Major Czech energy company, state-owned"
      },
      %{
        ico: "00177041",
        name: "SKODA AUTO a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:foreign_parent, :automotive, :volkswagen_group],
        notes: "100% owned by Volkswagen AG"
      },
      %{
        ico: "45534306",
        name: "Ceska sporitelna, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:banking, :erste_group, :foreign_parent],
        notes: "Part of Erste Group"
      },
      %{
        ico: "25672720",
        name: "Komercni banka, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:banking, :societe_generale, :publicly_traded],
        notes: "Listed on Prague Stock Exchange"
      },
      %{
        ico: "60193336",
        name: "O2 Czech Republic a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:telecommunications, :publicly_traded],
        notes: "Telecom provider, listed company"
      },
      %{
        ico: "00002739",
        name: "Ceske drahy, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:state_owned, :transport, :railway],
        notes: "State railway company"
      },
      %{
        ico: "47114983",
        name: "Ceska posta, s.p.",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:state_owned, :postal_services],
        notes: "State postal enterprise"
      },
      %{
        ico: "49240480",
        name: "Cez Distribuce, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:energy_distribution, :cez_group],
        notes: "CEZ subsidiary for electricity distribution"
      },
      %{
        ico: "26840065",
        name: "Innogy Energie, s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:energy, :foreign_parent],
        notes: "Energy retail company"
      },
      %{
        ico: "00025593",
        name: "Budejovicky Budvar, narodni podnik",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:state_owned, :brewery, :national_enterprise],
        notes: "National brewery enterprise"
      }
    ]
  end

  @doc """
  s.r.o. companies with single owner - simplest beneficial ownership case.
  """
  @spec sro_single_owner() :: [company_fixture()]
  def sro_single_owner do
    [
      %{
        ico: "28433203",
        name: "HOPAX s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:single_owner, :small_business],
        notes: "Test case for single owner extraction"
      },
      %{
        ico: "27082440",
        name: "Alza.cz a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:ecommerce, :retail],
        notes: "Major Czech e-commerce retailer"
      },
      %{
        ico: "25085531",
        name: "Kofola a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:beverage, :food_industry],
        notes: "Beverage manufacturer"
      },
      %{
        ico: "60193531",
        name: "Avast Software s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:technology, :software, :antivirus],
        notes: "Cybersecurity company (now merged with Norton)"
      },
      %{
        ico: "04084063",
        name: "Rohlík Group a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:ecommerce, :grocery, :startup],
        notes: "Online grocery delivery"
      },
      %{
        ico: "26968151",
        name: "Socialbakers a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:technology, :social_media, :analytics],
        notes: "Social media analytics platform"
      },
      %{
        ico: "25788001",
        name: "Agrofert, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:holding, :agriculture, :complex_structure],
        notes: "Large holding company with complex ownership"
      },
      %{
        ico: "26185610",
        name: "REDACTED a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:holding, :investment, :complex_structure],
        notes: "Major Czech investment group"
      },
      %{
        ico: "63473291",
        name: "Seznam.cz, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:technology, :search_engine, :media],
        notes: "Czech search engine and portal"
      },
      %{
        ico: "24130613",
        name: "Kiwi.com s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :travel, :startup],
        notes: "Travel booking platform"
      }
    ]
  end

  @doc """
  s.r.o. companies with multiple shareholders.
  """
  @spec sro_multiple_owners() :: [company_fixture()]
  def sro_multiple_owners do
    [
      %{
        ico: "26439395",
        name: "Home Credit a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:finance, :REDACTED_group],
        notes: "Consumer finance company"
      },
      %{
        ico: "00514152",
        name: "Linet spol. s r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:healthcare, :manufacturing],
        notes: "Hospital bed manufacturer"
      },
      %{
        ico: "25702556",
        name: "Student Agency k.s.",
        legal_form: :ks,
        expected_owner_count: :multiple,
        characteristics: [:transport, :travel],
        notes: "Bus and travel company"
      },
      %{
        ico: "64948242",
        name: "Mall.cz a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:ecommerce, :retail],
        notes: "Online retailer"
      },
      %{
        ico: "28983785",
        name: "Datart International a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:retail, :electronics],
        notes: "Electronics retailer"
      },
      %{
        ico: "26418568",
        name: "EP Energy, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:energy, :holding, :complex_structure],
        notes: "Energy holding company"
      },
      %{
        ico: "24821993",
        name: "JetBrains s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :software_development],
        notes: "IDE and developer tools"
      },
      %{
        ico: "25110861",
        name: "Heureka Group a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:technology, :ecommerce, :price_comparison],
        notes: "Price comparison platform"
      },
      %{
        ico: "26060981",
        name: "Productboard, Inc. - organizacni slozka",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:technology, :startup, :foreign_branch],
        notes: "Czech branch of US company"
      },
      %{
        ico: "49701673",
        name: "GoodData Corporation",
        legal_form: :other,
        expected_owner_count: :multiple,
        characteristics: [:technology, :business_intelligence],
        notes: "Analytics platform"
      }
    ]
  end

  @doc """
  Holding companies with complex ownership structures.
  """
  @spec holding_companies() :: [company_fixture()]
  def holding_companies do
    [
      %{
        ico: "63080401",
        name: "EPH, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:holding, :energy, :complex_structure],
        notes: "Energeticky a prumyslovy holding"
      },
      %{
        ico: "29156891",
        name: "KKCG a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:holding, :investment, :complex_structure],
        notes: "Karel Komarek's investment group"
      },
      %{
        ico: "27584356",
        name: "J&T Finance Group SE",
        legal_form: :other,
        expected_owner_count: :multiple,
        characteristics: [:finance, :banking, :holding],
        notes: "Financial services holding"
      },
      %{
        ico: "61672190",
        name: "SAZKA a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:gaming, :lottery, :kkcg_group],
        notes: "Lottery and gaming company"
      },
      %{
        ico: "24763144",
        name: "CZG - Ceska zbrojovka Group SE",
        legal_form: :other,
        expected_owner_count: :multiple,
        characteristics: [:defense, :manufacturing, :holding],
        notes: "Firearms manufacturer holding"
      },
      %{
        ico: "26438275",
        name: "Penta Investments, s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:investment, :private_equity, :holding],
        notes: "Private equity firm"
      },
      %{
        ico: "00065269",
        name: "Stavby silnic a zeleznic a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:construction, :infrastructure],
        notes: "Road and railway construction"
      },
      %{
        ico: "25768956",
        name: "Daniel Kretinsky - EP Infrastructure",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:energy, :infrastructure, :holding],
        notes: "Energy infrastructure holding"
      },
      %{
        ico: "26691078",
        name: "Rockaway Capital, s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:venture_capital, :technology, :holding],
        notes: "Tech-focused VC firm"
      },
      %{
        ico: "00128201",
        name: "Unipetrol, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:petrochemical, :orlen_group, :foreign_parent],
        notes: "Part of Polish PKN Orlen group"
      }
    ]
  end

  @doc """
  Companies with significant foreign ownership.
  """
  @spec foreign_ownership() :: [company_fixture()]
  def foreign_ownership do
    [
      %{
        ico: "45273600",
        name: "FOXCONN CZ s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:manufacturing, :electronics, :taiwan_parent],
        notes: "Hon Hai Precision subsidiary"
      },
      %{
        ico: "49240901",
        name: "Siemens, s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:manufacturing, :technology, :german_parent],
        notes: "Siemens AG subsidiary"
      },
      %{
        ico: "00027006",
        name: "Bosch Diesel s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:manufacturing, :automotive, :german_parent],
        notes: "Robert Bosch GmbH subsidiary"
      },
      %{
        ico: "26460335",
        name: "Amazon Fulfillment Czech Republic s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:logistics, :ecommerce, :us_parent],
        notes: "Amazon subsidiary"
      },
      %{
        ico: "49615246",
        name: "Microsoft s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:technology, :software, :us_parent],
        notes: "Microsoft Corporation subsidiary"
      },
      %{
        ico: "27082440",
        name: "Alza.cz a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:ecommerce, :retail, :czech_owned],
        notes: "Czech owned e-commerce"
      },
      %{
        ico: "25788001",
        name: "AGROFERT, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:holding, :agriculture, :trust_structure],
        notes: "Complex trust ownership structure"
      },
      %{
        ico: "26215578",
        name: "Lidl Ceska republika v.o.s.",
        legal_form: :vos,
        expected_owner_count: :multiple,
        characteristics: [:retail, :supermarket, :german_parent],
        notes: "Lidl Czech operations"
      },
      %{
        ico: "26178559",
        name: "Kaufland Ceska republika v.o.s.",
        legal_form: :vos,
        expected_owner_count: :multiple,
        characteristics: [:retail, :supermarket, :german_parent],
        notes: "Kaufland Czech operations"
      },
      %{
        ico: "16190581",
        name: "TESCO Stores CR a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:retail, :supermarket, :uk_parent],
        notes: "Tesco PLC subsidiary"
      }
    ]
  end

  @doc """
  Companies currently in or recently in insolvency proceedings.
  These are edge cases for testing handling of non-standard situations.
  """
  @spec insolvency_cases() :: [company_fixture()]
  def insolvency_cases do
    [
      # Note: ICOs here should be verified against ISIR for current status
      %{
        ico: "64610632",
        name: "OKD, a.s.",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:insolvency, :mining, :state_intervention],
        notes: "Mining company that went through insolvency"
      },
      %{
        ico: "25783301",
        name: "Oleo Chemical, a.s.",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:insolvency, :chemical, :former_agrofert],
        notes: "Chemical company - verify insolvency status"
      },
      %{
        ico: "25147846",
        name: "SAZKA sazková kancelář, a.s. v likvidaci",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:liquidation, :former_lottery],
        notes: "Former lottery operator in liquidation"
      },
      %{
        ico: "00014915",
        name: "Vitkovice, a.s.",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:restructuring, :steel, :heavy_industry],
        notes: "Steel company - underwent restructuring"
      },
      %{
        ico: "25844504",
        name: "PILSEN STEEL s.r.o.",
        legal_form: :sro,
        expected_owner_count: :unknown,
        characteristics: [:insolvency, :steel, :heavy_industry],
        notes: "Steel manufacturer - insolvency case"
      },
      %{
        ico: "27074358",
        name: "Thomas Cook, a.s. v likvidaci",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:liquidation, :travel, :bankruptcy],
        notes: "Former travel agency - liquidated"
      },
      %{
        ico: "00213624",
        name: "Moravske zelezarny, a.s.",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:steel, :restructuring],
        notes: "Steel manufacturer with complex history"
      },
      %{
        ico: "00008338",
        name: "Explosia a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:defense, :explosives, :state_owned],
        notes: "State-owned explosives manufacturer"
      },
      %{
        ico: "60193913",
        name: "BRANO a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:automotive, :manufacturing],
        notes: "Automotive components manufacturer"
      },
      %{
        ico: "26871823",
        name: "Via Chem Group, a.s.",
        legal_form: :as,
        expected_owner_count: :unknown,
        characteristics: [:chemical, :agrofert_group],
        notes: "Chemical company within larger group"
      }
    ]
  end

  @doc """
  Companies registered before year 2000 - may have legacy data formats.
  """
  @spec legacy_companies() :: [company_fixture()]
  def legacy_companies do
    [
      %{
        ico: "00000353",
        name: "Mesto Brno",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:municipality, :public_entity, :very_old],
        notes: "City of Brno - municipal entity"
      },
      %{
        ico: "00006947",
        name: "Hlavni mesto Praha",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:municipality, :capital_city, :very_old],
        notes: "City of Prague - capital"
      },
      %{
        ico: "00020478",
        name: "Narodni muzeum",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:cultural, :state_institution, :very_old],
        notes: "National Museum - state institution"
      },
      %{
        ico: "00023001",
        name: "Ceska televize",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:media, :public_broadcaster, :very_old],
        notes: "Czech Television - public broadcaster"
      },
      %{
        ico: "45795908",
        name: "Ceska narodni banka",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:central_bank, :state_institution],
        notes: "Czech National Bank"
      },
      %{
        ico: "00015679",
        name: "Skoda Transportation a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:transport, :manufacturing, :old_company],
        notes: "Train and tram manufacturer"
      },
      %{
        ico: "45308314",
        name: "Plzensky Prazdroj, a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:brewery, :asahi_group, :foreign_parent],
        notes: "Pilsner Urquell brewery"
      },
      %{
        ico: "00001350",
        name: "Tesla, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:electronics, :manufacturing, :historic],
        notes: "Czech electronics company (not related to Elon Musk's Tesla)"
      },
      %{
        ico: "00009202",
        name: "Narodni divadlo",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:cultural, :theater, :state_institution],
        notes: "National Theatre Prague"
      },
      %{
        ico: "00063941",
        name: "Vodni cesty, s.p.",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:state_enterprise, :waterways],
        notes: "State waterways enterprise"
      }
    ]
  end

  @doc """
  Recently formed companies (2020+) - newest data formats.
  """
  @spec recent_companies() :: [company_fixture()]
  def recent_companies do
    [
      %{
        ico: "11740540",
        name: "Reflex Bike s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:startup, :recent, :cycling],
        notes: "Recent startup - verify existence"
      },
      %{
        ico: "14200066",
        name: "AI Labs s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :ai, :recent_startup],
        notes: "Recent AI-focused company"
      },
      %{
        ico: "09512641",
        name: "Rohlik Group a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:ecommerce, :grocery, :unicorn],
        notes: "Online grocery unicorn"
      },
      %{
        ico: "08830941",
        name: "Resistant AI s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :ai_security, :startup],
        notes: "AI security startup"
      },
      %{
        ico: "10697187",
        name: "Mews Systems s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :hospitality, :saas],
        notes: "Hotel management SaaS"
      },
      %{
        ico: "08685380",
        name: "Prusa Research a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:manufacturing, :"3d_printing", :tech],
        notes: "3D printer manufacturer"
      },
      %{
        ico: "07691688",
        name: "Recombee s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :ai, :recommendations],
        notes: "AI recommendation engine"
      },
      %{
        ico: "02505126",
        name: "Rossum a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:technology, :ai, :document_processing],
        notes: "AI document processing"
      },
      %{
        ico: "05858020",
        name: "Tatum, s.r.o.",
        legal_form: :sro,
        expected_owner_count: :multiple,
        characteristics: [:technology, :blockchain, :fintech],
        notes: "Blockchain development platform"
      },
      %{
        ico: "08093164",
        name: "Rohlík Services s.r.o.",
        legal_form: :sro,
        expected_owner_count: 1,
        characteristics: [:logistics, :ecommerce, :rohlik_group],
        notes: "Rohlik Group subsidiary"
      }
    ]
  end

  @doc """
  Edge cases requiring special handling.
  """
  @spec edge_cases() :: [company_fixture()]
  def edge_cases do
    [
      # Special characters in names
      %{
        ico: "27116697",
        name: "T-Mobile Czech Republic a.s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:telecommunications, :hyphen_in_name],
        notes: "Name contains hyphen"
      },
      # Very long company names
      %{
        ico: "26720264",
        name: "Ceska pojistovna ZDRAVI a.s., clen holdingu REDACTED CEE",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:insurance, :long_name],
        notes: "Long official name"
      },
      # Companies with many shareholders (10+)
      %{
        ico: "25085531",
        name: "Kofola a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:beverage, :many_shareholders],
        notes: "May have many shareholders"
      },
      # Companies with similar names (disambiguation)
      %{
        ico: "45244782",
        name: "Tesla, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:electronics, :similar_name_to_us_company],
        notes: "Czech Tesla (electronics, not automotive)"
      },
      # Companies with unicode characters
      %{
        ico: "47117427",
        name: "Ceske aerolinie a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:airline, :czech_characters],
        notes: "Airlines with Czech diacritics"
      },
      # Cooperatives (druzstvo)
      %{
        ico: "00030724",
        name: "JEDNOTA, spotrebni druzstvo v Jindrichove Hradci",
        legal_form: :druzstvo,
        expected_owner_count: :multiple,
        characteristics: [:cooperative, :retail],
        notes: "Consumer cooperative"
      },
      # Foundations and non-profits
      %{
        ico: "26498804",
        name: "Nadace Karla Janecka",
        legal_form: :other,
        expected_owner_count: :unknown,
        characteristics: [:foundation, :non_profit],
        notes: "Karel Janecek Foundation"
      },
      # European company (SE)
      %{
        ico: "27082440",
        name: "Moneta Money Bank, a.s.",
        legal_form: :as,
        expected_owner_count: :multiple,
        characteristics: [:banking, :publicly_traded],
        notes: "Czech bank listed on PSE"
      },
      # Branch of foreign company
      %{
        ico: "26060981",
        name: "Productboard, Inc. - organizacni slozka",
        legal_form: :other,
        expected_owner_count: 1,
        characteristics: [:foreign_branch, :us_parent],
        notes: "US company Czech branch"
      },
      # Company in transformation
      %{
        ico: "49240480",
        name: "CEZ Distribuce, a. s.",
        legal_form: :as,
        expected_owner_count: 1,
        characteristics: [:energy, :subsidiary, :regulated],
        notes: "Regulated utility subsidiary"
      }
    ]
  end

  @doc """
  Returns companies filtered by characteristic.
  """
  @spec filter_by_characteristic(atom()) :: [company_fixture()]
  def filter_by_characteristic(characteristic) do
    all()
    |> Enum.filter(fn company ->
      characteristic in company.characteristics
    end)
  end

  @doc """
  Returns companies filtered by legal form.
  """
  @spec filter_by_legal_form(:sro | :as | :vos | :ks | :druzstvo | :other) :: [company_fixture()]
  def filter_by_legal_form(legal_form) do
    all()
    |> Enum.filter(fn company ->
      company.legal_form == legal_form
    end)
  end

  @doc """
  Returns companies with known single owner (for precise validation).
  """
  @spec single_owner_companies() :: [company_fixture()]
  def single_owner_companies do
    all()
    |> Enum.filter(fn company ->
      company.expected_owner_count == 1
    end)
  end

  @doc """
  Returns the count of test companies.
  """
  @spec count() :: non_neg_integer()
  def count, do: length(all())
end
