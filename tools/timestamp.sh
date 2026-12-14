#!/usr/bin/env bash
# OpenTimestamps for the production snapshot. Run by .github/workflows/snapshot.yml after the snapshot.
#
#   tools/timestamp.sh <snapshot folder> <spec folder>
#   e.g. tools/timestamp.sh target/snapshots/production target/spec
#
# Needs the `ots` command (pip package opentimestamps-client). It only ever ADDS files; it never touches
# ledger.json, the manifests or the spec texts. What it does:
#
#   1. Upgrades every stamp that is not complete yet (`ots upgrade`). A new stamp only holds the promise
#      of the OpenTimestamps calendars; a few hours later Bitcoin has confirmed it and the upgrade writes
#      the full proof into the same .ots file, so it can be checked without those calendars.
#   2. Stamps the newest record of the ledger. It writes <snapshot folder>/timestamps/record-<chain_seq>.txt,
#      which names that record and its hash, and stamps that small file (record-<chain_seq>.txt.ots).
#      Each record's hash covers the hash of the record before it, so the stamp on the newest record
#      covers every record up to it. A day without new records adds nothing.
#   3. Stamps every spec file the ledger has activated and that has no stamp yet (<spec folder>/<name>.md.ots).
#
# A stamp proves that the stamped bytes existed no later than the Bitcoin block that confirms it. It says
# nothing about how long before that they existed.
#
# It never fails the daily job: if the OpenTimestamps servers do not answer, it prints a warning and the
# next run tries again (a record or spec file without a stamp is stamped on the next run; a stamp that
# could not be upgraded is upgraded on the next run). The exit code is always 0.

set -u
OUT=${1:?snapshot folder}
SPEC=${2:?spec folder}
OTS=${OTS:-ots}
DIR="$OUT/timestamps"

warn() { echo "::warning::OpenTimestamps: $*"; }

if ! command -v "$OTS" > /dev/null; then
  warn "the ots command is not installed; nothing stamped. The next run tries again."
  exit 0
fi

# ---------------------------------------------------------------------------------------------------
# 1. Upgrade the stamps that are not complete yet.

for stamp in "$DIR"/*.ots "$SPEC"/*.ots; do
  [ -e "$stamp" ] || continue
  # A complete stamp already holds its Bitcoin proof: nothing to do, no network call.
  if "$OTS" info "$stamp" 2>/dev/null | grep -q BitcoinBlockHeaderAttestation; then continue; fi
  # `ots upgrade` exits 1 while Bitcoin has not confirmed the stamp yet (normal for a few hours).
  if ! "$OTS" -q upgrade "$stamp"; then
    echo "Not confirmed in Bitcoin yet: $stamp (the next run tries again)."
  fi
  # `ots upgrade` keeps the old file as <name>.bak. Keep the old one if the new one was not written;
  # otherwise drop the backup, which must not be committed.
  if [ -e "$stamp.bak" ]; then
    if [ -s "$stamp" ]; then rm -f "$stamp.bak"; else mv -f "$stamp.bak" "$stamp"; fi
  fi
done

# ---------------------------------------------------------------------------------------------------
# 2. Stamp the newest record.

head=$(node -e '
  const { events } = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))
  if (!Array.isArray(events) || events.length === 0) process.exit(0)
  const last = events.reduce((a, b) => (b.chain_seq > a.chain_seq ? b : a))
  if (!/^[0-9]+$/.test(String(last.chain_seq)) || !/^[0-9a-f]{64}$/.test(last.hash)) process.exit(1)
  console.log(`${last.chain_seq} ${last.hash} ${last.protocol_version ?? ""}`)
' "$OUT/ledger.json") || { warn "could not read the newest record of $OUT/ledger.json; nothing stamped."; head=''; }

if [ -n "$head" ]; then
  read -r seq hash protocol <<< "$head"
  anchor="$DIR/record-$seq.txt"
  if [ -e "$anchor.ots" ]; then
    echo "Record $seq is already stamped ($anchor.ots)."
  else
    mkdir -p "$DIR"
    # The stamped file. Its exact bytes are what the stamp proves; never edit it afterwards.
    printf 'Crystal Clear public ledger (production)\nchain_seq: %s\nhash: %s\nprotocol: %s\n' \
      "$seq" "$hash" "$protocol" > "$anchor"
    if "$OTS" stamp --timeout 30 "$anchor"; then
      echo "Stamped record $seq ($hash): $anchor.ots"
    else
      rm -f "$anchor" "$anchor.ots"
      warn "could not stamp record $seq (servers did not answer); the next run tries again."
    fi
  fi
fi

# ---------------------------------------------------------------------------------------------------
# 3. Stamp spec files that have no stamp yet. Only a spec the ledger has activated: its sha256 is the
#    subject_hash of a protocol_activated record. A draft of a later version is never stamped.

activated=$(node -e '
  const { events } = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))
  for (const e of events ?? []) if (e.kind === "protocol_activated" && e.subject_hash) console.log(e.subject_hash)
' "$OUT/ledger.json" 2>/dev/null) || activated=''

for spec in "$SPEC"/*.md; do
  [ -e "$spec" ] || continue
  [ -e "$spec.ots" ] && continue
  sum=$(sha256sum "$spec" | cut -c1-64)
  grep -qx "$sum" <<< "$activated" || continue
  if "$OTS" stamp --timeout 30 "$spec"; then
    echo "Stamped $spec: $spec.ots"
  else
    rm -f "$spec.ots"
    warn "could not stamp $spec (servers did not answer); the next run tries again."
  fi
done

exit 0
