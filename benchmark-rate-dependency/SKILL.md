---
name: benchmark-rate-dependency
description: Trace interest rate benchmarks (overnight rates, interbank offered rates, term rates, compounded indices and averages, base rates) to their administrators, to the rates calculated from them, to the replacement rates named in fallback provisions, and to every loan, floating-rate security and swap leg that references them, as a graph built from the interest rate benchmark concepts of the EDM Council's Financial Industry Business Ontology (FIBO), the open-source, governed ontology of financial concepts used by institutions worldwide. For treasury and ALM, benchmark-transition and legal operations, and model risk. Provides a reference ontology, bundled sample data, and Cypher for rate lookups, a benchmark usage inventory, the blast radius of a rate through derived rates, a contract's rate dependencies and fallback waterfall, contracts with no working fallback, contracts a cessation would strand, hedges on a different rate from the item they hedge, and dependency on each administrator.
metadata:
  neo4j-card-title: "Benchmark Rates: Contract Dependency and Fallbacks"
  neo4j-card-category: Investment Banking
  neo4j-card-description: Built on the EDM Council's FIBO interest rate benchmark concepts, trace every loan, note and swap leg to the benchmarks it rests on, directly, through derived rates or through its fallbacks, and find the contracts a cessation would leave with no working rate.
---

# Benchmark Rates: Contract Dependency and Fallbacks

Use this skill for treasury and asset-liability management, benchmark-transition and legal operations teams, model risk, and developers building on their data, who need to see which contracts depend on an interest rate benchmark, through which derived rates and fallback provisions, rather than reading one contract's rate field at a time.

Source references:

- <https://github.com/edmcouncil/fibo/tree/master/IND> — FIBO Indices and Indicators (IND) domain, EDM Council
- <https://spec.edmcouncil.org/fibo/ontology/IND/MetadataIND/INDDomain> — the FIBO IND domain in the FIBO viewer
- <https://edmcouncil.org/frameworks/industry-models/fibo/> — about FIBO
- <https://www.newyorkfed.org/arrc/publications/fallbacks> — Alternative Reference Rates Committee, publications on fallback language

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. A fallback provision here is a simplified chain of replacement rates, not a reading of the contract's legal text, and nothing here is a benchmark-regulation compliance determination, a valuation or hedge-accounting advice. Treat query results as leads for a legal, treasury or model-risk team to check against the signed documents and the source systems.

## Source ontology and license

The reference ontology is adapted from the interest rate benchmark concepts of the Indices and Indicators (IND) domain of the **Financial Industry Business Ontology (FIBO)**, the open-source, governed ontology of financial concepts developed by the **EDM Council** (Enterprise Data Management Council) with industry subject-matter experts and published under the MIT License, with supporting concepts from FIBO's Derivatives, Financial Business and Commerce, Loans, Business Entities and Foundations domains. Its concepts and definitions — reference interest rate with its tenor and reference currency, overnight rate, interbank offered rate and base rate, floating interest rate, swap leg and basis swap, over-the-counter derivative, loan, security, notional amount, legal entity identifier, and a rate being produced by its publisher — come from FIBO, and `reference` fields in `ONTOLOGY.json` link to the FIBO concepts they draw on. Every FIBO module used is at Release maturity at the source revision used, except the one supplying the `mortgage-backed security` label in the security-type list, which is Provisional.

Be precise about the relationship: this is a simplification of FIBO for a graph demo, not FIBO itself, and it is not endorsed by the EDM Council. Credit FIBO as the source when explaining the reference ontology. The attribution, the copyright notices of the FIBO files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: benchmark dependency lives in the connections, not in a contract's rate field. A term rate or a compounded average rests on an overnight rate published by someone else; a contract on a ceased rate may still be safe because its fallback reaches a live rate, or stuck because every fallback is itself dead; one administrator can sit behind far more of the book than the rates it publishes suggest. Only walking contract to rate, rate to source rate and rate to fallback reveals it.
- The reference ontology is built from a real-world, governed source: the interest rate benchmark concepts of the EDM Council's Financial Industry Business Ontology (FIBO), used by financial institutions worldwide. It keeps FIBO's concepts and definitions but is simplified for a demo, and it adds what FIBO does not cover: a rate's status, how rates are derived from each other, and fallback provisions.
- The bundled sample data is a synthetic book of loans, floating-rate notes and swaps on a set of fictional benchmarks, some ceased, that deliberately seeds each pattern the queries look for, alongside ordinary contracts and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Rates: `Rate {rateId, name, rateType, tenor, currency, status, cessationDate}` with `(Rate)-[:ADMINISTERED_BY]->(LegalEntity {entityId, name, lei})`, exactly one administrator per rate. `status` is `active`, `non-representative` or `ceased`; only `active` counts as working.
- Construction: `(Rate)-[:DERIVED_FROM]->(Rate)` from a rate to each rate it is calculated from (a compounded index from its overnight rate, a term rate from the overnight rate). Chains are short and acyclic.
- Fallbacks: `(Rate)-[:FALLS_BACK_TO {fallbackProvision, fallbackOrder, spreadAdjustment}]->(Rate)`. A provision is a waterfall written for one starting rate; its steps chain rate to rate in `fallbackOrder`. `spreadAdjustment` is in basis points, stated against the rate the provision was written for. Several provisions can link the same two rates.
- Contracts: `(Loan {loanId, currentBalance, balanceAsOfDate, maturityDate})`, `(Security {securityId, name, securityType, currency, maturityDate, faceAmountOutstanding})` and floating `(SwapLeg {legId, legType, payReceive, notional, currency, fixedRate})` each have at most one `-[:REFERENCES_RATE {fallbackProvision}]->(Rate)`. The relationship's `fallbackProvision` names the provision the contract follows; empty means no fallback language. Trades: `(Trade {tradeId, productType, notional, notionalCurrency, maturityDate})-[:HAS_LEG]->(SwapLeg)`, and `(Trade)-[:HEDGES]->(Loan)` or `-[:HEDGES]->(Security)` for a trade booked as a hedge (at most one item per trade).
- Conventions: a contract follows only the `FALLS_BACK_TO` steps whose `fallbackProvision` equals its own. `Loan.currentBalance` is in US dollars; securities and legs are in their own currency; nothing converts between currencies. Every date is a `ZONED DATETIME` at midnight UTC — wrap values in `date()` for display.
- How it departs from FIBO: FIBO's rate classes (overnight rate, interbank offered rate, base rate) become the coded `rateType`, with extra values for kinds FIBO does not name; the administrator is a `LegalEntity` reached through `ADMINISTERED_BY` rather than a separate authority class; `status`, `cessationDate`, `DERIVED_FROM`, `FALLS_BACK_TO` and `HEDGES` are additions, since FIBO has no fallback, cessation or hedge-designation concept. `Trade`, `SwapLeg`, `HAS_LEG`, `LegalEntity`, `Loan` and `Security` keep the labels, keys and property definitions of the packages listed under Related packages, with only the properties this package needs.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Floating rate index`, `Benchmark administrator` or `Credit adjustment spread` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Benchmark | `Rate` | One node per published rate, with a status that says whether it is still usable |
| Administrator | `LegalEntity` via `ADMINISTERED_BY` | The entity publishing each rate, one per rate, resolved across rates |
| Rate construction | `DERIVED_FROM` | A link from a rate to each rate it is calculated from, so dependence can be followed upstream |
| Fallback provision | `FALLS_BACK_TO` with `fallbackProvision` and `fallbackOrder` | Ordered rate-to-rate replacement steps, grouped so a contract's own provision can be told apart from others on the same rates |
| Rate-sensitive contract | `Loan`, `Security`, floating `SwapLeg` via `REFERENCES_RATE` | One link from each floating contract or leg to the rate it resets against, naming the provision it follows and carrying an amount |
| Hedge designation | `HEDGES` | A link from a hedging trade to the item it hedges, so the two rates can be compared |

`Trade` serves the hedge check and lets a trade identifier stand for its legs; no dependency pattern rests on it.

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit. Fallback language held only as contract text has no `FALLS_BACK_TO` counterpart until someone abstracts it into steps.

### Related packages

- Counterparty exposure on swaps, master agreements, collateral and netting are the **OTC Derivatives: Counterparty Exposure and Documentation** package's queries; it shares `Trade`, `SwapLeg`, `HAS_LEG` and `LegalEntity` with this one.
- Loan-level questions — origination terms, delinquency, collateral and borrowers — belong to **Loans and Mortgages**, which shares `Loan`.
- Issuers, market identifiers, listings and fund holdings of securities belong to **Securities: Reference Data and Look-through Exposure**, which shares `Security`.
- Rate fixings, curves and other time series are out of scope; no package in this collection covers them.

Point the user to those packages rather than rebuilding their queries here.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the FIBO source, licensing, copyright or attribution, or exactly which parts of FIBO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use `SHORTEST` path selectors and the `CALL () { … }` scope clause. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$rateId` given for Rate overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Keep `DERIVED_FROM` and `FALLS_BACK_TO` walks bounded (three steps in the queries); raise the bound only if the user's derivation chains or waterfalls are longer. A bound that is too small reports a contract as having no working fallback when its working rate sits further down the waterfall.
- Amounts are summed within one currency only. Say so when presenting totals, and do not add loan balances in US dollars to amounts in other currencies.
- A fallback chain and a status summarise legal documents and administrator announcements. Present fallback findings as items for the legal or transition team to confirm, not as legal conclusions, and treat a rate's status as only as current as the last load.
- Every pattern here has innocent explanations — a fallback amendment signed but not yet loaded, a hedge deliberately on a proxy rate, a provision recorded under the wrong identifier. Present results as leads for review, never as findings.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
