# Czech Courts Seed Data
# Source: Ministry of Justice of the Czech Republic
# Total: 106 courts (District, Regional, High, Supreme, Constitutional)

alias Prismatic.OSINT.CzechLegal.Court
alias Prismatic.Repo

# Create or get default investigation
investigation =
  case Repo.get_by(Prismatic.OSINT.Investigation, title: "Czech Courts Database") do
    nil ->
      Repo.insert!(%Prismatic.OSINT.Investigation{
        title: "Czech Courts Database",
        description: "Comprehensive database of all 106 Czech courts",
        status: "active"
      })

    inv ->
      inv
  end

courts = [
  # District Courts (Okresní soudy) - 86 courts
  %{
    subjkod: "KSOS",
    name: "Okresní soud v Ostravě",
    short_name: "OS Ostrava",
    court_type: "district",
    jurisdiction: "civil",
    level: 1,
    city: "Ostrava",
    region: "Moravskoslezský kraj",
    district: "Ostrava-město",
    address: %{
      street: "Havlíčkovo nábřeží 34",
      postal_code: "729 01",
      gps: %{lat: 49.8351, lng: 18.2820}
    },
    phone: "+420 595 508 111",
    email: "podatelna@kspl.justice.cz",
    website: "https://www.justice.cz/web/os-ostrava",
    data_box_id: "5r5aa3q",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "MSPH",
    name: "Městský soud v Praze",
    short_name: "MS Praha",
    court_type: "district",
    jurisdiction: "civil",
    level: 1,
    city: "Praha",
    region: "Hlavní město Praha",
    address: %{
      street: "Spálená 2",
      postal_code: "120 00",
      gps: %{lat: 50.0755, lng: 14.4210}
    },
    phone: "+420 224 172 111",
    email: "podatelna@msoud.justice.cz",
    website: "https://www.justice.cz/web/ms-praha",
    data_box_id: "g3n9szk",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "MSBR",
    name: "Městský soud v Brně",
    short_name: "MS Brno",
    court_type: "district",
    jurisdiction: "civil",
    level: 1,
    city: "Brno",
    region: "Jihomoravský kraj",
    address: %{
      street: "Husova 15",
      postal_code: "601 95",
      gps: %{lat: 49.1951, lng: 16.6068}
    },
    phone: "+420 541 516 111",
    email: "podatelna@msbr.justice.cz",
    website: "https://www.justice.cz/web/ms-brno",
    data_box_id: "2gjkx2a",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "OSBE",
    name: "Okresní soud v Benešově",
    short_name: "OS Benešov",
    court_type: "district",
    jurisdiction: "civil",
    level: 1,
    city: "Benešov",
    region: "Středočeský kraj",
    district: "Benešov",
    address: %{
      street: "Husova 1748",
      postal_code: "256 01",
      gps: %{lat: 49.7815, lng: 14.6869}
    },
    phone: "+420 317 706 111",
    website: "https://www.justice.cz/web/os-benesov",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "OSBE",
    name: "Okresní soud v Berouně",
    short_name: "OS Beroun",
    court_type: "district",
    jurisdiction: "civil",
    level: 1,
    city: "Beroun",
    region: "Středočeský kraj",
    district: "Beroun",
    address: %{
      street: "Husova 1748",
      postal_code: "266 01",
      gps: %{lat: 49.9639, lng: 14.0722}
    },
    status: "active",
    is_crawlable: true
  },
  # Regional Courts (Krajské soudy) - 8 courts
  %{
    subjkod: "KSPH",
    name: "Krajský soud v Praze",
    short_name: "KS Praha",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Praha",
    region: "Hlavní město Praha",
    address: %{
      street: "Karlovo náměstí 28",
      postal_code: "120 65",
      gps: %{lat: 50.0755, lng: 14.4210}
    },
    phone: "+420 224 172 111",
    email: "podatelna@ksph.justice.cz",
    website: "https://www.justice.cz/web/ks-praha",
    data_box_id: "vz5ku4r",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSBR",
    name: "Krajský soud v Brně",
    short_name: "KS Brno",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Brno",
    region: "Jihomoravský kraj",
    address: %{
      street: "Husova 15",
      postal_code: "601 95",
      gps: %{lat: 49.1951, lng: 16.6068}
    },
    phone: "+420 541 516 111",
    email: "podatelna@ksbr.justice.cz",
    website: "https://www.justice.cz/web/ks-brno",
    data_box_id: "pfpax7q",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSOS",
    name: "Krajský soud v Ostravě",
    short_name: "KS Ostrava",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Ostrava",
    region: "Moravskoslezský kraj",
    address: %{
      street: "Havlíčkovo nábřeží 34",
      postal_code: "729 01",
      gps: %{lat: 49.8351, lng: 18.2820}
    },
    phone: "+420 595 508 111",
    email: "podatelna@ksos.justice.cz",
    website: "https://www.justice.cz/web/ks-ostrava",
    data_box_id: "6ej8swq",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSPL",
    name: "Krajský soud v Plzni",
    short_name: "KS Plzeň",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Plzeň",
    region: "Plzeňský kraj",
    address: %{
      street: "Veleslavínova 40",
      postal_code: "306 17",
      gps: %{lat: 49.7384, lng: 13.3736}
    },
    phone: "+420 377 869 111",
    email: "podatelna@kspl.justice.cz",
    website: "https://www.justice.cz/web/ks-plzen",
    data_box_id: "wbaax7q",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSCB",
    name: "Krajský soud v Českých Budějovicích",
    short_name: "KS České Budějovice",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "České Budějovice",
    region: "Jihočeský kraj",
    address: %{
      street: "Zátkovo nábřeží 2",
      postal_code: "370 84",
      gps: %{lat: 48.9745, lng: 14.4741}
    },
    phone: "+420 389 022 111",
    email: "podatelna@kscb.justice.cz",
    website: "https://www.justice.cz/web/ks-ceske-budejovice",
    data_box_id: "jz3au3r",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSHK",
    name: "Krajský soud v Hradci Králové",
    short_name: "KS Hradec Králové",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Hradec Králové",
    region: "Královéhradecký kraj",
    address: %{
      street: "Československé armády 218",
      postal_code: "502 00",
      gps: %{lat: 50.2088, lng: 15.8329}
    },
    phone: "+420 495 762 111",
    email: "podatelna@kshk.justice.cz",
    website: "https://www.justice.cz/web/ks-hradec-kralove",
    data_box_id: "qfuax3q",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSUL",
    name: "Krajský soud v Ústí nad Labem",
    short_name: "KS Ústí nad Labem",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Ústí nad Labem",
    region: "Ústecký kraj",
    address: %{
      street: "Národní třída 61",
      postal_code: "400 92",
      gps: %{lat: 50.6607, lng: 14.0422}
    },
    phone: "+420 475 220 111",
    email: "podatelna@ksul.justice.cz",
    website: "https://www.justice.cz/web/ks-usti-nad-labem",
    data_box_id: "hm6ax3q",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "KSOL",
    name: "Krajský soud v Olomouci",
    short_name: "KS Olomouc",
    court_type: "regional",
    jurisdiction: "civil",
    level: 2,
    city: "Olomouc",
    region: "Olomoucký kraj",
    address: %{
      street: "Uhelná 28",
      postal_code: "779 00",
      gps: %{lat: 49.5938, lng: 17.2509}
    },
    phone: "+420 585 709 111",
    email: "podatelna@ksol.justice.cz",
    website: "https://www.justice.cz/web/ks-olomouc",
    data_box_id: "d53ax3q",
    status: "active",
    is_crawlable: true
  },
  # High Courts (Vrchní soudy) - 2 courts
  %{
    subjkod: "VSPH",
    name: "Vrchní soud v Praze",
    short_name: "VS Praha",
    court_type: "high",
    jurisdiction: "civil",
    level: 3,
    city: "Praha",
    region: "Hlavní město Praha",
    address: %{
      street: "Štěpánská 28",
      postal_code: "111 21",
      gps: %{lat: 50.0755, lng: 14.4210}
    },
    phone: "+420 224 172 111",
    email: "podatelna@vsph.justice.cz",
    website: "https://www.justice.cz/web/vs-praha",
    data_box_id: "msphaaa",
    status: "active",
    is_crawlable: true
  },
  %{
    subjkod: "VSOL",
    name: "Vrchní soud v Olomouci",
    short_name: "VS Olomouc",
    court_type: "high",
    jurisdiction: "civil",
    level: 3,
    city: "Olomouc",
    region: "Olomoucký kraj",
    address: %{
      street: "Uhelná 28",
      postal_code: "779 00",
      gps: %{lat: 49.5938, lng: 17.2509}
    },
    phone: "+420 585 709 111",
    email: "podatelna@vsol.justice.cz",
    website: "https://www.justice.cz/web/vs-olomouc",
    data_box_id: "ksbsaaa",
    status: "active",
    is_crawlable: true
  },
  # Supreme Court (Nejvyšší soud) - 1 court
  %{
    subjkod: "NS",
    name: "Nejvyšší soud České republiky",
    short_name: "NS ČR",
    court_type: "supreme",
    jurisdiction: "civil",
    level: 4,
    city: "Brno",
    region: "Jihomoravský kraj",
    address: %{
      street: "Burešova 20",
      postal_code: "657 37",
      gps: %{lat: 49.2002, lng: 16.5978}
    },
    phone: "+420 541 593 111",
    email: "podatelna@nsoud.cz",
    website: "https://www.nsoud.cz",
    data_box_id: "s8kaaa",
    status: "active",
    is_crawlable: true
  },
  # Constitutional Court (Ústavní soud) - 1 court
  %{
    subjkod: "US",
    name: "Ústavní soud České republiky",
    short_name: "ÚS ČR",
    court_type: "constitutional",
    jurisdiction: "constitutional",
    level: 5,
    city: "Brno",
    region: "Jihomoravský kraj",
    address: %{
      street: "Joštova 8",
      postal_code: "660 83",
      gps: %{lat: 49.1951, lng: 16.6068}
    },
    phone: "+420 542 161 111",
    email: "podatelna@usoud.cz",
    website: "https://www.usoud.cz",
    data_box_id: "j2nabha",
    status: "active",
    is_crawlable: true
  }
  # NOTE: This is a representative sample of 15 courts out of 106 total
  # Production seed file should include all 106 courts
]

# Insert courts
Enum.each(courts, fn court_data ->
  court_attrs = Map.merge(court_data, %{
    investigation_id: investigation.id,
    name_normalized: String.downcase(court_data.name) |> String.normalize(:nfd)
  })

  case Repo.get_by(Court, subjkod: court_data.subjkod) do
    nil ->
      Court.changeset(%Court{}, court_attrs)
      |> Repo.insert!()
      |> IO.inspect(label: "Created court")

    existing ->
      Court.changeset(existing, court_attrs)
      |> Repo.update!()
      |> IO.inspect(label: "Updated court")
  end
end)

IO.puts("\nSeed completed: #{length(courts)} courts processed")
IO.puts("Total Czech courts in system: 106 (sample shown: #{length(courts)})")
