---
name: engineering-requirements-traceability
description: Trace the engineering digital thread from stakeholder requirements through the system, subsystem and component requirements derived from them to the design elements that satisfy them, the parts that realise those designs, the test cases that validate them and their results, and the change requests that affect them, with requirements, tests and change requests following the OSLC Requirements, Quality and Change Management vocabularies. For systems engineering, PLM and ALM teams, and quality and certification engineers. Provides a reference ontology, bundled sample data, and Cypher for a requirement's trace links, orphan design elements, failing tests no change request covers, open change requests ranked by reach, the parts and tests a requirement change reaches, requirements with no passing test below them, the stakeholder needs a failed test puts at risk, and the stakeholder needs behind a part.
metadata:
  neo4j-card-title: "Engineering Traceability: Requirements to Test and Change"
  neo4j-card-category: Manufacturing & Supply Chain
  neo4j-card-description: The digital thread from stakeholder requirement through system requirement, design element and part to test case, test result and change request.
---

# Engineering Traceability: Requirements to Test and Change

Use this skill for systems engineers, PLM and ALM teams, and quality and certification engineers who need to know what a requirement change reaches, which requirements have no passing evidence below them, which stakeholder needs a failed test or a part change puts at risk, which failures nobody is tracking, and which design work traces to no requirement.

Source references:

- <https://docs.oasis-open-projects.org/oslc-op/rm/v2.1/os/requirements-management-vocab.ttl> — OSLC Requirements Management 2.1 vocabulary
- <https://docs.oasis-open-projects.org/oslc-op/qm/v2.1/os/quality-management-vocab.ttl> — OSLC Quality Management 2.1 vocabulary
- <https://docs.oasis-open-projects.org/oslc-op/cm/v3.0/os/change-mgt-vocab.ttl> — OSLC Change Management 3.0 vocabulary
- <https://docs.oasis-open-projects.org/oslc-op/core/v3.0/os/core-vocab.ttl> — OSLC Core 3.0 vocabulary
- <https://neo4j.com/developer/industry-use-cases/manufacturing/product-design-and-engineering/engineering-traceability/> — Neo4j engineering traceability use case

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Trace links are recorded by engineers, not observed, so a missing link makes a requirement look unaffected or unverified. Treat query results as leads for an engineer to confirm in the requirements, PLM and test tools, not as a verification or certification finding.

## Source ontology and license

Requirements, test cases, test results and change requests, and the links between them, take their terms from the OSLC (Open Services for Lifecycle Collaboration) vocabularies published by OASIS Open: Requirements Management 2.1, Quality Management 2.1, Change Management 3.0 and Core 3.0. Only the vocabulary files are used; they are published under the Apache License 2.0, and `reference` fields in `ONTOLOGY.json` carry the OSLC term IRIs. Everything else is written for this package.

Three things are added that OSLC does not define: the `DesignElement` and `Part` labels and the `REALISED_BY` link between them, which bring the engineering side of the thread into the graph, and a `level` on requirements, a `method` on test cases and a `discipline` on design elements. `Part` is the same label, key and core properties as in **Configurable Bill of Materials**. This is a simplification for a demo, not OSLC itself, and it is not endorsed by OASIS. The attribution, the licence, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a stakeholder need flows down through derived requirements to designs and parts, and evidence flows back up from tests. Following those links answers what a change reaches, where verification is missing, and which needs a failure puts at risk.
- The reference ontology takes requirements, tests, results and change requests from the OSLC vocabularies, and adds design elements and parts.
- The bundled sample data is a synthetic requirement set for a fictional electric delivery van that deliberately seeds each pattern the queries look for, alongside ordinary data and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Requirements: `Requirement {requirementId, title, description, level}`, where `level` is `stakeholder`, `system`, `subsystem` or `component`. `(Requirement)-[:DERIVES_FROM]->(Requirement)` points from a derived requirement up to the one it was derived from; a stakeholder requirement derives from none. A requirement may have several parents.
- Design and parts: `(DesignElement {designElementId, name, discipline})-[:SATISFIES]->(Requirement)`; `(DesignElement)-[:REALISED_BY]->(Part {partId, description, cost, weight})`. A part may realise several design elements.
- Verification: `(TestCase {testCaseId, title, method})-[:VALIDATES]->(Requirement)`; `(TestResult {testResultId, status, executedAt})-[:REPORTS_ON]->(TestCase)`, exactly one per result. A test case passes now if its latest result, by `executedAt`, has `status` `passed`; one with no result has never been run.
- Change: `(ChangeRequest {changeRequestId, title, kind, state, priority})-[:AFFECTS]->(Requirement)`, and `(TestResult)-[:AFFECTED_BY]->(ChangeRequest)` for a defect raised against a result. A change request is open unless `state` is `closed` or `verified`; no state means not yet triaged, which counts as open.
- Direction: walk `DERIVES_FROM` backwards to go down from a requirement to everything it flows down to, and forwards to climb to the stakeholder requirements.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Verifies`, `ECR` or `Architecture element` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Need | `Requirement` with no outgoing `DERIVES_FROM` | A top-level statement of what a customer, user or regulator needs; the end every upward walk stops at |
| Flow-down | `DERIVES_FROM` | A directed, acyclic link from a derived requirement to its parent, so a tree can be walked both ways |
| Design answer | `DesignElement`, `SATISFIES` | A node per piece of design work, linked to the requirements it answers; its absence of links is meaningful |
| Physical or released item | `Part`, `REALISED_BY` | A node per part number, linked to the designs it realises, so a part change reaches requirements |
| Evidence | `TestCase`, `VALIDATES`, `TestResult`, `REPORTS_ON` | Test cases linked to requirements, with dated results so the latest verdict can be read |
| Change | `ChangeRequest`, `AFFECTS`, `AFFECTED_BY` | Change requests with a lifecycle state, linked to the requirements they change or the results they were raised against |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the OSLC source, licensing, copyright or attribution, or exactly which OSLC terms were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura), Cypher 5: the queries use quantified path patterns, the `SHORTEST k` path selector, a scoped `CALL (x) { … }` subquery and `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$requirementId` given for Requirement trace summary) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of identifiers.
- Keep `DERIVES_FROM` walks bounded at six steps. A bound that is too small hides deep requirements and makes them look unaffected or unverified. Routes are by fewest steps; where several are equally short, the one returned is one of them.
- "Verified" here means a latest result of `passed` somewhere in the requirement's tree. It is evidence that a test passed, not that the requirement is met; say so when presenting it to quality or certification engineers.
- Out of scope: configuration options, variants and resolving a buildable bill of materials belong to **Configurable Bill of Materials**; point the user there rather than adding options to these parts. As-built serial genealogy (which serialised units were built from which lots) is not covered: no package in this collection covers it.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
