---
name: structured-finance-look-through
description: Trace securitisations (RMBS, ABS, CLO, CDO and CDO-squared deals) from tranche through deal and pool to the underlying loans and the properties securing them, through CDO layers, as a graph built from the pool-backed securities part of the Securities (SEC) domain of the EDM Council's Financial Industry Business Ontology (FIBO). For structured-finance desks, ABS and CLO investors, securitisation risk and reporting teams, and trustees. Provides a reference ontology, bundled sample data, and Cypher for a deal's capital structure, loans pledged to more than one live pool, tranche look-through to collateral, funds exposed to troubled loans in one region through the tranches and CDOs they hold, and servicer concentration beneath a fund's holdings.
metadata:
  neo4j-card-title: "Structured Finance: Pool and Tranche Look-through"
  neo4j-card-category: Investment Banking
  neo4j-card-description: Built on the EDM Council's FIBO Securities ontology, trace RMBS, ABS, CLO and CDO deals from tranche through pool to underlying loan and collateral, and see the regional, servicer and double-pledging risks that sit layers below a holding.
---

# Structured Finance: Pool and Tranche Look-through

Use this skill for structured-finance desks, ABS and CLO investors, securitisation risk and reporting teams, trustees, and developers building on their data, who need to know what a tranche is really backed by once CDO layers are followed down to the loans, which portfolios a regional or servicer problem reaches, and whether the same loan backs two deals at once.

Source references:

- <https://github.com/edmcouncil/fibo/tree/master/SEC> — FIBO Securities (SEC) domain, EDM Council
- <https://spec.edmcouncil.org/fibo/ontology/SEC/MetadataSEC/SECDomain> — the FIBO SEC domain in the FIBO viewer
- <https://edmcouncil.org/frameworks/industry-models/fibo/> — about FIBO
- <https://esma.europa.eu/esmas-activities/markets-and-infrastructure/securitisation> — ESMA on securitisation

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. It is not investment advice, a credit rating, a regulatory compliance determination, or a loss estimate. Treat query results as leads for an analyst, trustee or risk team to review against deal documents and servicer reports.

## Source ontology and license

The reference ontology is adapted from the pool-backed securities part of the Securities (SEC) domain of the **Financial Industry Business Ontology (FIBO)**, the open-source, governed ontology of financial concepts developed by the **EDM Council** (Enterprise Data Management Council) with industry subject-matter experts and published under the MIT License. Its concepts and definitions — debt pool and pool constituent, pool-backed security and tranche, attachment and detachment points, mortgage-backed and asset-backed securities, collateralised debt obligation and CDO squared, CDO portfolio manager, debt offering, loan, loan servicer and loan secured by real estate — come from FIBO, and `reference` fields in `ONTOLOGY.json` link to the FIBO concepts they draw on. FIBO's mortgage-backed securities and CDO modules are Provisional at the source revision used; the others are Release.

Be precise about the relationship: this is a simplification of FIBO for a graph demo, not FIBO itself, and it is not endorsed by the EDM Council. Credit FIBO as the source when explaining the reference ontology. The attribution, the copyright notices of the FIBO files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a tranche is a claim on a pool, and in a CDO that pool holds other deals' tranches, so the loans really backing a holding can sit two or three layers down. Regional delinquency, a dominant servicer or a loan pledged twice only shows up once those connections are followed.
- The reference ontology is built from a real-world, governed source: the pool-backed securities part of the EDM Council's Financial Industry Business Ontology (FIBO). It keeps FIBO's concepts and definitions, simplified for a demo: tranches are securities, pools record when each loan or tranche joined and left, and servicer, originator, trustee and manager are relationships to one organisation label.
- The bundled sample data is a synthetic market of RMBS, auto ABS, CLO and CDO deals with their pools, loans and fund holders, that deliberately seeds each pattern the queries look for, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Deals and tranches: `(Security {securityId, name, securityType, currency, couponRate, faceAmountOutstanding, attachmentPoint, detachmentPoint})-[:TRANCHE_OF {priority}]->(Deal {dealId, name, dealType, closingDate})`. `priority` 1 is the most senior; attachment and detachment points are percentages of the deal's collateral at closing.
- Collateral: `(Deal)-[:BACKED_BY]->(Pool {poolId, name, poolType})`, one pool per loan group, and `(Pool)-[:CONTAINS {inclusionDate, removalDate}]->(Loan)` or `->(Security)` for a CDO's pool holding other deals' tranches. A constituent with no `removalDate` is live; removed ones stay for history and must be filtered out.
- Loans: `Loan {loanId, principalAmount, currentBalance, balanceAsOfDate, status}`, `(Loan)-[:SECURED_BY]->(Property {propertyId, city, state})` for mortgage loans only, `(Loan)-[:SERVICED_BY]->(LegalEntity)` and `(Loan)-[:ORIGINATED_BY]->(LegalEntity)`.
- Parties: `LegalEntity {entityId, name, lei}` with `(Deal)-[:MANAGED_BY]->(LegalEntity)` for a managed CLO or CDO and `(LegalEntity)-[:TRUSTEE_OF]->(Deal)`.
- Holders: `(Fund {fundId, name, fundType, baseCurrency, reportingDate})-[:HOLDS {weightPct, marketValue}]->(Security)`.
- Look-through walks tranche → deal → pool, then repeats pool → tranche → deal → pool through CDO layers. CDO chains are acyclic in practice; the queries still bound them at four layers.
- Conventions: `couponRate`, `attachmentPoint`, `detachmentPoint` and `weightPct` are percentages; balances and face amounts are in whole currency units. Every date is a `ZONED DATETIME` at midnight UTC — compare with `datetime(...)` and wrap in `date()` for display.
- How it departs from FIBO: FIBO's deal, pool and security class hierarchies become `dealType`, `poolType` and `securityType` using FIBO's labels; FIBO's pool-constituent class becomes the dated `CONTAINS` relationship; issuer, servicer, originator, trustee and manager roles are relationships to one `LegalEntity` label. Left out: payment waterfalls, prepayment and loss modelling, tranche ratings, synthetic CDOs and credit default swaps, and loan origination detail.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Tranche`, `Collateral pool` or `Securitisation` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Tranche | `Security`, `TRANCHE_OF` | One node per note class, linked to its deal with a seniority rank and loss boundaries |
| Transaction | `Deal` | One node per securitisation that its tranches and pools meet on |
| Collateral pool over time | `Pool`, `BACKED_BY`, `CONTAINS` | A pool node whose membership links carry inclusion and removal dates, so live collateral can be told from history |
| CDO layer | `CONTAINS` from `Pool` to `Security` | A link from a pool to another deal's tranche, so look-through can repeat |
| Underlying exposure | `Loan`, `Property` | Loan-level balance and status, with the location of any property securing it |
| Party in a role | `LegalEntity`, `SERVICED_BY`, `ORIGINATED_BY`, `MANAGED_BY`, `TRUSTEE_OF` | One organisation node per party, with the role on the relationship |
| Holder | `Fund`, `HOLDS` | A portfolio node with weighted holdings of tranches |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the FIBO source, licensing, copyright or attribution, or exactly which parts of FIBO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use quantified path patterns, `COLLECT {}` and `COUNT {}` subqueries and the `CALL (x) { … }` scope clause. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the deal given for Capital structure of a deal) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Always filter `CONTAINS` on `removalDate IS NULL`, inside the quantified pattern for walks through CDO layers. Counting removed constituents overstates collateral and invents exposures through tranches a CDO has already sold.
- Keep look-through bounded at four CDO layers. A route shows where collateral sits, not how much of its losses reach a tranche: that depends on the waterfall, which is out of scope. Do not present attachment points or counts of troubled loans as loss estimates.
- Present a double pledge, a servicer concentration or a regional exposure as an item to check against the deal documents and servicer reports. Data lags, substitutions and repurchases in progress have innocent explanations.
- Scope fences: fund-of-funds look-through, issuer-group exposure and identifier resolution belong to the "Securities: Reference Data and Look-through Exposure" package; borrower, lien, appraisal, delinquency and early-default analysis of individual loans belongs to the "Loans and Mortgages" package. Synthetic CDOs and credit-default-swap exposure are out of scope here. Point to those packages rather than rebuilding their queries.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this traces or surfaces
Tuning options
Validation approach
```
