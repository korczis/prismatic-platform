#!/bin/bash
fly ssh console --app prismatic-prod <<'EOSCRIPT'
cd /app && bin/prismatic rpc 'Ecto.Adapters.SQL.query!(Prismatic.Repo, "SELECT COUNT(*) FROM cer_vetting_results") |> IO.inspect(label: "Total vetting results")'
EOSCRIPT
