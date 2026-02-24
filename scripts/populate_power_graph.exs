# Power Graph Sample Population Script
# Bypasses DD seeding dependencies to demonstrate functionality

require Logger

# Create sample Czech companies
companies = [
  %{
    ico: "21893641",
    nazev: "Navigara s.r.o.",
    pravni_forma: "s.r.o.",
    sidlo: "Praha"
  },
  %{
    ico: "12345678",
    nazev: "ACME Software s.r.o.",
    pravni_forma: "s.r.o.",
    sidlo: "Brno"
  },
  %{
    ico: "87654321",
    nazev: "Czech Tech Solutions a.s.",
    pravni_forma: "a.s.",
    sidlo: "Ostrava"
  }
]

# Create sample people
people = [
  %{
    jmeno: "Jan",
    prijmeni: "Novak",
    datum_narozeni: "1980-05-15"
  },
  %{
    jmeno: "Marie",
    prijmeni: "Svobodova",
    datum_narozeni: "1985-12-03"
  }
]

Logger.info("Starting Power Graph population...")

try do
  # Create companies
  _company_entities = Enum.map(companies, fn company_data ->
    Logger.info("Creating company: #{company_data.nazev}")
    {:ok, {_version_id, entity}} = PrismaticPowerGraph.create_czech_company(
      company_data.ico,
      company_data,
      []
    )
    entity
  end)

  # Create people
  _person_entities = Enum.map(people, fn person_data ->
    full_name = "#{person_data.jmeno} #{person_data.prijmeni}"
    Logger.info("Creating person: #{full_name}")
    {:ok, {_version_id, entity}} = PrismaticPowerGraph.create_czech_person(
      full_name,
      person_data,
      []
    )
    entity
  end)

  # Get statistics
  {:ok, stats} = PrismaticPowerGraph.get_statistics()
  Logger.info("Power Graph Statistics: #{inspect(stats)}")

  # Sync to KuzuDB
  Logger.info("Syncing to KuzuDB...")
  {:ok, sync_result} = PrismaticPowerGraph.full_sync_to_kuzu()
  Logger.info("Sync result: #{inspect(sync_result)}")

  Logger.info("Power Graph population completed successfully!")

rescue
  error ->
    Logger.error("Power Graph population failed: #{inspect(error)}")
    :error
end
