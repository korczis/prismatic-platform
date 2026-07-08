# Nomad Install Notes (NEPROVEDENO — čeká na GO)

## České shrnutí

Instalace nomad binary NEBYLA provedena (pravidlo 12 Promptu 4/10: bez explicitního povolení neinstalovat). Tento dokument je připravený postup — kopíruje ověřený flow z Vault labu (checksum-verified user-local binary, žádná služba, revert = smazání souboru).

## Postup (po GO)

```bash
# 1. pin: community řada (1.x je nyní +ent-only, viz ../vault/lab/REPORT.md F2)
V=2.0.3
cd "$SCRATCH"   # ne do repa
curl -fsSO https://releases.hashicorp.com/nomad/${V}/nomad_${V}_linux_amd64.zip
curl -fsSO https://releases.hashicorp.com/nomad/${V}/nomad_${V}_SHA256SUMS
grep linux_amd64.zip nomad_${V}_SHA256SUMS | sha256sum -c -   # MUSÍ říct OK
unzip -o -q nomad_${V}_linux_amd64.zip nomad -d ~/.local/bin
nomad version    # očekávané: Nomad v2.0.3
rm nomad_${V}_linux_amd64.zip
```

## Co instalace NEdělá

Žádný systemd unit, žádný autostart, žádný zápis mimo `~/.local/bin/nomad`, žádné capabilities (raw_exec v labu běží pod uživatelem; produkční `exec` driver s cgroups bude vyžadovat root agenta — to je produkční rozhodnutí, ne lab).

## Revert

`rm ~/.local/bin/nomad`

## Evidence

- `command -v nomad` → NOT INSTALLED (2026-07-07)
- releases.hashicorp.com/nomad/ → community: 2.0.1–2.0.3; 1.20.x jen `+ent` (curl scan 2026-07-07)
