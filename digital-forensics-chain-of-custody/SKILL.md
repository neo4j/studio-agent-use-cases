---
name: digital-forensics-chain-of-custody
description: Trace digital evidence from seizure to exhibit as a graph built on the CASE cyber-investigation ontology and the Unified Cyber Ontology (UCO) — investigations and their legal authorities, the investigative actions taken on each item, the people and tool versions behind each action, and the custody records and exhibit numbers that document the results. For digital forensics and incident response teams, e-discovery, and law-enforcement cyber units. Provides a reference ontology, bundled sample data, and Cypher for an investigation overview, the custody history of an item, tool-version usage, the provenance route from an exhibit back to the seized item, the exhibits derived from an item, custody gaps (steps with no custody record or no authority in force) and every exhibit a faulty tool version touched, directly or downstream.
metadata:
  neo4j-card-title: "Digital Forensics: Evidence Provenance and Chain of Custody"
  neo4j-card-category: Cybersecurity
  neo4j-card-description: Investigations, the evidence they acquire, the actions and tools that produced and handled it, and the authorisations and custody records that make it admissible.
---

# Digital Forensics: Evidence Provenance and Chain of Custody

Use this skill for digital forensics and incident response teams, e-discovery practitioners and law-enforcement cyber units who need to show how an exhibit was derived from a seized device, whether every step was recorded and authorised, and which exhibits must be re-examined when a tool version turns out to be faulty.

Source references:

- <https://caseontology.org/> — CASE, the Cyber-investigation Analysis Standard Expression, built on the Unified Cyber Ontology (UCO)

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Whether evidence is admissible is decided by a court under its own rules. "Authority in force" here is a check of action times against authorisation windows only; it does not test what an authority covers (which devices, which data) or its conditions. Treat query results as leads for an examiner and counsel to confirm against the case file, not as a legal determination.

## Source ontology and license

The reference ontology adapts **CASE 1.5.0** and **UCO 1.5.0**, both published under the Apache License 2.0. Investigation, Authorization, InvestigativeAction and ProvenanceRecord, with their exhibit numbers, authorisation identifiers and forms, come from CASE; the action's performer, instrument, inputs and results, tools, people, observable objects and hashes come from UCO. `reference` fields in `ONTOLOGY.json` carry each term's CASE or UCO IRI.

The package simplifies the standards for a property graph: each item is one `Evidence` node whose `kind` names its UCO observable class; a hash is a pair of properties rather than a separate object; a person's role in an investigation sits on the `INVOLVES` relationship; and each tool version is its own `Tool` node. `actionType` values are this package's vocabulary. This is a simplification for a demo, not CASE or UCO themselves, and it is not endorsed by either project. The attribution, the licence, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: an exhibit in court is the end of a chain — seizure, hand-overs, imaging, carving, parsing — and each link needs a person, a tool, a record and an authority. Walking that chain answers how an exhibit was produced, where the chain breaks, and what a faulty tool or an unlawful seizure takes down with it.
- The reference ontology adapts the CASE cyber-investigation ontology and UCO, the open standards for exchanging forensic provenance between tools and agencies.
- The bundled sample data is a synthetic set of investigations that deliberately seeds a derived exhibit, an acquisition made after a warrant lapsed, an unrecorded step and a faulty tool version, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Investigations: `(Investigation {investigationId, name, investigationForm, investigationStatus, focus, startTime, endTime})-[:AUTHORIZED_BY]->(Authorization {authorizationId, authorizationIdentifier, authorizationType, startTime, endTime})`. An authorisation with no `endTime` has no fixed end. `(Investigation)-[:INVOLVES {role}]->(Person {personId, name})`, with `role` such as `Investigator`, `Examiner`, `Attorney` or `Subject`.
- Actions: `(Investigation)-[:INCLUDES]->(InvestigativeAction {actionId, actionType, actionStatus, startTime, endTime})`. Each action is `PERFORMED_BY` exactly one `Person`, may have `USED` several `Tool {toolId, name, version, toolType, kind}` nodes (one per released version), `ACTED_ON` its input `Evidence` and `PRODUCED` its output `Evidence`.
- Items: `Evidence {evidenceId, name, kind, serialNumber, hashMethod, hashValue, sizeInBytes}`. `kind` is a UCO observable class name such as `Laptop`, `Image` or `RecoveredObject`. Each item is produced by at most one action; a seizure produces the seized item and acts on nothing.
- Custody records and exhibits: `(InvestigativeAction)-[:RECORDED_IN]->(ProvenanceRecord {provenanceRecordId, exhibitNumber, rootExhibitNumber})-[:DOCUMENTS]->(Evidence)`. One record per action, documenting what it produced, or what it handled when it produced nothing. A record with an `exhibitNumber` is an exhibit; exhibit numbers are unique only within an investigation. An action with no record is a custody gap.
- Direction of derivation: `PRODUCED` backwards then `ACTED_ON` forwards walks an item back towards its seized item; the reverse walks forward to what was derived from it. Hand-overs (`transfer`) and hash checks (`verify`) act on an item but produce nothing, so they sit in its custody history, not on a derivation route.
- Authority in force: an action is covered when one of its own investigation's authorisations has `startTime` at or before the action's `startTime` and an `endTime` at or after it, or none.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`), the `hashValue` pattern and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Case`, `Warrant`, `Custody record` or `Forensic tool` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Process step | `InvestigativeAction` with `ACTED_ON` and `PRODUCED` | A node per step with directed links to its inputs and outputs, so derivation can be walked both ways |
| Item | `Evidence` | A node per device, image, file or report, produced by at most one step |
| Record of a step | `ProvenanceRecord`, `RECORDED_IN`, `DOCUMENTS` | A record linked to its step and to the items it covers, whose absence is meaningful; an exhibit number on records presented in court |
| Case and its legal authority | `Investigation`, `INCLUDES`, `Authorization`, `AUTHORIZED_BY` | A case every step belongs to, holding time windows comparable with step times and scoping exhibit numbers |
| Instrument | `Tool` | One node per version, linked to the steps that used it |
| Accountable person | `Person`, `PERFORMED_BY`, `INVOLVES` | One performer per step, and a role per investigation |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the CASE or UCO sources, licensing, copyright or attribution, or exactly which parts of CASE and UCO were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later (including Aura), Cypher 5: the queries use quantified path patterns, the `SHORTEST k` path selector and `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$investigationId` given for Investigation overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Name an exhibit by investigation and exhibit number together; the same number recurs across investigations.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep derivation walks bounded at ten steps. A bound that is too small makes an exhibit look underived, hides a gap further back, or under-reports a tool's reach. Routes are by fewest actions, not by time.
- Present a custody gap as something to explain, not as proof of inadmissibility: an unrecorded step may be recorded elsewhere, and an authority may have been granted outside the data.
- Out of scope: threat intelligence — adversary groups, techniques and campaigns — belongs to **Threat-Informed Defence: ATT&CK Techniques and Control Coverage**, and attacker reachability through a network belongs to **Attack Path Analysis**. Point the user there rather than extending these queries into either.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
