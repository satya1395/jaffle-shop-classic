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

## The workflow

[`.github/workflows/reble-pr.yml`](.github/workflows/reble-pr.yml) (~70 lines,
hermetic, copy it into any repo): on every PR it rebuilds main from seeds,
branches for the PR, runs only the changed models against epoch-pinned inputs,
and posts the diff as a comment.

---

*Original jaffle shop © dbt Labs, Apache 2.0. The port keeps their license and
their data; only the model format changed.*
