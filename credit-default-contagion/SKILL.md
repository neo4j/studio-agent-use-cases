---
name: credit-default-contagion
description: Trace corporate credit risk through the graph that joins obligors — legal entities in consolidated groups, the bonds and shares they issue, the guarantees, bank letters of credit and bond-insurer wraps by which one entity answers for another's debt, agency ratings with credit watch, credit events from bankruptcy to missed payments, and the funds that hold the debt — built from the guaranty, credit event and credit rating ontologies of the EDM Council's Financial Industry Business Ontology (FIBO). For credit risk, large-exposures reporting, fixed-income portfolio risk and insurers' investment risk teams. Provides a reference ontology, bundled sample data, and Cypher for entity credit profiles, split ratings, ratings that rest on a guarantor on credit watch or below investment grade, funds exposed to recent credit events, the blast radius of one default through its group and its guarantees, the funds a default hits, circular guarantee chains, and connected-counterparty groups for large-exposure limits.
metadata:
  neo4j-card-title: "Credit Risk: Guarantees, Ratings and Default Contagion"
  neo4j-card-category: Investment Banking
  neo4j-card-description: Built on the EDM Council's FIBO credit ontologies, follow one default through corporate groups, guarantees and letters of credit into the portfolios that hold the debt, and find circular guarantees, connected counterparties and ratings resting on a weakened guarantor.
---

# Credit Risk: Guarantees, Ratings and Default Contagion

Use this skill for credit risk, large-exposures reporting, fixed-income portfolio risk and insurers' investment risk teams, and developers building on their data, who need to know how far one obligor's default reaches through its group and the guarantees it gave, whether guarantees loop back on themselves, which counterparties form one connected group, and which ratings rest on a guarantor that is weakening.

Source references:

- <https://github.com/edmcouncil/fibo/tree/master/FBC> — FIBO Financial Business and Commerce (FBC) domain, EDM Council
- <https://spec.edmcouncil.org/fibo/ontology/FBC/MetadataFBC/FBCDomain> — the FIBO FBC domain in the FIBO viewer
- <https://edmcouncil.org/frameworks/industry-models/fibo/> — about FIBO
- <https://www.bis.org/committees/bcbs/basel-framework/standard/lex?allChapters=true> — Basel Framework, large exposures standard (LEX), which defines groups of connected counterparties

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. It is not a credit rating, investment advice, a large-exposures calculation or a regulatory determination of which counterparties are connected. Treat query results as leads for a credit analyst to review, and do not present design choices or thresholds as regulatory guidance.

## Source ontology and license

The reference ontology is adapted from the **Financial Industry Business Ontology (FIBO)**, the open-source, governed ontology of financial concepts developed by the **EDM Council** (Enterprise Data Management Council) with industry subject-matter experts and published under the MIT License. Its concepts and definitions — guaranty, guarantor, letter of credit guaranty, insurance-backed guaranty, joint guaranty, priority level, credit event and its entity-specific and obligation-specific kinds (bankruptcy, moratorium, failure to pay, restructuring and others), credit rating, credit rating agency, instrument and organization credit rating, credit watch, investment grade quality — come from FIBO's Financial Business and Commerce (FBC) domain, with business entity, legal entity identifier and consolidating parent from Business Entities (BE) and security, issuer, subordination and fund from Securities (SEC). `reference` fields in `ONTOLOGY.json` link to the FIBO concepts they draw on.

Be precise about the relationship: this is a simplification of FIBO for a graph demo, not FIBO itself, and it is not endorsed by the EDM Council. FIBO's credit ratings ontology is still Provisional in the release used. Credit FIBO as the source when explaining the reference ontology. The attribution, the copyright notices of the FIBO files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: credit risk travels along connections a list of obligors hides. A parent's default reaches its subsidiaries' bonds and every bond it guaranteed, including one issued outside its group; two groups with no common owner become one risk through a single guarantee; a bond stays rated investment grade on the strength of a guarantor already on credit watch.
- The reference ontology is built from a real-world, governed source: the credit ontologies of the EDM Council's Financial Industry Business Ontology (FIBO). It keeps FIBO's concepts and definitions, simplified for a demo — guarantor, issuer and rating agency are relationships to one legal entity, and FIBO's class hierarchies become coded properties.
- The bundled sample data is a synthetic credit market of issuers, groups, bonds, guarantees, ratings, credit events and funds that deliberately seeds each pattern the queries look for, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Issuers and groups: `(Security {securityId, name, securityType, currency, faceAmountOutstanding, maturityDate, seniority})-[:ISSUED_BY]->(LegalEntity {entityId, name, lei})` and `(LegalEntity)-[:DIRECTLY_CONSOLIDATED_BY]->(LegalEntity)` from subsidiary to direct parent, as in LEI Level 2 records. These follow the packages that define them, unchanged.
- Guarantees: `(Guarantee {guaranteeId, guaranteeType, coveragePct, priorityLevel})-[:COVERS]->(Security)` and `-[:GUARANTEED_BY]->(LegalEntity)`, one or more guarantors (two or more for a joint guaranty). Guarantor to obligor is three hops: guarantor ← guarantee → security → issuer. Several guarantees on one security rank by `priorityLevel`, 1 first.
- Ratings: `(Rating {ratingId, ratingValue, investmentGrade, watchStatus, ratingDate})-[:RATES]->(Security)` for an instrument rating or `-[:RATES]->(LegalEntity)` for an issuer rating, never both, and `-[:ASSIGNED_BY]->(LegalEntity)` to the agency. One node per agency per rated thing, current rating only. Agencies use different scales, so compare `investmentGrade`, never `ratingValue` text.
- Credit events: `(CreditEvent {eventId, eventType, eventDate})-[:AFFECTS]->(LegalEntity)` for an entity-specific event or `-[:AFFECTS]->(Security)` for an obligation-specific one; the obligor of a security event is its issuer.
- Holdings: `(Fund {fundId, name, fundType, baseCurrency, reportingDate})-[:HOLDS {weightPct, marketValue}]->(Security)`, as defined by the securities package; `weightPct` is percent of the fund's net assets, `marketValue` is in the fund's base currency.
- Conventions: `coveragePct` is a percentage (0–100) of the security's scheduled principal and interest; `faceAmountOutstanding` and `marketValue` are in whole currency units. Every date is a `ZONED DATETIME` at midnight UTC — compare with `datetime(...)`, and wrap values in `date()` for display.
- How it departs from FIBO: guaranty, rating and credit-event class hierarchies are coded properties using FIBO's labels; investment grade quality is a boolean; FIBO's priority level is an integer; guarantor, issuer, consolidating parent and rating agency are relationships to one `LegalEntity` label. Left out: guaranteed amounts, collateral and negative pledges, rating scales and outlooks as structures, rating history, cross-default provisions and credit derivatives.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Obligor`, `Guaranty`, `Credit watch` or `Portfolio` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Obligor and its group | `LegalEntity`, `DIRECTLY_CONSOLIDATED_BY` | An entity node with a child-to-parent link, so a default can be walked down the group and a connected group built in both directions |
| Debt instrument | `Security`, `ISSUED_BY` | One node per issue linked to exactly one obligor, where guarantees, ratings, events and holdings meet |
| Credit support | `Guarantee`, `GUARANTEED_BY`, `COVERS` | A link from each guarantor to the specific issue it supports, with a type, so a guarantor's failure reaches the issue and bank or insurer support can be told apart |
| Credit opinion | `Rating`, `RATES`, `ASSIGNED_BY` | A rating per agency on an entity or an issue, with a cross-scale investment-grade flag and a watch status |
| Credit event | `CreditEvent`, `AFFECTS` | A dated event on an obligor or on one issue, typed so defaults can be told from weaker signals |
| Holder | `Fund`, `HOLDS` | A portfolio node with positions carrying market value in one currency |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the FIBO source, licensing, copyright or attribution, or exactly which parts of FIBO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use quantified path patterns, `SHORTEST`, `COLLECT {}` and `COUNT {}` subqueries and the `CALL (x) { … }` scope clause. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$entityId` given for Default blast radius) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Default blast radius, Circular guarantees and Connected-counterparty group return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep variable-length walks bounded: `DIRECTLY_CONSOLIDATED_BY` at four levels below a defaulter and eight above an entity, guarantee cycles at five entities, connected groups at twelve relationships. Guarantee networks loop, so an unbounded walk can run away. Say what a bound leaves out when presenting a result.
- Connected-counterparty groups count only corporate and joint guaranties by default; a bank's letter of credit or an insurer's wrap links every obligor that bank or insurer supports. Present the group as a screen for the user's own large-exposures policy, never as the regulatory group, and say which guarantee types were counted.
- Sums of `marketValue` across funds assume one base currency. Check `Fund.baseCurrency` before adding, and say when currencies are mixed.
- Scope: corporate group structure, beneficial ownership and circular ownership belong to Business Entities: Ownership and Control; issuer-group capital structure, fund look-through and issuer-group concentration to Securities: Reference Data and Look-through Exposure. Point the user there rather than rebuilding those queries. Loans and Mortgages traces default contagion between people who borrow on or guarantee consumer loans; this package covers corporate guarantees, ratings and securities. Credit default swap protection, probability-of-default and loss-given-default modelling and rating-migration matrices are out of scope, and no package in this collection covers them.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
