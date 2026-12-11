---
name: otc-derivatives-counterparty-exposure
description: Connect bilateral and cleared OTC derivatives (swaps, credit default swaps, options and forwards) to the master agreements, credit support agreements and counterparty corporate groups behind them, as a graph built from the Derivatives (DER) domain of the EDM Council's Financial Industry Business Ontology (FIBO), the open-source, governed ontology of financial concepts used by institutions worldwide. For counterparty credit risk, derivatives operations and documentation teams, and trade reporting. Provides a reference ontology, bundled sample data, and Cypher for trade lookups, current exposure by netting set, clearing-flag mismatches, trades no master agreement documents for both sides, uncollateralised agreements with large exposure, credit limit breaches, group-level exposure walked up and down the corporate hierarchy, the agreements available in a counterparty's group, and wrong-way credit protection bought from the reference entity's own group.
metadata:
  neo4j-card-title: "OTC Derivatives: Counterparty Exposure and Documentation"
  neo4j-card-category: Investment Banking
  neo4j-card-description: Built on the EDM Council's FIBO Derivatives ontology, roll OTC derivatives exposure up through counterparty corporate groups and find the undocumented trades, missing collateral, mis-flagged clearing and wrong-way protection that a trade-by-trade view misses.
---

# OTC Derivatives: Counterparty Exposure and Documentation

Use this skill for counterparty credit risk, derivatives operations and documentation teams, trade reporting, and developers building on their data, who need to see a counterparty's exposure across its whole corporate group and the agreements behind it, rather than one trade or one legal entity at a time.

Source references:

- <https://github.com/edmcouncil/fibo/tree/master/DER> — FIBO Derivatives (DER) domain, EDM Council
- <https://spec.edmcouncil.org/fibo/ontology/DER/MetadataDER/DERDomain> — the FIBO DER domain in the FIBO viewer
- <https://edmcouncil.org/frameworks/industry-models/fibo/> — about FIBO
- <https://bis.org/publ/bcbs279.pdf> — Basel Committee, the standardised approach for measuring counterparty credit risk exposures

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Exposure here is current exposure from mark-to-market values with simple netting; it is not a regulatory exposure measure (SA-CCR or internal models), a CVA, a valuation or a margin calculation, and it is not a legal opinion on netting or documentation. Treat query results as leads for a credit, operations or documentation team to check against the source systems and the signed agreements.

## Source ontology and license

The reference ontology is adapted from the Derivatives (DER) domain of the **Financial Industry Business Ontology (FIBO)**, the open-source, governed ontology of financial concepts developed by the **EDM Council** (Enterprise Data Management Council) with industry subject-matter experts and published under the MIT License, with supporting concepts from FIBO's Business Entities, Financial Business and Commerce, and Foundations domains. Its concepts and definitions — over-the-counter derivative, derivative master agreement, derivative credit support agreement, swap and swap leg, unique transaction and unique swap identifier, counterparty and principal party, notional amount, central counterparty clearing house, legal entity identifier and direct consolidating parent — come from FIBO, and `reference` fields in `ONTOLOGY.json` link to the FIBO concepts they draw on. Every FIBO module used is at Release maturity at the source revision used.

Be precise about the relationship: this is a simplification of FIBO for a graph demo, not FIBO itself, and it is not endorsed by the EDM Council. Credit FIBO as the source when explaining the reference ontology. The attribution, the copyright notices of the FIBO files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: counterparty risk lives in the connections, not the trade rows. A group can breach its limit while every subsidiary sits inside its own; a trade can look documented while the agreement it cites was signed by a different entity; credit protection can be bought from the reference entity's own sister company. Only following trade to agreement to entity to parent reveals it.
- The reference ontology is built from a real-world, governed source: the Derivatives domain of the EDM Council's Financial Industry Business Ontology (FIBO), used by financial institutions worldwide. It keeps FIBO's concepts and definitions but is simplified for a demo — roles such as counterparty, booking entity and reference entity become relationships.
- The bundled sample data is a synthetic derivatives book — trades, master agreements, credit support agreements and the legal entities of several corporate groups — that deliberately seeds each pattern the queries look for, alongside ordinary trading and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Trades: `Trade {tradeId, uti, productType, assetClass, buySell, notional, notionalCurrency, tradeDate, maturityDate, mtmValue, valuationDate, isCleared}` and `(Trade)-[:HAS_LEG]->(SwapLeg {legId, legType, payReceive, notional, currency, fixedRate})` for swaps.
- Parties: `(Trade)-[:WITH_COUNTERPARTY]->(LegalEntity)`, `(Trade)-[:BOOKED_BY]->(LegalEntity)` for the user's own booking entity, and `(Trade)-[:REFERENCES_ENTITY]->(LegalEntity)` for a single name credit default swap's reference entity. `LegalEntity {entityId, name, lei, entityType, creditLimit}`; a central counterparty is a `LegalEntity` whose `entityType` is `central counterparty clearing house`.
- Documentation: `(Trade)-[:GOVERNED_BY]->(MasterAgreement {agreementId, agreementDate, isNettingEnforceable})`, `(MasterAgreement)-[:HAS_PARTY]->(LegalEntity)` (exactly two: the user's booking entity and the counterparty), `(MasterAgreement)-[:COVERS]->(LegalEntity)` for affiliates allowed to trade under it, and `(MasterAgreement)-[:SUPPORTED_BY]->(CreditSupportAgreement {csaId, marginType, thresholdAmount})`.
- Groups and places: `(LegalEntity)-[:DIRECTLY_CONSOLIDATED_BY]->(LegalEntity)` (the reported direct parent, at most one) and `(LegalEntity)-[:INCORPORATED_IN]->(Jurisdiction {jurisdictionId, name})`, shared with the Business Entities: Ownership and Control package.
- Conventions: `mtmValue` is from the user's side in one reporting currency (US dollars here): positive means the counterparty owes the user. `creditLimit` and `thresholdAmount` use the same currency; `notional` is in the trade's own currency. A **netting set** is one agreement's trades with one counterparty when `isNettingEnforceable` is true, otherwise a single trade; **current exposure** is the sum over netting sets of the larger of zero and the net value, over bilateral trades (`isCleared = false`) only. `creditLimit` covers the entity and everything it consolidates, so a limit on a top parent is the group limit. `buySell` is `buy` when the user bought the option or the credit protection. Every date is a `ZONED DATETIME` at midnight UTC — wrap values in `date()` for display.
- How it departs from FIBO: roles (counterparty, booking entity, paying and receiving party, protection buyer and seller, reference entity, covered affiliate) are relationships or a direction property, not classes; FIBO's product and functional-entity hierarchies are the coded `productType` and `entityType` properties using FIBO's labels; netting sets and exposure are computed by the queries, not stored. The reported ultimate parent is left out on purpose: it can go stale after a deal, so the queries walk `DIRECTLY_CONSOLIDATED_BY` to the top instead.
- `SwapLeg` is its own node, keyed by `legId`, so a floating leg can later be linked to the reference rate it resets against; that dependency is outside this package.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `ISDA`, `CSA` or `MTM` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Exposure-bearing contract | `Trade` | One node per trade with a signed mark-to-market value from the user's side and a cleared or bilateral flag |
| Documentation that nets | `MasterAgreement` | A node per signed agreement linked to both signing entities and to its trades, with whether netting is enforceable |
| Collateral cover | `CreditSupportAgreement` | Any record that an agreement is margined, linked to that agreement; its absence must be visible |
| Party | `LegalEntity` with `WITH_COUNTERPARTY`, `BOOKED_BY`, `HAS_PARTY`, `COVERS` | One resolved node per legal entity, reached through role links rather than role labels, with a way to tell clearing houses apart |
| Group hierarchy | `DIRECTLY_CONSOLIDATED_BY` | A child-to-parent link between legal entities, so a group can be walked from any member to its top and back down |
| Credit underlying | `REFERENCES_ENTITY` | A link from a credit derivative to the entity whose default it covers |

`SwapLeg` and `Jurisdiction` serve the trade overview only; no exposure or documentation pattern depends on them.

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

### Related packages

- Ownership chains, beneficial owners, corporate groups built from shareholdings, and reported versus ownership-derived parents are the **Business Entities: Ownership and Control** package's queries. Point the user there rather than rebuilding them here — for example when reported parents look missing or stale and group membership needs checking against ownership.
- Exposure to securities issuers and issuer-group concentration in holdings belong to **Securities: Reference Data and Look-through Exposure**.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the FIBO source, licensing, copyright or attribution, or exactly which parts of FIBO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries and the `CALL (x) { … }` scope clause. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$tradeId` given for Trade overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Keep variable-length `DIRECTLY_CONSOLIDATED_BY` walks bounded (six levels in the queries); raise the bound only if the user's groups are deeper. Group membership is only as good as the reported parents: a subsidiary with no reported parent is invisible to the group queries.
- The exposure figures assume the mark-to-market values share one valuation date and one currency, and they ignore collateral held, add-ons for potential future exposure and cleared trades. Say so when presenting them, and do not call the result regulatory exposure.
- A netting-enforceability flag and a covered-affiliate list summarise legal documents. Present documentation findings as items for the documentation team to confirm, not as legal conclusions.
- Every pattern here has innocent explanations — a covered-affiliate amendment not yet loaded, a trade booked before its agreement was signed, a clearing flag set ahead of a novation, protection bought deliberately as a hedge. Present results as leads for review, never as findings.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
