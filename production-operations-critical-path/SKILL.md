---
name: production-operations-critical-path
description: Connect ISA-95 operations schedules — operations requests, the segment requirements they break into, the process segments those run, and the equipment, people and materials each step needs — as a graph built on B2MML, MESA International's XML implementation of ISA-95 (IEC 62264). For manufacturing operations and MES teams, production planners and plant engineers. Provides a reference ontology, bundled sample data, and Cypher for an operations request's steps, the materials open work needs over a window, resource classes with a single qualified unit or person, equipment where two steps cannot both fit their windows, the critical path of a request through its finish-to-start dependencies, and what an equipment outage holds up downstream, with free alternative units in the same equipment class taken into account.
metadata:
  neo4j-card-title: "Production Operations: Critical Path and Resource Dependency"
  neo4j-card-category: Manufacturing & Supply Chain
  neo4j-card-description: ISA-95 operations schedules, the process segments they run, the equipment, people and materials each segment needs, and how a delay or outage propagates through them.
---

# Production Operations: Critical Path and Resource Dependency

Use this skill for manufacturing operations and MES teams, production planners and plant engineers who need to know which chain of steps decides when an order can finish, what a piece of equipment going out of service holds up and whether the work can move to another unit, which capabilities rest on a single unit or person, and where two steps compete for the same equipment.

Source references:

- <https://github.com/MESAInternational/B2MML-BatchML> — B2MML, MESA International's XML schemas implementing ISA-95; release V0700, tag `V7.00.00`
- <https://www.isa.org/standards-and-publications/isa-standards/isa-95-standard> — ISA-95 (IEC 62264), Enterprise-Control System Integration
- <https://neo4j.com/developer/industry-use-cases/manufacturing/> — Neo4j manufacturing use cases
- <https://neo4j.com/developer/industry-use-cases/manufacturing/production-planning-and-optimization/process-monitoring-and-cpa/> — Neo4j process monitoring and critical path analysis

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. A schedule is a plan: windows and durations are estimates, and the queries assume later resources are free. Treat results as leads for a planner to confirm against the live schedule and the shop floor, not as a schedule or a dispatch decision.

## Source ontology and license

The reference ontology is built on **B2MML** (Business To Manufacturing Markup Language) V0700, MESA International's XML schemas implementing the ISA-95 (IEC 62264) object models, published under MESA International's B2MML licence. Its labels and properties — operations request, segment requirement, process segment, equipment, person, material definition, equipment and personnel classes, and the request state, operations type, equipment level and material use values — come from the B2MML schemas, and `reference` fields in `ONTOLOGY.json` link to the schema definitions at tag `V7.00.00`. No text from the ISA-95 standard documents is used.

The Business To Manufacturing Markup Language (B2MML) is used courtesy of MESA International.

Three things are added that B2MML does not define this way: `DEPENDS_ON` between the segment requirements of one request, `durationMinutes` in place of B2MML's XML Schema duration, and the `kind` that tells equipment classes from personnel classes once both are one `ResourceClass` label. This is a simplification for a demo, not B2MML itself, and it is not endorsed by MESA International or ISA. The credit, the licence, the copyright notices, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a production order is a chain of steps sharing mixers, filling lines and people with every other order, and following those connections answers which chain decides the finish time, what one stopped mixer holds up across orders, and which steps rest on a single qualified unit or person.
- The reference ontology follows ISA-95 as exchanged in B2MML — operations requests, segment requirements, process segments, equipment, people and materials, with equipment and personnel classes saying who can stand in for whom — plus finish-to-start dependencies between steps.
- The bundled sample data is a synthetic schedule for a personal-care liquids plant that deliberately seeds each pattern the queries look for, alongside ordinary work and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Schedule: `(OperationsRequest {requestId, description, operationsType, priority, requestState, startTime, endTime})-[:HAS_SEGMENT_REQUIREMENT]->(SegmentRequirement {segmentRequirementId, earliestStartTime, latestEndTime, durationMinutes, segmentState})-[:RUNS]->(ProcessSegment {processSegmentId, description, operationsType})`. Every request has at least one segment requirement; every segment requirement belongs to one request and runs one process segment.
- Dependencies: `(SegmentRequirement)-[:DEPENDS_ON]->(SegmentRequirement)`, finish-to-start inside one request: the from-requirement cannot start until the to-requirement has finished. They form no loop. Walk them backwards to go downstream towards the end of the request.
- Resources: `(SegmentRequirement)-[:REQUIRES]->(Equipment {equipmentId, description, equipmentLevel})`, `-[:REQUIRES]->(Person {personId, name})` and `-[:REQUIRES {quantity, unitOfMeasure, materialUse}]->(Material {materialId, description})`. An assigned unit or person is held for the requirement's whole window.
- Qualification: `(ProcessSegment)-[:NEEDS]->(ResourceClass {resourceClassId, description, kind})<-[:MEMBER_OF]-(Equipment|Person)`. `kind` is EquipmentClass or PersonnelClass; any member of a class a process segment needs is qualified to run it.
- Open and closed: a segment requirement whose `segmentState` is Completed, Closed, Cancelled or Aborted no longer needs its resources; any other state, or none, still does.
- Units: times are ISO 8601 with a time zone; durations are whole minutes; `priority` is a whole number with 1 the most urgent.
- How it departs from B2MML: equipment classes and personnel classes share the `ResourceClass` label; a requirement's assigned unit, person and material are direct `REQUIRES` relationships rather than nested requirement elements; and step order is `DEPENDS_ON` between the segment requirements of one request, because B2MML's process-segment dependencies are shared by every product that uses the segment and cannot say which request's order they describe. Physical assets, material classes and lots, operations definitions, responses and performance, parameters and hierarchy scope are left out.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Work order`, `Operation` or `Machine` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Order | `OperationsRequest`, `HAS_SEGMENT_REQUIREMENT` | A node per order or job with a due window, linked to the steps it needs |
| Scheduled step | `SegmentRequirement` | A node per step with an earliest start, a latest end and a duration in minutes |
| Precedence | `DEPENDS_ON` | A directed finish-to-start link between steps of one order, with no loops |
| Step definition | `ProcessSegment`, `RUNS` | A shared definition each step is a run of, carrying what any run needs |
| Capability | `ResourceClass`, `NEEDS`, `MEMBER_OF` | A class of interchangeable units or people, linked to the step definitions that need it and the resources that belong to it |
| Assigned resource | `Equipment`, `Person`, `REQUIRES` | The specific unit or person a step is booked on, for the whole of its window |
| Material demand | `Material`, `REQUIRES` with `quantity`, `unitOfMeasure`, `materialUse` | A link from step to material carrying how much, in what unit, and whether it is consumed or produced |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about B2MML or ISA-95 as sources, licensing, copyright or attribution, or exactly which parts of B2MML were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.6 or later (including Aura), Cypher 5: the queries use `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries and bounded variable-length patterns. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$requestId` given for Operations request overview) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Two queries return `p`, the path itself: Critical path of an operations request and Outage propagation from a piece of equipment. Show it as a graph where the client can draw one, alongside the table of names.
- Dependency walks are bounded at 14 steps, which covers any request of up to 15 segment requirements. For larger requests, raise the literal; a bound that is too small drops the end of a chain and understates the critical path.
- The critical path counts durations only. Waiting for a busy unit, a person or a material is not in it, so it is the shortest time the request could take, not a forecast finish. "Reassignable" in the outage query means another unit in the class has no overlapping open work; it does not check the unit's condition, changeover or the people the step needs.
- Resource contention checks pairs: a pair that cannot both fit is a real clash, but three or more requirements can clash while every pair fits.
- Out of scope: tracing material lots and sub-lots through production (genealogy) — no package in this collection covers it; batch control recipes; and deviation investigation and corrective and preventive action (CAPA). Say so rather than extending these queries into them.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
