# jaffle shop, on reble

This is dbt's canonical [jaffle-shop-classic](https://github.com/dbt-labs/jaffle-shop-classic)
example, ported to [**Reble**](https://github.com/satya1395/reble) — same seeds,
same five models, but **branch-per-PR for the data**: every pull request gets a
zero-copy warehouse branch, and the row-level diff lands as a PR comment.

**→ See it live in a [pull request](../../pulls?q=is%3Apr).**

## The side-by-side

The original dbt project is preserved in [`dbt_models/`](dbt_models/); the Reble
port lives in [`models/jaffle/`](models/jaffle/). Same logic, two formats:

| dbt (`dbt_models/staging/stg_orders.sql`) | reble (`models/jaffle/stg_orders.sql`) |
|---|---|
| Jinja `{{ ref('raw_orders') }}`, `schema.yml`, `dbt_project.yml` | plain SQL — the filename is the table name, deps read from the SQL |

## Run it yourself (zero services)

```bash
pip install reble
git clone https://github.com/satya1395/jaffle-shop-classic && cd jaffle-shop-classic
reble load raw.customers seeds/raw_customers.csv
reble load raw.orders    seeds/raw_orders.csv
reble load raw.payments  seeds/raw_payments.csv
reble run                          # builds all five models into local Iceberg

# the demo fix: returned orders shouldn't count toward lifetime value
#   (add WHERE o.status NOT IN ('returned','return_pending') to customers.sql)
reble branch create fix-clv-returns    # scope + pins inferred from your edit
reble run
reble diff                             # → jaffle.customers: ~6 changed
reble promote
```

Since reble v0.1.0 the branch step is optional in a git repo: `git switch -c
fix-clv-returns`, make the edit, and plain `reble run` creates the data branch
for you, named after your git branch.

## Coming from dbt? The translation table

| in dbt | in reble |
|---|---|
| `profiles.yml`, targets, `--target dev` | **nothing — branches replace environments** (see FAQ) |
| a dev schema per developer | a zero-copy branch per change |
| `{{ ref('stg_orders') }}` | just write `jaffle.stg_orders` — deps are parsed from your SQL |
| sources + `dbt seed` | `reble load raw.orders seeds/raw_orders.csv` |
| `dbt run` | `reble run` |
| Slim CI (`state:modified+ --defer`, artifacts) | `reble run` default behavior — canonical-AST fingerprints, only changed models + their cascade run |
| Slim CI GitHub setup | copy [`.github/workflows/reble-pr.yml`](.github/workflows/reble-pr.yml) |
| promoting dev work | `reble promote` — atomic fast-forward, refused if main moved |

## FAQ (the questions dbt users actually ask)

**Where do I configure environments?**
You don't. In dbt, an "environment" is a parallel schema you point a target at —
built ahead of time, shared, drifting. In Reble the *branch is the environment*:
created in milliseconds when you need it, scoped to the tables your change
touches, reading everything else from prod **pinned at the moment you branched**,
and deleted when you're done. There is nothing to set up, name, or keep fresh.

**So what is "prod"?**
`main` — the default state of the warehouse. `reble promote` fast-forwards your
branch's tables onto it; that's the entire deployment story.

**How do two developers avoid stepping on each other?**
They don't need to coordinate: branches are independent Iceberg refs. Promotes
are sequential; if your scoped tables moved on main since you branched, promote
refuses and you rerun on current main — never a data merge.

**Where's my `--defer`? How does it run only changed models?**
Built in. Every model is fingerprinted on its canonical AST composed with its
upstreams' fingerprints — whitespace and comments don't count, logic does, and
upstream changes cascade. `reble run` executes exactly the stale set.

**Where are schema.yml tests?**
Not built yet (honest). The PR diff/profile covers the review question
("what rows does this change?"); assertions are on the roadmap.

**Incremental models?**
v0.2 — FULL rebuilds only today. At this repo's scale a full rebuild is
sub-second; the incremental design (per-branch watermarks, upsert by key) is
validated in [reble's spikes](https://github.com/satya1395/reble/tree/main/spikes/05-incremental).

**Where does the query actually run? Does "local" mean it downloads the warehouse?**
No. There is no database server anywhere — the "warehouse" is Parquet files in
Iceberg layout (local disk here; your S3 bucket in team mode), and the query
engine (DuckDB) lives inside the CLI. Each `reble run` reads *just what that
run needs*: only the tables your changed models touch, only the columns their
SQL references, at the pinned snapshots — streamed through memory, results
written back. Nothing is replicated, synced, or stored locally. It's the same
I/O a remote warehouse does internally; only the CPU location (and the bill)
moved.

**Can my team share a warehouse?**
Team mode: point `reble.yml` at S3 (+ `catalog_properties` for
MinIO/R2 endpoints; on AWS the standard credential chain just works). The full
loop — branch, pins, diff, promote — is
[validated over MinIO and real AWS S3](https://github.com/satya1395/reble/blob/main/spikes/06-s3-team-mode/RESULTS.md);
per-op latency on real S3 lands around 0.3–1s. Honest remainder: the branch *data* and refs live in
the bucket (any Iceberg reader sees them), but branch *identity* — the list of
branches, their scopes and pins — currently lives in a local state file, so
teammates don't see each other's branches yet. Shared branch state (Postgres,
alongside the shared catalog) is the planned team-mode piece. Local SQLite
mode, used in this repo, is single-user.

## The workflow

[`.github/workflows/reble-pr.yml`](.github/workflows/reble-pr.yml) (~70 lines,
hermetic, copy it into any repo): on every PR it rebuilds main from seeds,
branches for the PR, runs only the changed models against epoch-pinned inputs,
and posts the diff as a comment.

---

*Original jaffle shop © dbt Labs, Apache 2.0. The port keeps their license and
their data; only the model format changed.*
