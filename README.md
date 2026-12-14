# Crystal Clear — public ledger

This repository holds the public side of the Open Proof Protocol (OPP) used by
[Crystal Clear](https://crystalclear.guide):

- **`spec/`** — the binding text of each protocol version. Each file is frozen: a
  change to the rules is a new version with a new file.
- **`snapshots/`** — daily copies of the public ledger and of every published guide
  manifest, kept outside our database (the texts of guide pages are not copied). Production starts with the pilot on
  `main`; demo data lives only on the `demo` branch. How to check them:
  [`snapshots/README.md`](snapshots/README.md).
- **`tools/snapshot.mjs`** and **`.github/workflows/snapshot.yml`** — the daily job that
  writes them. It reads only public data.
- **`tools/verify.mjs`** — a copy of the site's ledger checker (`/ledger/verify.mjs`), used by
  the job and by anyone checking a snapshot. Update it when the site's checker changes.

## Check that the rules are the ones the ledger was started with

The first record of protocol version `opp/0.4` is `protocol_activated`. Its
`subject_hash` is the SHA-256 of `spec/opp-0.4.md`, byte for byte:

```
sha256sum spec/opp-0.4.md
# 4c3157740cf7c69c0e15ab5a7e29ca845b7104f93455bad91d558a876188f1b0
```

Compare it with the `subject_hash` of the `protocol_activated` record in the
ledger download at <https://crystalclear.guide/ledger>.

The full recipe for checking every record, worked examples and a checker
without dependencies are at <https://crystalclear.guide/ledger/verify>.

## Timestamps (OpenTimestamps)

Each activated spec file has an [OpenTimestamps](https://opentimestamps.org) stamp next to it
(`spec/opp-0.4.md.ots`), made by the daily job the first time it sees the file. Check it at
<https://opentimestamps.org> (drop the `.ots` file, then `spec/opp-0.4.md`) or with
`ots verify spec/opp-0.4.md.ots` (needs a Bitcoin Core node; see `snapshots/README.md` for
`--no-bitcoin`). It proves that this exact text existed no later than the
Bitcoin block it points to. The stamp for `opp-0.4.md` was made after the protocol
was activated on 2026-12-01, so it does not prove the 1 December date: that rests on the ledger's own
`protocol_activated` record and this repository's history.

The newest record of the production ledger is stamped the same way each day new records arrive; see
"Timestamps" in [`snapshots/README.md`](snapshots/README.md#how-to-check-a-snapshot).

## Licences

Copyright © 2026 Dmitriy Sobolev. The rights are expected to pass to a French company (SASU)
once it is founded; this section will then name it.

| Path | What it is | Licence |
| --- | --- | --- |
| `spec/` | The text of each protocol version | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) |
| `snapshots/*/ledger.json`, `snapshots/*/ledger-rejected.json` | Copies of the public ledger | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) |
| `snapshots/production/timestamps/`, `spec/*.ots` | OpenTimestamps proofs and the small files they stamp | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) |
| `snapshots/*/manifests/` | Published versions of guides (stages, paths, materials, links) | **Not licensed** — see below |
| `tools/`, `.github/` | The snapshot job and the ledger checker (`verify.mjs`) | [Apache 2.0](LICENSE) |
| `README.md`, `snapshots/README.md` | These explanations | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) |
| Anything else | | [Apache 2.0](LICENSE) |

The same table applies to the `demo` branch (`snapshots/demo/`, including the leftover
`snapshots/demo/texts/`, which is not licensed either: it holds guide page texts).

**Guide manifests are not licensed.** All rights stay with the author of each guide. You may
download them, compute their hashes and compare them with the ledger — that is what they are kept
here for — and you may keep unchanged copies of this repository (for example a fork or a mirror) so
that the record can be checked independently of us. Reusing a guide's structure for another guide or
service needs its author's permission.

The files carry no licence headers on purpose: `spec/opp-0.4.md` and every manifest are fingerprinted
byte for byte in the ledger, so they are never edited, and `tools/verify.mjs` is kept identical to the
file the site serves. This table is where the licence of each file is stated.

To credit the spec or the ledger data under CC BY 4.0, a line like this is enough:
*"Open Proof Protocol / Crystal Clear public ledger, © Dmitriy Sobolev, CC BY 4.0,
https://github.com/sablest/crystalclear-opp"*. If you changed it, say so.
