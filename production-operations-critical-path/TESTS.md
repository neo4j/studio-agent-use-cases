# Production Operations: Critical Path and Resource Dependency — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.6+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all fourteen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the seven node keys at the end of `QUERIES.cypher`. The reference ontology also flags `SegmentRequirement.earliestStartTime`, `latestEndTime` and `durationMinutes` as required; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only), and every figure below was derived from the CSVs by an independent script (`expected.py`) that does not use Cypher.

## Sample-data profile

A synthetic personal-care liquids plant (lotions, creams, gels, shampoos, balms) over five weeks, from 2026-02-23 to 2026-03-27. The data is a snapshot taken at **2026-03-10T06:00:00Z** ("now"): segment requirements that finished before it are Completed, the ones under way are Running, and later ones are Ready (every prerequisite Completed) or Waiting. Requests released from 2026-03-24 are Forecast.

### Counts

| Label | Nodes |
| ----- | ----- |
| `OperationsRequest` | 200 (Production 119, Maintenance 31, Inventory 26, Quality 24; Completed 92, Released 82, Forecast 17, Running 5, Cancelled 2, Held 2) |
| `SegmentRequirement` | 1,560 (Completed 673, Waiting 599, Ready 133, Forecast 108, Held 23, Cancelled 20, Running 4) |
| `ProcessSegment` | 60 (Production 35, Maintenance 10, Quality 8, Inventory 7); PS-REWORK is run by no request |
| `Equipment` | 150 (Unit 42, WorkUnit 41, StorageUnit 30, EquipmentModule 14, WorkCell 12, ProductionLine 11) |
| `Person` | 120 |
| `Material` | 300 (raw materials RM- 130, packaging PK- 90, bulks IM- 40, finished goods FG- 35, cleaning agents CL- 5) |
| `ResourceClass` | 42 (EquipmentClass 33, PersonnelClass 9) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `HAS_SEGMENT_REQUIREMENT` (OperationsRequest → SegmentRequirement) | 1,560 | `segment_requirements.csv` |
| `RUNS` (SegmentRequirement → ProcessSegment) | 1,560 | `segment_requirements.csv` |
| `DEPENDS_ON` (SegmentRequirement → SegmentRequirement) | 1,458 | `segment_dependencies.csv` |
| `REQUIRES` (SegmentRequirement → Equipment) | 1,369 | `equipment_requirements.csv` |
| `REQUIRES` (SegmentRequirement → Person) | 1,667 | `personnel_requirements.csv` |
| `REQUIRES` (SegmentRequirement → Material) | 1,735 | `material_requirements.csv` (Consumed 1,400, Produced 238, Consumable 57, Destructive Sample 21, Inventoried 12, Retained Sample 7; kg 1,034, ea 644, L 57) |
| `NEEDS` (ProcessSegment → ResourceClass) | 109 | `process_segment_needs.csv` |
| `MEMBER_OF` (Equipment → ResourceClass) | 161 | `equipment_class_members.csv` |
| `MEMBER_OF` (Person → ResourceClass) | 129 | `personnel_class_members.csv` |

Against the entry's data scale (requests 200, segment requirements 1,500, process segments 60, equipment 150, people 120, materials 300), only segment requirements differ, at 1,560. Requests have 1 to 14 segment requirements; the longest dependency chain has 12 segment requirements (11 steps), and no request has more than 6 chains, so the 14-step bound in the queries is never reached. Every segment requirement's window lies inside its request's window and is at least as long as its duration.

### How the data was generated

Each request follows a routing: a small directed acyclic graph of process segments (nine production families, a critical-path routing, five maintenance, three quality and three inventory routings). A list scheduler places each step at the earliest time its prerequisites have finished and a qualified unit is free, so no unit is ever double-booked except where a seed does it on purpose. A step's window runs from its scheduled start to its scheduled end plus a buffer of 30 to 180 minutes. People are assigned from the process segment's personnel class, least loaded first. Materials follow a formula per product: dispensing consumes raw materials, blending produces a bulk, filling consumes the bulk and packaging, palletising produces the finished good, cleaning uses a cleaning agent.

**Seeded patterns.** Seeds are placed first and reserve their units; the background is scheduled around them.

- **S1, critical path with two parallel branches.** OR-1116 (Body wash 750 mL bottle, Released, priority 2) runs from 2026-03-12T06:00Z to 20:00Z, a window of 840 minutes. Two dispensing branches feed the 5000 L blend: major dispense (40) → aqueous phase (90) → dissolve thickener (75) is 205 minutes; minor dispense (25) → oil phase (110) is 135 minutes. After homogenising (60) a quality test (90) and a line clean (45) run in parallel before filling (180), case-packing (60) and palletising (30). The four chains are 745, 700, 675 and 630 minutes; the critical chain is major dispense → aqueous → dissolve → blend → homogenise → test → fill → case → pallet, and the request has 95 minutes of slack. Near miss: the oil branch reaches the blend 70 minutes before the aqueous branch does.
- **S2, outage of the high-shear mixer MX-201.** MX-201 is the only member of EC-HSM (high-shear emulsifying) and also a member of EC-MIX-2000 (with MX-202 to MX-205) and EC-MIXER. The background never uses MX-201 between 2026-03-09T12:00Z and 2026-03-11T18:00Z and never uses it for 2000 L blending. Five seeded requests use it:
  - OR-1096 (Body lotion 400 mL bottle, priority 1, Running): OR-1096-050 high-shear emulsify, Running, window 2026-03-10T04:30Z–08:00Z.
  - OR-1101 (Face cream 50 mL tube, priority 2, Released): OR-1101-050 high-shear emulsify, Waiting, 13:00Z–16:30Z on 10 March.
  - OR-1102 (Aloe gel 200 mL jar, priority 3, Released): OR-1102-040 blend in 2000 L mixer, Waiting, 19:00Z–22:00Z on 10 March — the near miss, since MX-202 to MX-205 can run it.
  - OR-1094 (Almond body balm 100 mL jar, Running): OR-1094-040 high-shear emulsify, window 01:00Z–06:30Z on 10 March, Completed — overlaps the outage window but is closed.
  - OR-1118 (Tinted day cream 50 mL tube): OR-1118-050 high-shear emulsify on 12 March, outside a one-day outage.
- **S3, single-qualified resources.** EC-HSM has one member (MX-201), EC-TLINE one (TL-341, the only tube line), EC-PALLET one (PZ-391, the only palletiser), and PC-ALLERGEN one person (EMP-10005, a dispensing operator also certified for allergens). Near miss: EC-PILOT has one member (MX-299) but no process segment needs it. Eleven needed classes have exactly two members.
- **S4, contention on bottle line BL-303.** OR-1104-080 (Liquid hand soap, window 2026-03-11T08:00Z–13:00Z) and OR-1105-100 (Conditioner, 09:00Z–14:00Z) each need 240 minutes on BL-303: either order ends the second one at 16:00Z or 17:00Z, after its latest end. Near misses: OR-1107-080 (Bubble bath, 10:00Z–15:00Z on BL-303) belongs to a Cancelled request; OR-1110-080 (Shampoo, 2026-03-12T08:00Z–12:00Z) and OR-1114-080 (Shower gel, 12:00Z–16:00Z) on BL-304 touch at 12:00Z but do not overlap.

**Background.** 189 requests released at random 15-minute marks over the five weeks: 108 production (nine families), 31 maintenance (mixer, bottle-line, palletiser and homogeniser preventive maintenance, analyser calibration), 24 quality (stability pulls, environmental monitoring, retained samples) and 26 inventory (raw-material receipt, cycle counts, dispatch staging). Two future production requests are Held and one is Cancelled. Five process operators are cross-trained on filling and three warehouse operators on dispensing, so personnel classes overlap.

**Background noise.** Windows overlap on shared units all the time: in the week from now, 18 pieces of equipment have 57 overlapping pairs of open segment requirements, every one of them sequenceable except the S4 pair, because the scheduler never double-books. MX-201 carries 41 background high-shear requirements across the five weeks, all outside the one-day outage window. PZ-391 and EC-PALLET have the most open work of any single-member class, because every production routing ends on the palletiser.

## Operations request overview

**Parameters:** `$requestId = 'OR-1116'`

**Invariant:** returns one row per segment requirement of the request and nothing else: the twelve S1 steps, in order of earliestStartTime, with waitsFor matching the S1 routing.

**Expected:** 12 rows. Request: Body wash 750 mL bottle: 3,456 units; Production; priority 2; Released; 2026-03-12T06:00:00Z to 2026-03-12T20:00:00Z.

| segmentRequirementId | Process segment | Earliest start | Latest end | Minutes | State | Waits for | Equipment |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OR-1116-010 | Dispense major raw materials | 06:00 | 07:10 | 40 | Ready | — | DS-101 |
| OR-1116-040 | Dispense minor ingredients | 06:00 | 06:55 | 25 | Ready | — | DB-111 |
| OR-1116-050 | Prepare oil phase | 06:25 | 08:45 | 110 | Waiting | OR-1116-040 | JV-151 |
| OR-1116-020 | Prepare aqueous phase | 06:40 | 08:40 | 90 | Waiting | OR-1116-010 | JV-142 |
| OR-1116-030 | Dissolve thickener | 08:10 | 09:55 | 75 | Waiting | OR-1116-020 | JV-142 |
| OR-1116-060 | Blend in 5000 L mixer | 09:25 | 11:55 | 120 | Waiting | OR-1116-030, OR-1116-050 | MX-211 |
| OR-1116-070 | Homogenise | 11:25 | 12:55 | 60 | Waiting | OR-1116-060 | HG-222 |
| OR-1116-080 | In-process laboratory testing | 12:25 | 14:25 | 90 | Waiting | OR-1116-070 | LA-702 |
| OR-1116-090 | Clean filling line in place | 12:25 | 13:40 | 45 | Waiting | OR-1116-070 | CIP-611 |
| OR-1116-100 | Fill, cap and label bottles | 13:55 | 17:25 | 180 | Waiting | OR-1116-080, OR-1116-090 | BL-301 |
| OR-1116-110 | Case-pack | 16:55 | 18:25 | 60 | Waiting | OR-1116-100 | CK-382 |
| OR-1116-120 | Palletise and stretch-wrap | 17:55 | 18:55 | 30 | Waiting | OR-1116-110 | PZ-391 |

All times are on 2026-03-12, UTC. Each step requires one person except filling, which requires two (Gus Arndt, Olu Keane).

**Sensitivity:** an unknown `$requestId` returns no rows. A one-step request (a cycle count) returns one row with an empty waitsFor.

## Material requirements in a time window

**Parameters:** `$windowStart = '2026-03-10T06:00:00Z'`, `$windowEnd = '2026-03-17T06:00:00Z'`, `$materialUse = 'Consumed'`, `$limit = 10`

**Invariant:** every row sums only open segment requirements whose earliestStartTime falls in the window and whose material use is Consumed; packaging used by every production routing (stretch film, pallets) ranks above formula ingredients.

**Expected:** 10 rows, 142 materials qualify before the limit:

| materialId | Material | Unit | Total | Segment requirements | Requests | First needed |
| --- | --- | --- | --- | --- | --- | --- |
| PK-2072 | Stretch film | kg | 31.85 | 33 | 33 | 2026-03-10T07:20:00Z |
| PK-2071 | Plastic pallet, 1200 x 1000 | ea | 46.0 | 20 | 20 | 2026-03-10T07:20:00Z |
| PK-2070 | Wooden pallet, 1200 x 1000 | ea | 45.0 | 13 | 13 | 2026-03-10T13:40:00Z |
| PK-2022 | Bottle 500 mL, HDPE | ea | 46980.0 | 7 | 7 | 2026-03-10T21:20:00Z |
| PK-2023 | Pump dispenser for 500 mL bottle | ea | 46980.0 | 7 | 7 | 2026-03-10T21:20:00Z |
| PK-2060 | Shipper carton, size A | ea | 16912.0 | 7 | 7 | 2026-03-10T12:50:00Z |
| RM-1018 | Shea butter | kg | 3094.0 | 7 | 7 | 2026-03-10T09:50:00Z |
| RM-1019 | Cocoa butter | kg | 7833.0 | 7 | 7 | 2026-03-10T09:50:00Z |
| RM-1047 | Lanolin | kg | 2520.0 | 7 | 7 | 2026-03-10T08:50:00Z |
| RM-1049 | Ethylhexyl methoxycinnamate | kg | 2694.0 | 7 | 7 | 2026-03-10T09:50:00Z |

Rows 4 to 10 tie at 7 requests and are ordered by materialId.

**Sensitivity:** `$materialUse = 'Produced'` returns the bulks and finished goods the week's production makes. RM-1026, RM-1031 and RM-1036 (6 requests each) are next after the limit. With `$limit = 1000`, returns 142 rows.

## Single-qualified resources

**Parameters:** `$maxMembers = 1`

**Invariant:** returns the four S3 single-member classes that a process segment needs — EC-PALLET, EC-HSM, EC-TLINE and PC-ALLERGEN — and not EC-PILOT, which no process segment needs.

**Expected:** 4 rows, by open requirements:

| resourceClassId | Kind | Members | Process segments | Open requirements |
| --- | --- | --- | --- | --- |
| EC-PALLET | EquipmentClass | PZ-391 | PS-PALLET, PS-PM-PALLET | 72 |
| EC-HSM | EquipmentClass | MX-201 | PS-HSE | 24 |
| EC-TLINE | EquipmentClass | TL-341 | PS-FILL-TUBE | 12 |
| PC-ALLERGEN | PersonnelClass | EMP-10005 | PS-DISP-ALG | 3 |

**Sensitivity:** `$maxMembers = 2` returns 15 rows: the four above, then PC-QA (EMP-10091, EMP-10092; 47 open), EC-DEAER (22), EC-HOMOG (15), EC-JLINE (11), EC-BUNDLE, EC-PAST and EC-SLEEVE (9 each), EC-MILL (8), EC-DFILL and EC-PLINE (6 each), EC-DISP-CONT (3). `$maxMembers = 0` returns no rows: every needed class has a member.

## Resource contention on equipment

**Parameters:** `$horizonStart = '2026-03-10T06:00:00Z'`, `$horizonEnd = '2026-03-17T06:00:00Z'`, `$limit = 10`

**Invariant:** BL-303 ranks first with exactly one unsequenceable pair, the S4 pair OR-1104-080 / OR-1105-100; no other piece of equipment has an unsequenceable pair; the cancelled OR-1107-080 is in no pair, and BL-304's touching pair OR-1110-080 / OR-1114-080 is not counted as overlapping.

**Expected:** 10 rows (18 pieces of equipment have an overlapping pair, 57 pairs in all):

| equipmentId | Equipment | Overlapping pairs | Unsequenceable |
| --- | --- | --- | --- |
| BL-303 | Bottle filling line, unit 3 | 1 | 1 (OR-1104-080 / OR-1105-100) |
| DS-101 | Dispensing station, unit 1 | 11 | 0 |
| PZ-391 | Palletiser and stretch wrapper | 11 | 0 |
| LA-701 | Laboratory analyser, unit 1 | 9 | 0 |
| DA-251 | De-aerator, unit 1 | 4 | 0 |
| DB-111 | Minor-ingredient dispensing booth, unit 1 | 4 | 0 |
| JV-141 | Jacketed vessel 1000 L, unit 1 | 3 | 0 |
| MB-721 | Microbiology incubator, unit 1 | 3 | 0 |
| FK-801 | Forklift truck, unit 1 | 2 | 0 |
| CIP-611 | CIP skid, unit 1 | 1 | 0 |

**Sensitivity:** CK-381, DS-102, JV-142 and MX-211 (1 pair each) follow after the limit. Ties are broken by equipmentId. If closed states were not filtered, OR-1107-080 would add two more unsequenceable pairs on BL-303. With `$limit = 1000`, returns 18 rows whose overlappingPairs sum to 57.

## Critical path of an operations request

**Parameters:** `$requestId = 'OR-1116'`, `$limit = 3`

**Invariant:** rank 1 is the S1 critical chain, major dispense → aqueous phase → dissolve thickener → blend → homogenise → laboratory testing → fill → case-pack → palletise, at 745 minutes; every chain starts at OR-1116-010 or OR-1116-040 and ends at OR-1116-120; requestSlackMinutes is the 840-minute window less the critical chain.

**Expected:** 3 rows, requestWindowMinutes 840 and requestSlackMinutes 95 on each:

| Rank | chainMinutes | minutesBelowCritical | Segment requirements |
| --- | --- | --- | --- |
| 1 | 745 | 0 | OR-1116-010 → 020 → 030 → 060 → 070 → 080 → 100 → 110 → 120 |
| 2 | 700 | 45 | OR-1116-010 → 020 → 030 → 060 → 070 → 090 → 100 → 110 → 120 |
| 3 | 675 | 70 | OR-1116-040 → 050 → 060 → 070 → 080 → 100 → 110 → 120 |

Each p runs from the first segment requirement to the last along DEPENDS_ON (reversed), 8 or 7 steps. The four chains have distinct lengths, so the order is fixed.

**Sensitivity:** `$limit = 4` adds rank 4, 630 minutes (OR-1116-040 → 050 → 060 → 070 → 090 → 100 → 110 → 120), and no more. On a single-step request the one chain is a zero-length path.

## Outage propagation from a piece of equipment

**Parameters:** `$equipmentId = 'MX-201'`, `$outageStart = '2026-03-10T06:00:00Z'`, `$outageEnd = '2026-03-11T06:00:00Z'`

**Invariant:** returns exactly the three open S2 requirements overlapping the outage — OR-1096-050 and OR-1101-050 `delayed` (high-shear emulsifying, which only MX-201 can do) and OR-1102-040 `reassignable` (2000 L blending, with free mixers in EC-MIX-2000). OR-1094-040 (Completed, window overlapping the outage) and OR-1118-050 (12 March) are not returned.

**Expected:** 3 rows:

| Impact | Request | Priority | segmentRequirementId | Window | State | Free alternatives | Downstream | minutesToFinish | startBy | slack |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| delayed | OR-1096 Body lotion 400 mL bottle | 1 | OR-1096-050 | 03-10 04:30–08:00 | Running | — | 9 | 625 | 2026-03-10T08:35:00Z | PT4H5M (245 min) |
| delayed | OR-1101 Face cream 50 mL tube | 2 | OR-1101-050 | 03-10 13:00–16:30 | Waiting | — | 7 | 705 | 2026-03-10T17:15:00Z | PT4H15M (255 min) |
| reassignable | OR-1102 Aloe gel 200 mL jar | 3 | OR-1102-040 | 03-10 19:00–22:00 | Waiting | MX-202, MX-203, MX-204, MX-205 | 5 | 470 | 2026-03-11T05:10:00Z | PT10H10M (610 min) |

Each p runs MX-201 → the hit segment requirement → the longest chain to the request's last step → the request, and each longest chain is unique: OR-1096-050 → 060 → 070 → 080 → 110 → 120 → 130 → 140 (emulsify, cool, sample, test, fill, case, pallet, release); OR-1101-050 → 060 → 070 → 080 → 100 → 110 → 120 (emulsify, homogenise, cool, test, fill tubes, case, pallet); OR-1102-040 → 050 → 060 → 070 → 080 → 090 (blend, de-aerate, test, fill jars, case, pallet).

**Sensitivity:** `$outageEnd = '2026-03-13T06:00:00Z'` returns 6 rows: five delayed — OR-1096-050, OR-1101-050, OR-1095-050 (Baby lotion, 11 March 18:00–23:30, Ready), OR-1118-050 and OR-1112-040 (Almond lip balm, priority 4) — then OR-1102-040 reassignable.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.OperationsRequest.properties.priority`: whole numbers with 1 the most urgent. B2MML's priority is numeric but does not fix the direction; confirm against the scheduling system.
- TODO(review): inferred description — `nodes.OperationsRequest.properties.requestState`: the gloss that Forecast is planned work not yet released to the plant is this package's reading of the B2MML value name.
- TODO(review): inferred description — `nodes.SegmentRequirement.properties.segmentState`: treating Completed, Closed, Cancelled and Aborted as no longer needing resources, and every other state (or none) as still needing them, is a stipulation every resource query relies on.
- TODO(review): inferred description — `nodes.SegmentRequirement.properties.durationMinutes`: whole minutes of working time excluding waits, replacing B2MML's XML Schema duration; confirm that planned durations in MES exports exclude queue and setup time, or say which.
- TODO(review): inferred description — `nodes.SegmentRequirement.properties.segmentRequirementId`: unique across all requests, where B2MML only needs it unique within its request; a user's IDs may need the request ID prefixed.
- TODO(review): inferred description — `relationships.dependsOn`: finish-to-start semantics, scope inside one request, and acyclicity are this package's stipulation; B2MML's process-segment dependency codes (such as start-to-start) are not modelled.
- TODO(review): inferred description — `relationships.requiresMaterial.properties.quantity`: the quantity is for the requirement as a whole, not per unit produced.
- TODO(review): inferred description — `relationships.requiresEquipment` and `relationships.requiresPerson`: the expectation that an assigned unit or person is a member of a class the process segment needs.
- TODO(review): inferred description — `nodes.Equipment.properties.equipmentLevel`: the grouping of level values (top of hierarchy, units work is scheduled on, modules below) is this package's reading.
- TODO(review): inferred description — `nodes.ResourceClass` and `nodes.ResourceClass.properties.kind`: equipment and personnel classes merged under one label, told apart by `kind` (EquipmentClass, PersonnelClass); the node's `reference` points at B2MML's equipment class only.
- TODO(review): inferred description — aliases not taken from B2MML: `nodes.OperationsRequest.aliases` (Production order, Work order, Job), `nodes.SegmentRequirement.aliases` (Operation, Work order operation), `nodes.ProcessSegment.aliases` (Process step), `nodes.Equipment.aliases` (Machine), `nodes.Person.aliases` (Operator, Employee), `nodes.Material.aliases` (Item), `nodes.ResourceClass.aliases` (Qualification) and `relationships.dependsOn.aliases` (Precedence constraint). Check that each is a term MES and planning users would recognise.
- TODO(review): licence — the B2MML licence (`LICENSE` at tag `V7.00.00`) and every schema header used grant permission to "use, copy, modify, or redistribute" with the credit statement, but also carry the line "All Rights Reserved". Confirm that this reads as a BSD-style copyright line under the permission grant, not a restriction, before merging.
- TODO(review): the 14-step bound on dependency walks assumes requests of at most 15 segment requirements; a plant whose orders have more steps needs the literal raised in Critical path of an operations request and Outage propagation from a piece of equipment.
- TODO(review): every query was run on Relate only. Run them once on Aura after a sample import, in particular the datetime and duration arithmetic in Resource contention on equipment, Critical path of an operations request and Outage propagation from a piece of equipment.
