---
name: index-and-benchmark-overlap
description: Connect equity, credit and blended indices, their providers, their constituents with weights and membership dates, the issuers and corporate groups behind those constituents, and the funds that track an index or are benchmarked against one, as a graph built from the Indices and Indicators (IND) and Securities (SEC) domains of the EDM Council's Financial Industry Business Ontology (FIBO). For portfolio managers, investment risk, product governance, and index and ETF teams. Provides a reference ontology, bundled sample data, and Cypher for index constituents at a date, fund-versus-benchmark overlap and active share, overlap between funds with different benchmarks, crowded positions outside every index, issuer-group concentration inside an index across share classes, subsidiaries and blended benchmarks, and which funds an index rebalance reaches, directly or through a blended benchmark.
metadata:
  neo4j-card-title: "Indices and Benchmarks: Constituents and Fund Overlap"
  neo4j-card-category: Asset Management
  neo4j-card-description: Built on the EDM Council's FIBO index and securities ontologies, see what each index and blended benchmark holds, how much of a fund is really its benchmark or another fund, which issuer groups breach an index cap, and which funds a rebalance reaches.
---

# Indices and Benchmarks: Constituents and Fund Overlap

Use this skill for portfolio managers, investment risk and product-governance teams, and index and ETF teams who need to know what an index holds on a date, how far an active fund really departs from its benchmark, which funds duplicate each other, how much of a benchmark one corporate group is once all its share classes and subsidiaries are combined, and which funds an index change reaches, including through blended benchmarks.

Source references:

- <https://github.com/edmcouncil/fibo/tree/master/IND> — FIBO Indices and Indicators (IND) domain, EDM Council
- <https://spec.edmcouncil.org/fibo/ontology/IND/MetadataIND/INDDomain> — the FIBO IND domain in the FIBO viewer
- <https://edmcouncil.org/frameworks/industry-models/fibo/> — about FIBO
- <https://neo4j.com/developer/industry-use-cases/finserv/investment-banking/mutual-fund-dependency/> — mutual fund dependency analysis on a graph
- <https://neo4j.com/developer/industry-use-cases/whitepapers/finserv/asset-management/enhancing-portfolio-diversification-link-prediction/> — portfolio diversification with graph link prediction

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. It is not investment advice, an index methodology, a regulatory compliance determination or a finding of closet indexing. Treat query results as leads for a portfolio manager, risk analyst or product-governance reviewer to check, and do not present design choices or thresholds as regulatory guidance.

## Source ontology and license

The reference ontology is adapted from the **Financial Industry Business Ontology (FIBO)**, the open-source, governed ontology of financial concepts developed by the **EDM Council** (Enterprise Data Management Council) with industry subject-matter experts and published under the MIT License. Its concepts and definitions — reference index (benchmark), equity index, credit index, basket of securities and securities basket constituent, basket of indices and its constituents, capitalization-based weighting, index name, fund, exchange-traded fund, fund manager, share issuer and share class — come from FIBO's Indices and Indicators (IND) and Securities (SEC) domains, and `reference` fields in `ONTOLOGY.json` link to the FIBO concepts they draw on. The `Security`, `LegalEntity` and `Fund` labels are shared with the Securities: Reference Data and Look-through Exposure package.

Be precise about the relationship: this is a simplification of FIBO for a graph demo, not FIBO itself, and it is not endorsed by the EDM Council. Credit FIBO as the source when explaining the reference ontology. The attribution, the copyright notices of the FIBO files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: indices, funds and issuers form one web. A fund's real distance from its benchmark, the weight of one corporate group across several share classes, and the reach of an index change through blended benchmarks only show when the memberships, holdings and ownership links are followed together.
- The reference ontology is built from a real-world, governed source: the EDM Council's Financial Industry Business Ontology (FIBO), its index and securities-basket concepts simplified for a demo, with index membership as a weighted, dated relationship.
- The bundled sample data is a synthetic market of index providers, indices, issuers and funds that deliberately seeds each pattern the queries look for, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Indices: `(Index {indexId, name, indexType, currency, weightingMethod, weightingDate})-[:PUBLISHED_BY]->(LegalEntity)`, the index provider. `indexType` is `equity index`, `credit index` or `blended index` (an open set).
- Membership: `(Security)-[:CONSTITUENT_OF {weightPct, fromDate, toDate}]->(Index)`. A membership is in force from `fromDate` up to, but not including, `toDate`; an empty `toDate` means current, and dates after the index's `weightingDate` are an announced rebalance. A security that leaves and rejoins has two relationships to the same index.
- Blended benchmarks: `(Index)-[:CONSTITUENT_OF {weightPct, fromDate, toDate}]->(Index)`, a component at a fixed weight. A blended index's weight in a security is the product of `weightPct / 100` along the route, summed over routes.
- Issuers and groups: `(Security {securityId, name, securityType})-[:ISSUED_BY]->(LegalEntity {entityId, name, lei, countryCode})-[:DIRECTLY_CONSOLIDATED_BY]->(LegalEntity)`, as in LEI Level 2 records; the ultimate parent has no outgoing link. A company with several share classes has one `Security` per class.
- Funds: `(Fund {fundId, name, fundType, reportingDate})-[:HOLDS {weightPct}]->(Security)`, `-[:MANAGED_BY]->(LegalEntity)`, and at most one of `-[:TRACKS]->(Index)` (passive) or `-[:BENCHMARKED_AGAINST]->(Index)` (active).
- Conventions: every `weightPct` is a percentage, 0–100 — of the index's value on `CONSTITUENT_OF`, of the fund's total net assets on `HOLDS`. Overlap is the sum of the smaller of two weights per security; active share is 100 minus overlap with the benchmark. Codes are ISO: 3166-1 alpha-2 countries, 4217 currencies, 17442 LEIs. Every date is a `ZONED DATETIME` at midnight UTC (Import does not accept `DATE` for local CSV files) — compare with `datetime(...)`, not `date(...)`.
- How it departs from FIBO: FIBO's index and basket class hierarchy becomes the `indexType` property; basket constituents become one weighted, dated `CONSTITUENT_OF` relationship whether the constituent is a security or an index; provider, tracking and benchmark roles are relationships. Index levels, returns, divisors, market capitalization figures and credit-event terms are left out.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Benchmark`, `Index member` or `Portfolio` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Benchmark | `Index` | One node per index, reached by its constituents through weighted, dated membership edges, so composition can be read on any date |
| Index membership | `CONSTITUENT_OF` from `Security` | A weight in percent of the index, with start and end dates; a snapshot without dates supports overlap but not rebalance questions |
| Composite benchmark | `CONSTITUENT_OF` between `Index` nodes | Index-to-index edges with fixed weights and dates, so look-through multiplies along the route; without them every blend must be flattened in advance |
| Portfolio | `Fund`, `HOLDS` | A portfolio node with weighted positions in the same instrument nodes the indices hold, so the two can be intersected |
| Mandate | `TRACKS`, `BENCHMARKED_AGAINST` | A link from each portfolio to the index it replicates or is measured against |
| Issuer and its group | `LegalEntity`, `ISSUED_BY`, `DIRECTLY_CONSOLIDATED_BY` | An issuer node with a parent link that can be walked to the top, so share classes and subsidiaries combine into one group |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

### Out of scope

- Fund-of-funds look-through, and a fund's exposure and concentration by issuer group, belong to the Securities: Reference Data and Look-through Exposure package; point the user there rather than rebuilding them. This package's concentration query is anchored on an index's weights, not a fund's.
- Index level calculation, returns and performance attribution are not covered: the reference ontology holds no prices, levels or returns.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the FIBO source, licensing, copyright or attribution, or exactly which parts of FIBO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries and the `CALL (x) { … }` scope clause. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$indexId` given for Index constituents at a date) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Two queries return `p`, the path itself: the route from an issuer group down to a security and into an index, and the route from a rebalanced index to each fund it reaches. Show it as a graph where the client can draw one, alongside the table of names.
- Keep variable-length walks bounded: `CONSTITUENT_OF` at three relationships from a security (two levels of blended index) and two between indices, and `DIRECTLY_CONSOLIDATED_BY` at four levels. A bound that is too small splits a corporate group or misses a blend, and says nothing about it; raise it when the user's structures are deeper.
- Weights are only comparable on the same day. Read index membership at the fund's `reportingDate` or the index's `weightingDate`, and say which date a figure describes. A membership with a future `fromDate` or `toDate` is an announcement, not the current index.
- High overlap with a benchmark is a lead for a product-governance review, not a finding of closet indexing, which also needs tracking error and fees. Concentration caps differ by index methodology and regulation; present breaches against the cap the user names. "Outside every index" means outside every index loaded in the database.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
