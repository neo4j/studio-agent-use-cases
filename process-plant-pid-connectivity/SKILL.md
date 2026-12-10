---
name: process-plant-pid-connectivity
description: Read piping and instrumentation diagrams (P&IDs) of a process plant as one connected network, aligned with the DEXPI 2.0.1 information model, for process and piping engineers, operations and maintenance planners, and asset information managers at owner-operators and EPC contractors. Provides a reference ontology of process equipment, nozzles, piping components, piping segments, drawings, instrument functions, instrumentation loops and the plant breakdown, bundled sample data, and Cypher for drawing registers, nozzle schedules, line summaries, instrument indexes, off-page connectors that do not join up, flow paths and bypasses between two items, following a line across drawings, upstream sources of an item, where a control loop measures relative to its valve, and the isolation boundary of an item with the branches that a check valve alone does not isolate.
metadata:
  neo4j-card-title: "Process Plants: P&ID Flow and Isolation"
  neo4j-card-category: Manufacturing & Supply Chain
  neo4j-card-description: Built on the DEXPI P&ID standard, follow the piping from nozzle through valves and fittings to the next vessel, across drawings, to find flow paths, feeding sources, control loop layouts and the valves that isolate an item.
---

# Process Plants: P&ID Flow and Isolation

Use this skill for process and piping engineers, operations and maintenance planners, and asset information managers at owner-operators and EPC contractors, who need to answer questions that run along the piping on a set of P&IDs: how fluid gets from one item to another, where a line goes once it leaves the sheet, what feeds an item, what a control loop measures and acts on, and which valves isolate an item for maintenance.

Source references:

- <https://dexpi.org/> — DEXPI, the data exchange standard for P&IDs and its 2.0.1 specification
- <https://neo4j.com/developer/industry-use-cases/manufacturing/> — Neo4j manufacturing use cases

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Query results are engineering leads for a qualified engineer to review against the current drawings, never an isolation certificate, permit-to-work input, or design verification. Do not present design choices or starting bounds as proven guidance.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a P&ID is a network drawn on paper. Tracing a line from a nozzle through valves, tees and strainers, off the edge of one sheet and onto the next, is a path walk; done in a graph it finds bypasses, feeding sources, isolation valves and the branch that only a check valve guards.
- The reference ontology follows DEXPI 2.0.1, the open P&ID exchange standard, simplified for a demo: equipment and nozzles, piping components and segments, drawings, instrument functions and loops.
- The sample data is a synthetic plant drawing set that deliberately seeds the patterns the queries look for, alongside ordinary piping, utilities and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Equipment: `Equipment {equipmentId, tagName, kind, description}` is **process equipment** (vessels, tanks, columns, pumps, exchangers, filters), with `kind` a DEXPI equipment class. It is not electrical equipment: for electrical network topology use the "Transmission Grid: IEC CIM and CGMES" package, whose `Equipment` label means something else. `(Equipment)-[:HAS_NOZZLE]->(Nozzle {nozzleId, subTagName, kind, nominalDiameter})`.
- Piping: `PipingComponent {componentId, kind, componentNumber, nominalDiameter, connectorNumber, toDrawing, toConnector}` holds valves, fittings, in-line elements and off-page connectors; `(PipingComponent)-[:IN_SEGMENT]->(PipingSegment {segmentId, segmentNumber, lineNumber, fluidCode, nominalDiameter, pipingClassCode, flowDirection})`. A line is the set of segments sharing a `lineNumber`; there is no line node.
- Connectivity: `FLOWS_TO` in the drawn flow direction, `Nozzle → PipingComponent`, `PipingComponent → PipingComponent` and `PipingComponent → Nozzle`; a flow-out off-page connector also `FLOWS_TO` the flow-in connector that continues the line on another drawing. Flow through equipment is not modelled: every walk starts and stops at nozzles.
- Drawings and breakdown: `(Equipment|PipingSegment)-[:SHOWN_ON]->(Drawing {drawingNumber, drawingName, revisionNumber})`, `(Drawing)-[:COVERS]->(PlantBreakdown {breakdownId, kind, code, name})`, `(Equipment|InstrumentLoop)-[:LOCATED_IN]->(PlantBreakdown)`, `(PlantBreakdown)-[:PART_OF]->(PlantBreakdown)`.
- Instrumentation: `(InstrumentFunction {functionId, functionNumber, kind, category, functions, location})-[:IN_LOOP]->(InstrumentLoop {loopId, loopNumber})`; a signal-generating function `MEASURES_WITH` an in-line `PipingComponent` or is `LOCATED_ON` a `Nozzle` or `PipingSegment`; an actuating function `OPERATES` a valve.
- How it departs from DEXPI: DEXPI joins piping items through the piping nodes on each item; here each connection is one `FLOWS_TO` between the items themselves. Off-page connectors are folded into `PipingComponent.kind`, and their continuation is a `FLOWS_TO` this reference ontology adds where DEXPI records only a connector reference. The piping network system becomes `lineNumber` on each segment. Signal-generating and actuating functions join the loop directly rather than through their instrument bubble. Left out: graphics and drawing geometry, design and operating conditions, 3D model and stress data.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Line designation` or `Pipe spec` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Connection point on an item | `Nozzle`, owned by `Equipment` | One node per connection point, one hop from its item, so walks can start and stop at an item's boundary |
| Piping item | `PipingComponent` | One node per valve, fitting, element or connector, with a class the queries can test: block valves, check valves, off-page connectors |
| Piping connection | `FLOWS_TO` | A directed edge per physical connection, in flow direction, joined across sheet edges, so a walk can follow the fluid |
| Line and sheet | `PipingSegment`, `Drawing` | The line number and drawing of every piping item, so a route can be read back as lines and sheets |
| Instrument loop | `InstrumentFunction`, `InstrumentLoop` | Links from each function to where it measures and to the valve it moves |
| Plant structure | `PlantBreakdown` | A section code that drawings and loops are assigned to |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the DEXPI source, licensing or attribution, or exactly which parts of DEXPI were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later and Cypher 5, for the `SHORTEST` path selector, quantified path patterns and `COUNT {}` / `COLLECT {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$tagName` given for Nozzle schedule for an equipment item) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Every variable-length walk carries a literal bound, because Cypher cannot take one from a parameter. A route longer than the bound is missed, not shortened: when a walk finds nothing, raise the bound before concluding there is no route. Never remove a bound.
- Walks follow piping only and stop at the first equipment nozzle. Two items joined only through a third (a drum to a filter through a pump) have no route; trace each leg.
- Identify items by the numbers printed on the P&ID (`tagName`, `lineNumber`, `loopNumber`, `drawingNumber`); ask for one, or take it from an earlier result, rather than guessing.
- Before tracing lines across sheets on a new drawing set, run Off-page connectors that do not join up: a broken connector reference stops every walk at the sheet edge.
- The isolation query is a first cut from the drawings: it ignores valve condition, double block and bleed, spades and blinds used for positive isolation, and treats any valve an instrument function operates as non-isolating. Never add `CheckValve` to the isolating classes. Present every "not isolated" branch as a point for an engineer to resolve.
- On a dual-flow segment (`flowDirection` `DualFlowPipingNetworkSegment`) the `FLOWS_TO` direction is the drawn one only; say so when a route or source depends on it.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
