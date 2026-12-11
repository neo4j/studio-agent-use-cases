# Digital Forensics: Evidence Provenance and Chain of Custody — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twelve CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the seven node keys at the end of `QUERIES.cypher`. The reference ontology flags no other property as required.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only), and every figure below was derived from the CSVs by an independent script (`expected.py`) and observed in a Relate test-mode run. Every person, investigation name, warrant number, serial number, hash value and tool name is synthetic.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Investigation` | 20 (form: case 15, incident 4, suspicious-activity 1; status: closed 11, open 9) |
| `Authorization` | 40 (search warrant 15, court order 15, consent 5, management authorisation 4, production order 1; 4 with no end time) |
| `Person` | 60 |
| `Tool` | 25 versions of 11 products (kind: Tool 10, AnalyticTool 15) |
| `InvestigativeAction` | 1,578 (seize 129, transfer 448, acquire 141, verify 129, carve 68, parse 614, analyse 49; actionStatus Success 1,573, Fail 5 — all five failed acquisitions) |
| `Evidence` | 2,023 (129 seized items: StorageMedium 40, SmartPhone 28, Laptop 24, Tablet 15, Computer 12, MobilePhone 6, Server 4; 136 images; 476 RecoveredObject; 1,233 parsed artefacts; 49 reports as PDFFile) |
| `ProvenanceRecord` | 1,576 (499 with an exhibit number) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `AUTHORIZED_BY` (Investigation → Authorization) | 40 | `authorizations.csv` |
| `INVOLVES` (Investigation → Person) | 116 (Examiner 50, Investigator 28, Subject 26, Attorney 12) | `investigation_people.csv` |
| `INCLUDES` (Investigation → InvestigativeAction) | 1,578 | `actions.csv` |
| `PERFORMED_BY` (InvestigativeAction → Person) | 1,578 | `actions.csv` |
| `USED` (InvestigativeAction → Tool) | 1,001 | `action_tools.csv` (seizures and transfers use no tool) |
| `ACTED_ON` (InvestigativeAction → Evidence) | 1,527 | `action_inputs.csv` |
| `PRODUCED` (InvestigativeAction → Evidence) | 2,023 | `action_outputs.csv` (every item has exactly one producer) |
| `RECORDED_IN` (InvestigativeAction → ProvenanceRecord) | 1,576 | `provenance_records.csv` (2 actions have no record) |
| `DOCUMENTS` (ProvenanceRecord → Evidence) | 2,596 | `provenance_items.csv` |

Identifiers: investigations `INV-0001` to `INV-0020`, authorisations `AUTH-001` to `AUTH-040`, people `P-0001` to `P-0060`, tool versions `TL-001` to `TL-025`, actions `ACT-00001` to `ACT-01578`, items `EV-00001` to `EV-02023`, records `PR-00001` to `PR-01576`. Hash methods: SHA256 1,887, MD5 7 (images taken before April 2025), none on the 129 seized devices. Exhibit numbering: a seized item is `n`, its image `n-1` (a re-image `n-2`), a parsed artefact presented as an exhibit `n-1-k`, a report `R<k>`; `rootExhibitNumber` is `n`, and is empty on the seized item's own record and on the 37 reports built from more than one seized item (the other 12 reports carry their one root). The 499 exhibit records document 689 items. Every exhibit number is unique within its investigation. The deepest derivation route is 5 actions (seize, acquire, carve, parse, analyse).

The entry's data scale asked for about 1,500 actions and 2,000 items; the generator stops at the device count that reaches them, giving 1,578 and 2,023.

### How the data was generated

A seeded core in five investigations carries every pattern the queries look for; a procedural background fills all twenty investigations to scale.

**Seeded patterns.**

- **S1, an exhibit derived through imaging, carving and parsing (INV-0003, Operation Copperleaf).** Laptop EV-00195 (Silver 14-inch laptop, exhibit `1`) is seized by ACT-00149, imaged by ACT-00157 (Kerfline Imager 3.2.0) into EV-00197 (exhibit `1-1`), carved by ACT-00159 (Gravelpit Carver 2.3.2) into six recovered files EV-00198 to EV-00203 (no exhibit), and recovered file EV-00199 is parsed by ACT-00160 (Corbelstone SQLite Reader 3.3) into chat messages EV-00204, exhibit `1-1-1`. Near miss: browser history EV-00205 (exhibit `1-1-2`) is parsed straight from the image, with no carve. Smartphone EV-00196 (exhibit `2`) is extracted into EV-00207 (exhibit `2-1`), and SMS messages EV-00208 are parsed from it. Report EV-00210 (exhibit `R1`, ACT-00167) is built from the chat, the browser history and the SMS messages, so it has three routes back to two seized items.
- **S2, an acquisition after the warrant expired (INV-0007, Operation Ferncastle).** Search warrant AUTH-013 (SW/2025/03895) runs to 2025-07-19T23:59:59Z; court order AUTH-014 (CO-2025-4927) starts 2025-07-23T00:00:00Z. Smartphone EV-00634 (exhibit `1`) is extracted by ACT-00498 at 2025-07-20T10:05:00Z, inside neither window, into EV-00636 (exhibit `1-1`); chat messages EV-00637 and EV-00638 (exhibit `1-1-1`) are parsed from that image, and report EV-00647 (exhibit `R1`) uses one of them. Near miss: laptop EV-00635 (exhibit `2`) is imaged by ACT-00502 at 2025-07-19T15:10:00Z, the warrant's last day, so its image (exhibit `2-1`) and browser history (exhibit `2-1-1`) are covered.
- **S2b, an unrecorded carve (INV-0011, Operation Wrenhollow).** Laptop EV-01117 (exhibit `4`) is imaged into EV-01119 (exhibit `4-1`); carve ACT-00857 (2025-10-13T09:00:00Z) has no provenance record, and chat EV-01125 (exhibit `4-1-1`) is parsed from one of its five outputs. Near miss: USB drive EV-01118 is imaged into EV-01126 and carved by ACT-00861, also unrecorded, but nothing parsed from its outputs is an exhibit, so no exhibit is tainted.
- **NMb, an acquisition after the warrant ended but inside a court order (INV-0012).** Laptop EV-01165 is imaged at 2025-12-14T11:20:00Z, five days after the warrant ended (2025-12-09T23:59:59Z) and inside the court order that began 2025-12-04; its image (exhibit `1-1`) and browser history (exhibit `1-1-1`) are covered.
- **S3, a faulty tool version.** Gravelpit Carver 2.4.0 (TL-012) is used by exactly three carves and by nothing else: in INV-0005 (Operation Tidewater) on item EV-00431 (exhibit `2`), giving eight recovered files with no exhibit, one parsed into chat EV-00441 (exhibit `2-1-1`) that feeds report EV-00443 (exhibit `R1`); in INV-0009 (Operation Ironmoss) on item EV-00850 (exhibit `3`), giving six recovered files presented as exhibit `3-1-1`, one parsed into contacts EV-00858 (exhibit `3-1-2`); and in INV-0014 on item EV-01345 (exhibit `2`), giving four recovered files, one parsed into EV-01351, none of them an exhibit (near miss). The images themselves (exhibits `2-1` and `3-1`) come before the carve and are not exposed. The fixed release, 2.4.1 (TL-013), is used only in the background, from 15 October 2025.

**Background.** Every investigation gets two authorisations (cases: a search warrant then a court order that overlaps or follows it; incidents: an open-ended management authorisation and a consent; the suspicious-activity review: a consent and a production order) and five to eight people (one or two investigators, two or three examiners, one or two subjects, and an attorney in 12 of the 20). Each background device is seized, handed over two or three times, acquired with the imager or mobile extractor current at that date (5% of devices have a failed first attempt, then a successful one), hash-checked, carved (85% of computers and storage media; Gravelpit Carver 2.3.2 or 2.4.1 by date, or Siltsift Recover), parsed four to six times (30% of parses become exhibits), sometimes re-imaged, and handed back. Each investigation then gets two to four analyses, each combining two to four artefacts into a report. Background action times are moved into an authorisation window and every background action has a record, so the seeded gaps are the only gaps.

**Background noise.** Background tool versions follow release dates, so successive versions of one product are used in successive periods and every version is used; Corbelstone SQLite Reader 3.3, the only database parser, is used in 19 investigations. Reports derived from several devices give exhibits with several routes, so provenance and exposure are not always one-to-one. Five failed acquisitions sit on background devices.

## Investigation overview

**Parameters:** `$investigationId = 'INV-0007'`

**Invariant:** exactly one row, for the anchor investigation; authorizations is in start order and holds exactly the investigation's AUTHORIZED_BY targets; people is ordered by role, then name.

**Expected:** 1 row — investigation Operation Ferncastle, form case, status closed, focus stalking, opened 2025-06-18T00:00:00Z, closed 2025-09-09T14:07:00Z; authorizations [search warrant SW/2025/03895, 2025-06-19T00:00:00Z to 2025-07-19T23:59:59Z; court order CO-2025-4927, 2025-07-23T00:00:00Z to 2025-10-22T23:59:59Z]; people [Examiner: Dmitri Whitlock, Examiner: Tomas Okafor, Examiner: Tomas Underhill, Investigator: Mateo Northcott, Subject: Gareth Sandoval, Subject: Orla Ingleby]; actions 69; exhibits 25.

**Sensitivity:** `$investigationId = 'INV-0016'` returns the open incident "Incident: suspected data exfiltration by a departing employee" (insider misuse, closed null) with management authorisation MA-2026-10 (no endTime) and consent CF-1167, six people, 75 actions and 29 exhibits. An unknown identifier returns no rows.

## Custody history of an item

**Parameters:** `$evidenceId = 'EV-00634'`

**Invariant:** one row per action that PRODUCED or ACTED_ON the item, in startTime order; exactly one PRODUCED row (the seizure); authorityInForce is false only for ACT-00498.

**Expected:** 5 rows:

| actionId | actionType | link | startTime | performedBy | tools | record | recordExhibit | authorityInForce |
| -------- | ---------- | ---- | --------- | ----------- | ----- | ------ | ------------- | ---------------- |
| ACT-00492 | seize | PRODUCED | 2025-06-20T07:40:00Z | Mateo Northcott | [] | PR-00492 | 1 | true |
| ACT-00494 | transfer | ACTED_ON | 2025-06-20T11:40:00Z | Tomas Underhill | [] | PR-00494 | null | true |
| ACT-00495 | transfer | ACTED_ON | 2025-06-22T09:40:00Z | Dmitri Whitlock | [] | PR-00495 | null | true |
| ACT-00498 | acquire | ACTED_ON | 2025-07-20T10:05:00Z | Dmitri Whitlock | [Burrwick Mobile Extractor 7.3] | PR-00498 | 1-1 | false |
| ACT-00507 | transfer | ACTED_ON | 2025-08-07T14:00:00Z | Mateo Northcott | [] | PR-00507 | null | true |

All five have actionStatus Success.

**Sensitivity:** `$evidenceId = 'EV-00635'` (the S2 near-miss laptop) returns 5 rows — seize ACT-00493, transfers ACT-00496 and ACT-00497, acquire ACT-00502 at 2025-07-19T15:10:00Z (Kerfline Imager 3.2.0, record PR-00502, recordExhibit 2-1) and transfer ACT-00508 — all with authorityInForce true. An item no action touched returns no rows.

## Tool versions in use

**Parameters:** none.

**Invariant:** exactly one row per Tool node (25), ordered by tool name then version; itemsProduced is 0 for every hash verifier; TL-012 has exactly 3 actions.

**Expected:** 25 rows:

| toolId | tool | version | actions | investigations | itemsProduced |
| ------ | ---- | ------- | ------- | -------------- | ------------- |
| TL-004 | Burrwick Mobile Extractor | 7.1 | 18 | 5 | 17 |
| TL-005 | Burrwick Mobile Extractor | 7.3 | 19 | 9 | 18 |
| TL-006 | Burrwick Mobile Extractor | 8.0 | 14 | 6 | 14 |
| TL-007 | Burrwick Mobile Extractor | 8.1 | 3 | 1 | 3 |
| TL-021 | Corbelstone SQLite Reader | 3.3 | 118 | 19 | 228 |
| TL-011 | Gravelpit Carver | 2.3.2 | 25 | 11 | 164 |
| TL-012 | Gravelpit Carver | 2.4.0 | 3 | 3 | 18 |
| TL-013 | Gravelpit Carver | 2.4.1 | 22 | 9 | 170 |
| TL-020 | Hivebox Registry Reader | 0.9.8 | 46 | 17 | 88 |
| TL-019 | Inkhorn Mail Parser | 2.2 | 35 | 17 | 69 |
| TL-001 | Kerfline Imager | 3.2.0 | 35 | 9 | 34 |
| TL-002 | Kerfline Imager | 3.4.1 | 45 | 10 | 43 |
| TL-003 | Kerfline Imager | 3.5.0 | 7 | 3 | 7 |
| TL-024 | Lanternfold Reporter | 6.2 | 16 | 9 | 16 |
| TL-025 | Lanternfold Reporter | 6.3 | 7 | 6 | 7 |
| TL-014 | Siltsift Recover | 1.9.0 | 18 | 12 | 124 |
| TL-015 | Spindlewort Parser | 5.0.2 | 123 | 7 | 261 |
| TL-016 | Spindlewort Parser | 5.1.0 | 156 | 9 | 321 |
| TL-017 | Spindlewort Parser | 5.2.0 | 92 | 5 | 184 |
| TL-018 | Spindlewort Parser | 5.2.1 | 44 | 2 | 82 |
| TL-008 | Tallyreed Hash | 1.4.0 | 47 | 8 | 0 |
| TL-009 | Tallyreed Hash | 1.5.1 | 61 | 10 | 0 |
| TL-010 | Tallyreed Hash | 1.6.0 | 21 | 4 | 0 |
| TL-022 | Weftmark Timeline | 4.0 | 18 | 12 | 18 |
| TL-023 | Weftmark Timeline | 4.1 | 8 | 6 | 8 |

The imagers' and extractors' itemsProduced falls short of their actions by the failed acquisitions, which produced nothing: one each for TL-001, TL-004 and TL-005, two for TL-002. TL-012's firstUsed is 2025-05-12T10:00:00Z and lastUsed 2025-12-29T10:00:00Z.

**Sensitivity:** every version is used, so no row has null firstUsed. Sorting is by version as text, which matches numeric order for these versions only.

## Provenance of an exhibit

**Parameters:** `$investigationId = 'INV-0003'`, `$exhibitNumber = '1-1-1'`

**Invariant:** one row per item of the exhibit and route; every route starts with a seize and ends at an item the exhibit documents; p runs from that item back to the seizure; actionTypes, performedBy and p agree on the same actions.

**Expected:** 1 row — evidenceId EV-00204, item Chat messages from recovered database, rootEvidenceId EV-00195, rootItem Silver 14-inch laptop, actions 4, actionTypes [seize, acquire, carve, parse], performedBy [Tess Abernathy, Dmitri Whitlock, Hollis Thackeray, Dmitri Whitlock], tools [Corbelstone SQLite Reader 3.3, Gravelpit Carver 2.3.2, Kerfline Imager 3.2.0], handling 7 paths (4 PERFORMED_BY, 3 USED). p is EV-00204 ← ACT-00160 → EV-00199 ← ACT-00159 → EV-00197 ← ACT-00157 → EV-00195 ← ACT-00149, length 7.

**Sensitivity:** `$exhibitNumber = '1-1-2'` (the near miss parsed straight from the image) returns 1 row, EV-00205 Browser history, 3 actions [seize, acquire, parse], tools [Kerfline Imager 3.2.0, Spindlewort Parser 5.0.2], handling 5. `$exhibitNumber = 'R1'` returns 3 rows for EV-00210 (Examination report): 5 actions through the chat (seize, acquire, carve, parse, analyse) from EV-00195; 4 through the browser history from EV-00195; 4 through the SMS messages from EV-00196 (Black smartphone, Burrwick Mobile Extractor 7.1). An exhibit number that does not exist in the investigation returns no rows.

## Exhibits derived from an item

**Parameters:** `$evidenceId = 'EV-00195'`

**Invariant:** one row per exhibit reached from the item, never the item's own exhibit; steps is the fewest actions to any of its items; ordered by steps then exhibitNumber.

**Expected:** 4 rows, all INV-0003: `1-1` (1 item, 1 step, [acquire]), `1-1-2` (1, 2, [acquire, parse]), `1-1-1` (1, 3, [acquire, carve, parse]), `R1` (1, 3, [acquire, parse, analyse] — the shortest route, through the browser history).

**Sensitivity:** `$evidenceId = 'EV-00196'` (the S1 smartphone) returns 2 rows: `2-1` (1 step) and `R1` (3 steps). `$evidenceId = 'EV-00634'` (the S2 smartphone) returns 3 rows: `1-1` (1 step), `1-1-1` (2 items, 2 steps), `R1` (3 steps). An item from which nothing is derived, such as an exhibit report, returns no rows.

## Custody gaps in exhibit provenance

**Parameters:** `$limit = 50`

**Invariant:** every row names an action that has no RECORDED_IN or whose startTime falls in none of its investigation's authorisation windows, and an exhibit with that action on one of its items' routes; no INV-0012 row (NMb); no row for the S2 laptop's exhibits `2` or `2-1` or `2-1-1`; no row for ACT-00861; at most `$limit` rows.

**Expected:** 4 rows:

| investigationId | exhibitNumber | actionId | actionType | startTime | gap | items | stepsBack |
| --------------- | ------------- | -------- | ---------- | --------- | --- | ----- | --------- |
| INV-0007 | 1-1 | ACT-00498 | acquire | 2025-07-20T10:05:00Z | no authorisation in force | 1 | 1 |
| INV-0007 | 1-1-1 | ACT-00498 | acquire | 2025-07-20T10:05:00Z | no authorisation in force | 2 | 2 |
| INV-0007 | R1 | ACT-00498 | acquire | 2025-07-20T10:05:00Z | no authorisation in force | 1 | 3 |
| INV-0011 | 4-1-1 | ACT-00857 | carve | 2025-10-13T09:00:00Z | no provenance record | 1 | 2 |

The INV-0011 row's p is EV-01125 ← parse → one of EV-01120 to EV-01124 ← ACT-00857, length 3.

**Sensitivity:** `$limit = 2` returns the first two rows (INV-0007 `1-1` and `1-1-1`). The seizure ACT-00492 is on every INV-0007 route but is covered, so it gives no row; exhibit `1` itself is clean.

## Exhibits exposed to a tool version

**Parameters:** `$toolId = 'TL-012'`

**Invariant:** every row is an exhibit with at least one item produced by an action that USED the tool or derived from such an item; direct is true exactly when steps is 1; no INV-0014 row (near miss); no row for the images `2-1` (INV-0005) or `3-1` (INV-0009).

**Expected:** 4 rows:

| investigationId | investigation | exhibitNumber | items | steps | direct | actionTypes |
| --------------- | ------------- | ------------- | ----- | ----- | ------ | ----------- |
| INV-0009 | Operation Ironmoss | 3-1-1 | 6 | 1 | true | [carve] |
| INV-0005 | Operation Tidewater | 2-1-1 | 1 | 2 | false | [carve, parse] |
| INV-0009 | Operation Ironmoss | 3-1-2 | 1 | 2 | false | [carve, parse] |
| INV-0005 | Operation Tidewater | R1 | 1 | 3 | false | [carve, parse, analyse] |

**Sensitivity:** `$toolId = 'TL-013'` (the fixed release, background only) returns 16 rows, none direct: 11 at 2 steps and 5 at 3, starting with INV-0015 `1-1-1`. `$toolId = 'TL-009'` (a hash verifier) returns no rows, because verification produces nothing.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Evidence`: CASE has no Evidence class. The label flattens UCO observable objects into one node, with `kind` carrying the UCO class name; CASE's ProvenanceRecord groups items into exhibits. Confirm this reading suits practitioners.
- TODO(review): inferred description — `nodes.Evidence.properties.kind`: `one_of` lists all 172 UCO 1.5.0 classes under ObservableObject (the class itself included). A user whose items need a class outside UCO 1.5.0 would have to extend the list.
- TODO(review): inferred description — `nodes.Evidence.properties.hashMethod` and `nodes.Evidence.properties.hashValue`: UCO puts hashes on a separate Hash object with several hashes per item; the package keeps one hash per item. The `hashValue` pattern follows UCO's `xsd:hexBinary` range.
- TODO(review): inferred description — `nodes.Evidence.properties.serialNumber` and `nodes.Evidence.properties.sizeInBytes`: "empty for derived items" and "empty for physical devices" are this package's reading.
- TODO(review): inferred description — `nodes.InvestigativeAction.properties.actionType`: the values (seize, transfer, acquire, verify, carve, parse, analyse) are this package's vocabulary; CASE leaves an action's name free text. The reference is UCO `core:name`.
- TODO(review): inferred description — `nodes.Investigation.properties.investigationStatus`: `open` and `closed` are stipulated; CASE gives no vocabulary.
- TODO(review): inferred description — `nodes.Authorization.properties.authorizationType`: the example values (search warrant, court order, production order, consent, management authorisation) are stipulated; CASE gives no vocabulary.
- TODO(review): inferred description — `nodes.Authorization`: the rule that an action is covered when its startTime falls in one of its own investigation's windows is this package's reading; real authorities also limit scope (which devices, which data), which the reference ontology does not model.
- TODO(review): inferred description — `nodes.ProvenanceRecord`: one record per action, documenting the action's outputs or, when it produced none, its inputs, is this package's reading of CASE's ProvenanceRecord.
- TODO(review): inferred description — `nodes.ProvenanceRecord.properties.exhibitNumber`: uniqueness within an investigation, and the hyphenated numbering scheme used as an example, are stipulated.
- TODO(review): inferred description — `nodes.ProvenanceRecord.properties.rootExhibitNumber`: empty on the seized item's own record and on records whose items descend from several seized items.
- TODO(review): inferred description — `relationships.involves`: CASE attaches roles through role objects and has-role relationships; the package flattens them to INVOLVES with a `role` property, and gives the relationship no reference. `relationships.involves.properties.role` values are named after CASE's four role classes.
- TODO(review): inferred description — `relationships.performedBy`: UCO allows at most one performer; requiring exactly one (`from.count 1`) is a stipulation.
- TODO(review): inferred description — `relationships.produced`: at most one producing action per item (`to.max_count 1`) is a stipulation.
- TODO(review): inferred description — `relationships.recordedIn`: exactly one action per record and at most one record per action are stipulations; `relationships.authorizedBy` and `relationships.includes` (`to.count 1`) and `relationships.documents` (`from.min_count 1`) likewise.
- TODO(review): inferred description — `nodes.Tool.properties.kind`: `one_of` lists UCO's Tool and its four subclasses; whether DefensiveTool and MaliciousTool belong on a node for examiners' tools is open.
- TODO(review): inferred description — aliases drawn from forensic practice rather than CASE or UCO text: Investigation (Case, Matter), Authorization (Warrant, Legal authority), `authorizationIdentifier` (Warrant number), InvestigativeAction (Action, Forensic process step), Evidence (Evidence item, Observable object, Artefact), ProvenanceRecord (Chain of custody record, Custody record, Exhibit record), Tool (Forensic tool, Software tool).
- TODO(review): every `reference` is an IRI copied from the CASE 1.5.0 and UCO 1.5.0 Turtle files (namespaces `https://ontology.caseontology.org/case/investigation/` and `https://ontology.unifiedcyberontology.org/uco/{core,action,tool,identity,observable,types,role}/`). The IRIs were not fetched; confirm they resolve, or accept them as identifiers.
- TODO(review): the ten-step bound on every derivation walk is a starting point; the sample's deepest route is five actions.
- TODO(review): "Custody gaps in exhibit provenance" checks only derivation steps. A hand-over outside every authority window, or with no record, is visible only in "Custody history of an item".
- TODO(review): domain reviewer not yet assigned.
