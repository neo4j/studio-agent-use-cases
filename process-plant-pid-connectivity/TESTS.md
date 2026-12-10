# Process Plants: P&ID Flow and Isolation — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). The graph queries use the `SHORTEST` path selector and quantified path patterns; no APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twelve CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list at least the eight node keys at the end of `QUERIES.cypher`. The reference ontology also flags `PlantBreakdown.kind`, `Equipment.tagName`, `Equipment.kind`, `Nozzle.subTagName`, `PipingComponent.kind`, `PipingSegment.lineNumber`, `InstrumentFunction.functionNumber`, `InstrumentFunction.kind` and `InstrumentLoop.loopNumber` as required; note whether Import creates existence constraints for them.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `PlantBreakdown` | 7 |
| `Drawing` | 12 |
| `Equipment` | 121 |
| `Nozzle` | 519 |
| `PipingSegment` | 709 |
| `PipingComponent` | 2,037 |
| `InstrumentLoop` | 129 |
| `InstrumentFunction` | 476 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `PART_OF` (`PlantBreakdown` → `PlantBreakdown`) | 6 | `plant_breakdown.csv` |
| `LOCATED_IN` (`Equipment` → `PlantBreakdown`) | 121 | `equipment.csv` |
| `LOCATED_IN` (`InstrumentLoop` → `PlantBreakdown`) | 129 | `instrument_loops.csv` |
| `COVERS` (`Drawing` → `PlantBreakdown`) | 12 | `drawings.csv` |
| `SHOWN_ON` (`Equipment` → `Drawing`) | 121 | `equipment.csv` |
| `SHOWN_ON` (`PipingSegment` → `Drawing`) | 709 | `piping_segments.csv` |
| `HAS_NOZZLE` | 519 | `nozzles.csv` |
| `IN_SEGMENT` | 2,037 | `piping_components.csv` |
| `FLOWS_TO` (`Nozzle` → `PipingComponent`) | 276 | `flows_nozzle_to_component.csv` |
| `FLOWS_TO` (`PipingComponent` → `PipingComponent`) | 1,847 | `flows_component_to_component.csv` (1,789) and `offpage_continuations.csv` (58) |
| `FLOWS_TO` (`PipingComponent` → `Nozzle`) | 140 | `flows_component_to_nozzle.csv` |
| `IN_LOOP` | 476 | `instrument_functions.csv` |
| `MEASURES_WITH` | 41 | `instrument_functions.csv` |
| `LOCATED_ON` (`InstrumentFunction` → `Nozzle`) | 64 | `instrument_functions.csv` |
| `LOCATED_ON` (`InstrumentFunction` → `PipingSegment`) | 52 | `instrument_functions.csv` |
| `OPERATES` | 46 | `instrument_functions.csv` |

No CSV repeats an endpoint pair, so every row becomes one relationship. The two `FLOWS_TO` mappings between piping components share a type and endpoint labels, so the graph holds their sum.

- **Plant breakdown:** one enterprise, site and process plant, and four plant sections: U100 Feed and storage, U200 Reaction, U300 Fractionation and U400 Utilities and flare. Each section has three drawings, `PID-U100-001` to `PID-U400-003`.
- **Equipment:** 14 DEXPI classes: 62 centrifugal pumps (spared pairs, tagged A and B), 29 pressure vessels, 11 tubular heat exchangers, 5 tanks, 3 liquid filters, 2 reciprocating pumps, 2 air coolers, and one each of static mixer, gravitational separator, process column, plate exchanger, wet cooling tower, filter and flare. Every item is shown on exactly one drawing.
- **Nozzles:** 416 process, 66 instrument and 37 access nozzles. Every process nozzle has at most one piping connection.
- **Piping:** 265 line numbers split into 709 segments (703 single-flow; 6 dual-flow: five tank vents and the S2 balance line); fluid codes P, DR, W, FL, CI, CWR, CWS, LS, SC, BFW, PG, N and VT; piping classes A1A, A3A, B1A and D1A. 21 component classes, led by 500 gate valves, 389 tees, 219 blind flanges and 205 ball valves. 1,102 components carry a component number; fittings and connectors do not.
- **Off-page connectors:** 86 flow-out and 85 flow-in. 58 pairs are joined by a continuation; 53 connectors name a battery-limit sheet outside the model (`PID-OSBL-…`) and have no continuation; the remaining 2 are the broken pair in S6.
- **Instrumentation:** 129 loops and 476 functions: 207 indication and alarm functions, 129 signal-generating, 66 control, 46 actuating and 28 safety functions; 273 in the central control room and 203 in the field. Every loop has at least one function.

### How the data was generated

A seeded, deterministic script (`generate.py`, kept outside the package; seed `20261213`) builds a small hydrotreating-style plant from templates and then adds each seeded pattern by hand. Tags follow ISA-style function letters and a `<size>-<fluid>-<number>-<class>` line-numbering convention; all tags, numbers and names are synthetic.

**Background**

- **Templates.** Each equipment item is drawn with realistic nozzles and the piping a P&ID shows around it: block valves at every process nozzle, drains with a ball valve and blind flange, vents, pressure gauges on a tee with a needle root valve, sample points, spades, strainers, check valves on pump discharges, reducers at pump nozzles, safety valves on vessels piped to the flare header, and temperature points on sensorwells.
- **Main process.** Tank farm and transfer pumps, feed surge drum V-1201 with charge pumps P-1201A/B and guard filters F-1301A/B (U100); feed/effluent exchanger E-2101, preheater E-2102, reactor R-2201 and effluent separation (U200); stabiliser column, reboiler, overhead and rundown (U300).
- **Nineteen generic trains** (a vessel with a spared pump pair, often a cooler, and their loops) spread over all twelve drawings, so every sheet carries unrelated piping and loops. Two of them run across sheets (U100-001 to U100-003, and U200-003 to U400-002), and most end at a battery-limit connector.
- **Utilities.** A cooling-water supply and return network with chained return tees on PID-U400-001, steam and condensate on PID-U400-002, a nitrogen header, and a flare header that collects every safety-valve line through a chain of tees into knockout drum V-4302 and flare FL-4301.
- **Loops.** Level loops on vessels and tanks (transmitter, indication or control, alarms, a high-high switch on drums, and a level valve on some), pressure indication on lines, flow loops with a flow element and control valve, and temperature loops on sensorwells. 83 of the 129 loops operate no valve.

**Seeded signals**

| Id | Pattern | Items |
| -- | ------- | ----- |
| S1 | Suction with a strainer and a bypass | V-1201 N2 → gate GA-12006 → tee; one branch through gate GA-12007, strainer STR-1201 and gate GA-12008, the other through bypass globe valve GL-12002; the branches rejoin and split again to P-1201A (gate GA-12009, reducer, N1) and P-1201B (gate GA-12010). All on line 150-P-1203-A1A, PID-U100-002. Two routes from V-1201 to P-1201A, of 7 and 9 components. |
| S2 | Isolation with an unisolated branch | P-1201A: suction gate GA-12009, discharge reducer → tee → check valve CK-12001 → gate GA-12011, casing drain ball valve BA-12004. The minimum-flow line leaves the discharge tee before the check valve and runs through restriction orifice RO-1201 and check valve CK-12002 into V-1201 N5 with no block valve; a balance line from N3 runs through sight glass SG-1201 into V-1201 N6 with no valve at all. Near miss: P-1201B is the same pump with its minimum-flow line branching after check valve CK-12003 and closed by gate GA-12013, so every branch is isolated. |
| S3 | A line across three drawings | Line 80-P-1124-A1A leaves PID-U100-001 at connector 06, enters PID-U100-002 at 05, leaves at 06, enters PID-U100-003 at 06 and ends at V-1301 N1, 17 components from the first connector. |
| S4 | Two parallel sources across a sheet edge | E-2101 N1 is fed from guard filters F-1301A and F-1301B (outlet gates GA-13003 and GA-13004, common gate GA-13005) through connector pair PID-U100-003 → PID-U200-001 on line 100-P-1303-A1A; E-2101 N3 is fed from reactor R-2201 N2 across PID-U200-002 → PID-U200-001 on line 150-P-2203-B1A. Near misses: E-2102 is downstream of E-2101, and the charge pumps P-1201A/B feed the filters, one item further upstream. |
| S5 | Control loops with different layouts | Loop 1202 (FT-1202, FIC-1202, FV-1202): flow element FE-1202 4 connections upstream of control valve FV-1202 on 100-P-1204-A1A. Loop 2105: FE-2105 downstream of FV-2105 on steam line 100-LS-2102-D1A. Loop 3302: sensorwell TW-3302 on product rundown line 100-P-3301-A1A, temperature valve TV-3302 on cooling-water return header 300-CWR-4120-A3A, so no flow path joins them. Loop 1201: level on V-1201 L1 and L2, valve LV-1201 on the drum's inlet line 100-P-1111-A1A. |
| S6 | Broken off-page continuation | Nitrogen line 50-N-4205-A1A leaves PID-U400-002 at connector 13 naming PID-U300-003 connector 30; the connector on PID-U300-003 is 03, which names PID-U400-002 connector 13. The digits are transposed, so the two connectors are not joined. |

**Deliberate noise.** Every drawing has off-page connectors to battery-limit sheets that legitimately have no continuation (53 in all), so a query that flags every unjoined connector is not a clean detector. Tank vents run through a flame arrestor and breather valve to atmosphere with no isolating valve, and the flare knockout drum reaches the flare through a spade only: both are realistic unisolated branches that are not seeded faults. Most loops (83) are indication-only and operate no valve; 24 measurement and valve pairs have no flow path between them because the valve is on another line or beyond an equipment item.

## Drawing register by plant section

- **Parameters:** none
- **Invariant:** one row per drawing, twelve in all, three for each plant section; every drawing shows at least one equipment item, several lines and at least one off-page connector.
- **Expected:** 12 rows, ordered U100 to U400. Equipment / lines / off-page connectors per drawing: PID-U100-001 15 / 35 / 13; PID-U100-002 9 / 25 / 11; PID-U100-003 9 / 19 / 8; PID-U200-001 5 / 15 / 10; PID-U200-002 11 / 29 / 14; PID-U200-003 13 / 28 / 12; PID-U300-001 12 / 31 / 15; PID-U300-002 8 / 19 / 10; PID-U300-003 12 / 28 / 11; PID-U400-001 10 / 20 / 16; PID-U400-002 10 / 29 / 17; PID-U400-003 7 / 44 / 34. Equipment sums to 121 and connectors to 171. Revisions are generated and carry no meaning.

## Nozzle schedule for an equipment item

- **Parameters:** `$tagName = 'V-1201'`
- **Invariant:** one row per nozzle of V-1201; the instrument nozzles carry the level functions of loop 1201 and are not piped; N2 is the outlet on suction line 150-P-1203-A1A; N5 and N6 are inlets from the S2 minimum-flow and balance lines.
- **Expected:** 10 rows. L1 InstrumentNozzle DN 50, not piped, [LT-1201]; L2 InstrumentNozzle DN 50, not piped, [LSHH-1201]; M1 AccessNozzle DN 600, not piped; N1 inlet 100-P-1111-A1A, GA-12003 GateValve; N2 outlet 150-P-1203-A1A, GA-12006 GateValve; N3 outlet 80-FL-1201-A1A, GA-12004 GateValve; N4 outlet 25-DR-1202-A1A, BA-12003 BallValve; N5 inlet 50-P-1205-A1A, CK-12002 CheckValve; N6 inlet 25-PG-1206-A1A, SG-1201 SightGlass; N7 inlet 50-P-1208-A1A, GA-12013 GateValve.
- **Sensitivity:** an unknown tag returns no row. `$tagName = 'P-1201A'` returns 4 rows; N1 and N2 show `PipeReducer` as the next item, a fitting with no component number.

## Line summary by drawing

- **Parameters:** `$lineNumber = '80-P-1124-A1A'`
- **Invariant:** the S3 line appears on PID-U100-001, PID-U100-002 and PID-U100-003, and its off-page connectors pair up across consecutive rows (out 06 to in 05, out 06 to in 06).
- **Expected:** 3 rows. PID-U100-001: 8 segments, sizes DN 15, DN 25, DN 80, class A1A, 14 valves including control valve FV-1109, connectors [out 06 / PID-U100-002 05], instruments PT-1108, FV-1109, FT-1109. PID-U100-002: 3 segments, 4 valves (BA-12013, GA-12028, GA-12029, NE-12001), connectors [in 05 / PID-U100-001 06, out 06 / PID-U100-003 06], instruments [PT-1205]. PID-U100-003: 5 segments, 8 valves, connectors [in 06 / PID-U100-002 06], instruments PT-1304 and PT-1303. The smaller sizes are drain, vent and gauge branches that carry the line number.
- **Sensitivity:** the instruments list comes from a `UNION` subquery, so its order is not fixed. `$lineNumber = '50-N-4205-A1A'` returns the two halves of the S6 line, with connectors that do not name each other (out 13 / PID-U300-003 30 against in 03 / PID-U400-002 13).

## Instrument loops in a plant section

- **Parameters:** `$sectionCode = 'U100'`
- **Invariant:** every loop located in U100, and no loop from another section; loop 1201 measures at V-1201 L1 and L2 and operates LV-1201; loop 1202 measures with FE-1202 and operates FV-1202.
- **Expected:** 29 rows: loops 1101 to 1113, 1201 to 1209 and 1301 to 1307, in that order. The first rows are 1101 (LAH, LAL, LI, LT-1101 at TK-1101 L1, operates nothing), 1102 (TK-1102 L1), 1103 (PT-1103 on 100-P-1107-A1A S1), 1104 (V-1101 L1 and L2, LV-1104 GlobeValve), 1106 (TW-1106 Sensorwell, TV-1106 ButterflyValve) and 1109 (FE-1109, FV-1109 GlobeValve).
- **Sensitivity:** the other sections return U200 36, U300 37 and U400 27 rows; an unknown code returns none. Passing a plant code such as `P1` returns none, because loops are matched on their own structure item only.

## Off-page connectors that do not join up

- **Parameters:** none
- **Invariant:** exactly the two ends of the S6 nitrogen line; no battery-limit connector (`PID-OSBL-…`) and no joined connector.
- **Expected:** 2 rows. PID-U300-003 connector 03, in, 50-N-4205-A1A, names PID-U400-002 13, "connector 13 on PID-U400-002 names PID-U300-003 connector 30". PID-U400-002 connector 13, out, 50-N-4205-A1A, names PID-U300-003 30, "no connector 30 on PID-U300-003".
- **Sensitivity:** making the drawing match optional would add the 53 battery-limit connectors, which is why the query requires the named drawing to exist in the model.

## Flow path between two equipment items

- **Parameters:** `$fromTag = 'V-1201'`, `$toTag = 'P-1201A'`
- **Invariant:** exactly the two S1 routes, both from V-1201 N2 to P-1201A N1 on line 150-P-1203-A1A and drawing PID-U100-002, both through GA-12006 and GA-12009; the shorter through bypass GL-12002, the longer through strainer STR-1201 between GA-12007 and GA-12008.
- **Expected:** 2 rows. 7 components: V-1201, N2, GA-12006, PipeTee, GL-12002, PipeTee, PipeTee, GA-12009, PipeReducer, N1, P-1201A; valves GA-12006, GL-12002, GA-12009. 9 components: V-1201, N2, GA-12006, PipeTee, GA-12007, STR-1201, GA-12008, PipeTee, PipeTee, GA-12009, PipeReducer, N1, P-1201A; valves GA-12006, GA-12007, GA-12008, GA-12009.
- **Sensitivity:** `SHORTEST 1` would return only the bypass route. The reverse pair (`$fromTag = 'P-1201A'`, `$toTag = 'V-1201'`) returns 2 rows: N3 → N6 through SG-1201 (1 component) and N2 → N5 through RO-1201 and CK-12002 (4 components, lines 100-P-1204-A1A and 50-P-1205-A1A). The near miss `$fromTag = 'V-1201'`, `$toTag = 'F-1301A'` returns no row, because the route passes through pump P-1201A and walks stop at equipment.

## Where a line continues across drawings

- **Parameters:** `$lineNumber = '80-P-1124-A1A'`, `$drawingNumber = 'PID-U100-001'`
- **Invariant:** one route, from PID-U100-001 connector 06 across two connector pairs to V-1301 N1, meeting drawings PID-U100-001, PID-U100-002 and PID-U100-003 in that order and staying on line 80-P-1124-A1A.
- **Expected:** 1 row: leavesAt PID-U100-001 connector 06, named PID-U100-002 connector 05, reaches V-1301 N1, 17 components. Node sequence: FlowOut 06, FlowIn 05, GA-12028, PipeTee, PipeTee, GA-12029, FlowOut 06, FlowIn 06, GA-13015, PipeTee, PipeTee, GA-13016, GA-13017, PipeFlangeSpade, PipeTee, PipeTee, GA-13018, N1.
- **Sensitivity:** `$lineNumber = '100-P-1204-A1A'`, `$drawingNumber = 'PID-U100-002'` returns 2 rows, one per guard filter (F-1301A N1 and F-1301B N1, 6 components each). The S6 near miss (`$lineNumber = '50-N-4205-A1A'`, `$drawingNumber = 'PID-U400-002'`) returns 1 row reading "no continuation recorded".

## Upstream sources of an equipment item

- **Parameters:** `$tagName = 'E-2101'`, `$maxComponents = 30`
- **Invariant:** exactly the three S4 sources: F-1301A and F-1301B into N1 across the PID-U100-003 → PID-U200-001 connector pair, and R-2201 into N3; never E-2102 (downstream), the charge pumps P-1201A/B or V-1201 (behind the filters).
- **Expected:** 3 rows. F-1301A LiquidFilter N2 → N1, 8 components, line 100-P-1303-A1A, drawings PID-U100-003, PID-U200-001, valves GA-13003, GA-13005, GA-21001. F-1301B the same through GA-13004. R-2201 PressureVessel N2 → N3, 6 components, line 150-P-2203-B1A, drawings PID-U200-002, PID-U200-001, valves GA-22004, GA-21014 (the route passes sensorwell TW-2201).
- **Sensitivity:** `$maxComponents = 7` keeps only R-2201; 5 or less returns nothing. The starting value of 30 is a generic bound, not tuned to the seed; `$tagName = 'E-2102'` shows a 16-component source (its steam supply from a battery limit) that a bound below 16 would drop. `$tagName = 'TK-1101'` returns 1 battery-limit row ("outside the model: PID-OSBL-101", connector 01, 4 components); `$tagName = 'V-1201'` returns 4 rows (F-1101 into N1, P-1201A into N5 and N6, P-1201B into N7).

## Control loop reach

- **Parameters:** `$loopNumber = '1202'`
- **Invariant:** for loop 1202 the measuring point (FE-1202, via FT-1202) is upstream of the operated valve FV-1202 on the same flow path, a few connections apart on one segment.
- **Expected:** 1 row: functions FAL-1202, FIC-1202, FT-1202, FV-1202; measuredBy FT-1202 at FE-1202 FlowMeasuringElement; operatedBy FV-1202, valve FV-1202 GlobeValve; "measured upstream of the valve"; 4 piping connections; segmentsBetween [100-P-1204-A1A S1]; attachments 2 paths.
- **Sensitivity:** `$loopNumber = '2105'` reads "measured downstream of the valve" (4 connections, 100-LS-2102-D1A S1); `'3302'` reads "no flow path between them" (TW-3302 on product, TV-3302 on cooling-water return); `'1201'` returns 2 rows, LT-1201 and LSHH-1201, each "valve on a line into the measured equipment" (5 connections); `'1101'` reads "no operated valve in the loop". Over all 129 loops the positions are: no operated valve 102, no flow path 24, upstream 20, downstream 4 (2105, 2309, 3116, 3310), valve into the measured equipment 4 (loops 1201 and 2203, two rows each), and measured on the segment that holds the valve 3 (2304, 3204, 4212).

## Isolation boundary of an equipment item

- **Parameters:** `$tagName = 'P-1201A'`, `$isolatingKinds = ['GateValve', 'BallValve', 'GlobeValve', 'PlugValve', 'ButterflyValve', 'NeedleValve']`
- **Invariant:** the S2 boundary: three isolating valves (suction gate, discharge gate beyond the check valve, casing drain valve) and two branches reported not isolated, into V-1201 N5 past check valve CK-12002 and into V-1201 N6 through the sight glass. A check valve is never a boundary.
- **Expected:** 5 rows. N1 GA-12009 GateValve (N1, PipeReducer, GA-12009), 1 between. N2 GA-12011 GateValve (N2, PipeReducer, PipeTee, CK-12001, GA-12011), 3 between, passing CK-12001. N4 BA-12004 BallValve, 0 between. N2 not isolated: reaches equipment, V-1201 N5 (N2, PipeReducer, PipeTee, RO-1201, CK-12002, N5), 4 between, passing CK-12002. N3 not isolated: reaches equipment, V-1201 N6 (N3, SG-1201, N6), 1 between.
- **Sensitivity:** the near miss `$tagName = 'P-1201B'` returns 4 rows, all isolating valves: GA-12010, GA-12012 and GA-12013 (the minimum-flow gate, past CK-12003 and RO-1202) and BA-12005. `$tagName = 'V-1201'` returns 8 rows: six isolating valves, including GA-12011 on P-1201A's discharge reached back through the minimum-flow line, and the same two unisolated branches from the drum's side. Over all 121 items the query reports 439 isolating valves, 6 branches that reach other equipment (the S2 pair from both ends, and V-4302 N2 to FL-4301 N1 through a spade) and 5 open ends (tank vents ending at a breather valve). Adding `'CheckValve'` to `$isolatingKinds` would wrongly close the S2 minimum-flow branch at CK-12002; the default list is the manual block valve classes, not tuned to the seed.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Nozzle.properties.nominalDiameter`: the encoding "DN" plus millimetres is a choice; DEXPI carries nominal diameter as a value with a unit and representation, and NPS (inches) plants would differ.
- TODO(review): inferred description — `nodes.PipingComponent.properties.nominalDiameter`: same DN encoding, and "normally that of the segment it sits in" is an assumption for reducers and branch fittings.
- TODO(review): inferred description — `nodes.PipingSegment.properties.nominalDiameter`: same DN encoding.
- TODO(review): inferred description — `nodes.PipingSegment.properties.lineNumber`: the format (size, fluid code, sequence number, piping class) is a common convention, not a DEXPI rule.
- TODO(review): inferred description — `nodes.PipingSegment.properties.fluidCode`: the codes are project-specific; the examples (P, CWS, N) are illustrations, not a list.
- TODO(review): inferred description — `nodes.PipingSegment.properties.pipingClassCode`: piping class as a pipe specification setting materials and rating is the usual reading; confirm it matches DEXPI's PipingClassCode usage in the user's tools.
- TODO(review): inferred description — `nodes.InstrumentFunction.properties.functionNumber`: the ISA-style "letters-loop number" tag (FIC-3314) is assumed; DEXPI's own examples use other numbering styles.
- TODO(review): inferred description — `nodes.InstrumentLoop.properties.loopNumber`: a bare number unique within the plant is assumed.
- TODO(review): inferred description — `nodes.InstrumentFunction.properties.category` and `nodes.InstrumentFunction.properties.functions`: ISA-style letters; DEXPI sets no value list.
- TODO(review): inferred description — `nodes.PipingComponent.properties.componentNumber`: assumed unique within the plant, and empty for fittings and connectors.
- TODO(review): inferred description — `relationships.drawingCovers`, `relationships.equipmentShownOn` and `relationships.segmentShownOn`: the counts of exactly one, and showing each equipment item on one main sheet, are choices; an item drawn on several sheets would need the count relaxed.
- TODO(review): inferred description — `relationships.functionInLoop`: signal-generating and actuating functions are attached to the loop directly, flattening DEXPI's composition under the instrument bubble.
- TODO(review): inferred description — the property aliases (Equipment tag, Tag number, Nozzle mark, Nominal size, Line designation, Pipe spec, Piping specification, Instrument tag) are common engineering usage, not taken from a source.
- TODO(review): the default `$isolatingKinds` list in "Isolation boundary of an equipment item" counts needle, plug and butterfly valves as isolating and treats any valve an instrument function operates as non-isolating; confirm with an operations or isolation-procedure owner.
- TODO(review): the starting bounds (60 connections for flow paths and upstream walks, 80 for line continuation, 40 for loop reach and isolation, `$maxComponents = 30`) are generic; confirm them against the size of a real P&ID set.
- TODO(review): `domain_reviewer` is unassigned in the manifest entry.
