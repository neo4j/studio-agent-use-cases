---
name: cim-cgmes
description: Model an electricity transmission grid as IEC CIM describes it and CGMES (IEC 61970-600) exchanges it, in Neo4j, for transmission system operators, grid planners and power system engineers. Connects regions, substations, voltage levels, lines, equipment (line segments, transformers, generators, loads, switches, compensators), terminals and buses in the bus-branch view a power flow works on, with the solution on buses and terminals and operational limits on equipment. Provides a reference ontology, sample data from a fictional grid with a solved AC power flow, and Cypher for grid inventory, substation views, shortest and alternative electrical routes, branches whose loss splits the network, what a trip cuts off, supply paths traced along the power flow, line and transformer loading against PATL and TATL limits, voltage limits, generator dispatch, tap changer regulation, outages and abnormal switch states, de-energised buses and power-balance checks.
metadata:
  neo4j-card-title: "Transmission Grid: IEC CIM and CGMES"
  neo4j-card-category: Manufacturing & Supply Chain
  neo4j-card-description: Explore a transmission grid the way CGMES exchanges it, and check line loadings, voltages, outages and switching after a power flow.
---

# Transmission Grid: IEC CIM and CGMES

Use this skill for transmission system operators, grid planners, power system engineers and the software teams that serve them, who hold grid models in IEC CIM or CGMES and want to explore them as a connected network: where equipment is, how it connects through terminals and buses, how loaded it is against its limits after a power flow, and what is out of service or out of its normal state.

Source references:

- <https://github.com/entsoe/application-profiles-library> — ENTSO-E's published CGMES application profiles, whose vocabulary the `reference` fields in `ONTOLOGY.json` point to

Disclaimer: the bundled grid is fictional. Its power flow solution is a genuine AC solution of the network as defined, but every name, rating, set point and result was made up for the demo. Treat query results as leads for an engineer to review against the operator's own tools, never as operational, security or planning decisions.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a grid model is a network, and the questions engineers ask of one — what feeds this substation, which line is overloaded, what does this outage cut off — are walks through it, from region to substation to equipment, terminal and bus. CGMES spreads those answers across several profiles; in a graph they are one traversal.
- The bundled sample data is a fictional transmission area with a solved AC power flow. It deliberately seeds the situations the queries look for — an overloaded line, a low voltage, a blocked tap changer, an outage — alongside a realistic background and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Containment: `(Region {mRID, name, kind})-[:PART_OF]->(Region)`; `(Substation {mRID, name, shortName, latitude, longitude})-[:IN_REGION]->(Region)`; `(Line {mRID, name, eic})-[:IN_REGION]->(Region)`, optional for a line crossing a boundary; `(VoltageLevel {mRID, name, nominalVoltage, lowVoltageLimit, highVoltageLimit})-[:IN_SUBSTATION]->(Substation)`.
- Equipment: `(Equipment {mRID, name, kind, ...})-[:LOCATED_IN]->(VoltageLevel | Substation | Line)` — exactly one container: a voltage level for single-voltage equipment, the substation for a transformer, the line for a line segment. `kind` is the CIM class (`ACLineSegment`, `PowerTransformer`, `SynchronousMachine`, `PowerElectronicsConnection`, `ConformLoad`, `Breaker`, `BusbarSection`, `LinearShuntCompensator`, `ExternalNetworkInjection` and others) and decides which properties apply; most are empty on any one piece. Generators are the equipment with a `generationType`.
- Connectivity: `(Terminal {mRID, sequenceNumber, connected, p, q, ratedU})-[:OF_EQUIPMENT]->(Equipment)` and `(Terminal)-[:CONNECTED_TO]->(Bus {mRID, name, v, angle, island})-[:IN_VOLTAGE_LEVEL]->(VoltageLevel)`. This is the bus-branch view: a bus is a topological node, the terminals joined by closed switches. Both terminals of a closed switch land on the same bus; an open switch can split a voltage level into several buses. Two-ended equipment (line segment, transformer, switch) has two terminals.
- Limits and regulation: `(Limit {mRID, quantity, value, kind, acceptableDuration, direction})-[:LIMITS]->(Equipment)` and `-[:MONITORED_AT]->(Terminal)`; `kind` `patl` is permanent, `tatl` temporary for `acceptableDuration` seconds. `(Equipment)-[:REGULATES_AT]->(Terminal)` links a transformer with a tap changer (`tapStep`, `targetVoltage`) to the terminal whose voltage it regulates.
- Units and signs: voltages in kV phase to phase, power in MW and Mvar, current in A, length in km, impedance in ohms, angles in degrees, durations in seconds. A terminal's `p` and `q` are the solved flow from the bus into the equipment (a generator's terminal is negative). An equipment's `p` and `q` are set points in the load sign convention (a generator's output is `-p`). Bus `v`, `angle` and `island` are empty on a de-energised bus.
- How it relates to CGMES: each node stands for one or more CIM classes, named in its `aliases` (`TopologicalNode` for `Bus`, `OperationalLimit` for `Limit`, `ConductingEquipment` for `Equipment`), and relationship aliases name the CIM associations. A transformer's ends, tap changer and regulating control, a generator's generating unit, the state variables `SvVoltage` and `SvPowerFlow`, and a substation's location are folded into properties of the node they describe. Connectivity nodes (node-breaker detail), line charging, transformer impedances and tap ranges are not part of it.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing. Engineers also say "grid model" or "network model" for the grid data itself.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `TopologicalNode`, `Terminal.ConductingEquipment` or `SvPowerFlow.p` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Electrical node | `Bus` | One node per electrically joined point after switching, carrying the solved voltage; terminals of different equipment converge on it |
| Connection point | `Terminal`, `OF_EQUIPMENT`, `CONNECTED_TO` | A per-end node linking each piece of equipment to its electrical node, carrying the solved flow at that end and whether that end is connected |
| Branch and device | `Equipment` with `kind` | Equipment that can be told apart by class, with an in-service flag; lines and transformers must have two ends to be walked as a network |
| Location hierarchy | `Region`, `Substation`, `VoltageLevel`, `Line` | Containers that place equipment and electrical nodes in a site, voltage and area |
| Rating | `Limit`, `LIMITS`, `MONITORED_AT` | A value and quantity per piece of equipment, tied to the end where it is checked, with permanent and temporary kinds |
| Operating point | `Equipment` set points, `REGULATES_AT` | Generator and load set points with operating range, and each regulator's target and the point it regulates |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit. A graph with no power flow solution supports the inventory, topology, route, N-1 and outage queries but not the loading, voltage, regulation or balance ones.

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes. No bundled query writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later (including Aura), Cypher 5: the route query uses a quantified path pattern with `SHORTEST`, and others use `COUNT {}` and `COLLECT {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of the `@sample` anchor (for example its `$substation`) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Start with the Grid overview by region query, then Voltage levels of a substation, to learn the grid's shape and its names before running anything parameterised.
- Walk the electrical network bus to bus through a terminal, the equipment and its other terminal; never through `IN_SUBSTATION` or `IN_VOLTAGE_LEVEL`, which revisit the same relationship when a path passes through a substation and silently drop routes. Bound every walk.
- Read flows and voltages as one power flow study's results, not as measurements of the grid at a moment. Loading and voltage checks only mean something on a solved, energised bus; skip buses with no `v`.
- Mind the sign conventions: terminal flows are into the equipment, equipment set points use the load convention, so generation is negative in both.
- The single-circuit, branches-whose-loss and trip queries are topological N-1 checks: they say what loses its connection, not whether the remaining network stays within its limits, which needs a contingency power flow. Supply paths follow the direction of the solved flow; never present them as how much of a generator's output reaches a load.
- Several network queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
