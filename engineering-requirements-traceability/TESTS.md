# Engineering Traceability: Requirements to Test and Change — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twelve CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the six node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Requirement.title`, `Requirement.level`, `DesignElement.name`, `Part.description`, `Part.cost`, `Part.weight`, `TestCase.title`, `TestResult.status`, `TestResult.executedAt` and `ChangeRequest.title`; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261211, standard library only), and every figure below was derived from the CSVs by an independent script (`expected.py`) and observed in a Relate test-mode run.

## Sample-data profile

The data describes the engineering of a fictional electric delivery van: 40 stakeholder needs over twelve areas (braking, steering, suspension, battery, electric drive, charging, thermal management, body and closures, lighting, driver assistance, cabin climate, vehicle software).

### Counts

| Label | Nodes |
| ----- | ----- |
| `Requirement` | 800 (stakeholder 40, system 160, subsystem 300, component 300) |
| `DesignElement` | 600 (mechanical 350, electrical 231, software 19) |
| `Part` | 1200 (22 software parts with cost and weight 0) |
| `TestCase` | 900 (test 562, analysis 203, inspection 95, demonstration 40) |
| `TestResult` | 3000 (passed 1513, failed 955, blocked 207, error 187, inconclusive 138) |
| `ChangeRequest` | 200 (Defect 103, Enhancement 71, Task 16, ChangeNotice 6, ReviewTask 4; state empty 19, approved 27, reviewed 14, inprogress 35, fixed 4, verified 44, closed 57) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `DERIVES_FROM` (Requirement → Requirement) | 821 | `requirement_derivations.csv` (61 requirements have two parents) |
| `SATISFIES` (DesignElement → Requirement) | 666 | `design_element_requirements.csv` |
| `REALISED_BY` (DesignElement → Part) | 1312 | `design_element_parts.csv` (99 parts realise two or three design elements) |
| `VALIDATES` (TestCase → Requirement) | 930 | `test_case_requirements.csv` (30 test cases validate two requirements) |
| `REPORTS_ON` (TestResult → TestCase) | 3000 | `test_results.csv` |
| `AFFECTS` (ChangeRequest → Requirement) | 120 | `change_request_requirements.csv` |
| `AFFECTED_BY` (TestResult → ChangeRequest) | 114 | `test_result_change_requests.csv` |

Identifiers: requirements `STK-001`–`STK-040` (stakeholder), `SYS-`, `SUB-` and `CMP-` with four digits (system, subsystem, component); design elements `DE-0001`–`DE-0600`; parts `PN-` with six digits; test cases `TC-0001`–`TC-0900`; test results `TR-00001`–`TR-03000` in execution order; change requests `CR-0001`–`CR-0200`. Results run from 2026-01-05 to 2026-10-21. Every test case has its latest result passed except 24 (latest failed) and TC-0445 (latest blocked); TC-0251 has never been run.

### How the data was generated

A hand-built seeded core carries every pattern the queries look for; a procedural background fills the data to scale.

**Seeded patterns.**

- **S1, brake impact tree.** STK-031 Stopping distance when fully loaded flows down to SYS-0076 Service brake deceleration, SYS-0125 Brake pedal feel and response and SYS-0122 Regenerative braking blending (which also derives from STK-010); then SUB-0261 Hydraulic brake circuit pressure, SUB-0212 Brake control unit response time (derived from both SYS-0076 and SYS-0125) and SUB-0251 Regenerative torque request limits; then CMP-0165 Brake caliper clamping force, CMP-0176 Wheel speed sensor measurement accuracy and CMP-0006 Brake controller software cycle time. Seven design elements satisfy the tree and are realised by 14 parts; the caliper piston PN-825259 is shared by the front and rear caliper designs, and the brake control unit board PN-329339 and software part PN-657087 by DE-0166 Brake control unit electronics and DE-0270 Regenerative blending control software. Nine test cases validate the tree. CR-0028 Raise rated payload to 1,250 kg (Enhancement, approved, High) affects STK-031. Near misses: SUB-0241 Drive motor continuous power, its design DE-0469, part PN-643371 and test TC-0024 sit under STK-010, not STK-031; DE-0351 Brake control unit mounting bracket (superseded) is realised by the board PN-329339 and a bracket PN-418337 but satisfies no requirement.
- **S2, failed sensor test.** CMP-0134 Cell temperature sensor measurement accuracy derives from SUB-0053 Battery thermal monitoring (→ SYS-0112 Battery thermal protection → STK-007 and STK-019) and SUB-0167 Battery state estimation (→ SYS-0098 Range estimation accuracy → STK-019 and STK-010), so STK-019 is reached by two routes of equal length. Its only test case, TC-0067 Cell temperature sensor calibration bench test, passed and then failed (latest result 2026-04-06T09:37:00Z), and the latest result is linked to the open Defect CR-0013 (inprogress, High). DE-0530 Battery management controller electronics satisfies CMP-0134 and SUB-0069 Cell balancing (→ SYS-0123 Battery charge acceptance → STK-037), and is realised by the connector PN-776084, which DE-0166 also uses. Near miss: STK-037 is served by the design under test but not by the requirement the test validates.
- **S3, unverified requirements.** CMP-0169 Headlamp levelling motor response time (TC-0251, never run), CMP-0249 Door latch release force (no test case), and two requirements under SUB-0159 Electric power steering assist torque, which has its own passing test case TC-0696: CMP-0203 Steering torque sensor measurement accuracy (no test case) and CMP-0270 Steering assist motor fault reaction (TC-0445, blocked). With CMP-0134 these are the five. Near miss: CMP-0006's TC-0415 failed and then passed.
- **S4, failures nobody is tracking.** Under SUB-0263 Coolant circuit flow rate (→ SYS-0020 → STK-014): TC-0686 Coolant pump noise bench test (passed, then failed; validates CMP-0245), TC-0291 Coolant temperature sensor accuracy bench test (passed, error, failed; CMP-0089) and TC-0648 Radiator salt spray bench test (failed twice, both results linked to Defect CR-0176, closed; CMP-0185). Each of the three requirements has a second test case whose latest result passed (TC-0575, TC-0381, TC-0439), so none is unverified. Near miss: TC-0740 Coolant circuit flow rate rig test failed and then passed.
- **S5, orphan design elements.** DE-0315 Trailer lamp control software (no parts), DE-0326 Cargo area roof hatch assembly (two parts), DE-0338 Seat heater circuit design (one part) and DE-0351 (S1).

**Background.** Every background stakeholder need has at least two system requirements; 12% of system requirements also derive from a second stakeholder need, 8% of subsystem requirements from a second system requirement and 5% of component requirements from a second subsystem requirement. Requirements are three derivations deep at most (stakeholder → system → subsystem → component), so the six-step bound is never reached; stakeholder trees hold 4 to 63 requirements. Every background design element satisfies one or two requirements in its area (none is an orphan) and is realised by one to five parts; every part realises at least one design element. Every background component requirement has one or two test cases, and some system and subsystem requirements and twelve stakeholder needs have integration or acceptance test cases. Test cases run one to six times; earlier runs mix every status, and the latest run passes except on 20 background test cases, each on a component requirement that has a second, passing test case and each with an open Defect on its latest result. Change requests are 103 defects linked to test results only (the 20 open background defects, CR-0013, CR-0176, and closed or verified defects on earlier failures) and 97 enhancements, tasks, change notices and review tasks that affect requirements only, 78 of them open. CR-0117 (Enhancement, verified) affects STK-023, the stakeholder need with the largest tree.

**Background noise.** 178 requirements have no test case of their own (27 stakeholder, 61 system, 88 subsystem, 2 component), and 350 have no design element; both are normal for requirements met through those derived from them, and apart from CMP-0203 and CMP-0249 every one of them has a passing test case somewhere below it. Earlier failed results are common (955 in all), so a query that read any failure rather than the latest result would flag most test cases.

## Requirement trace summary

**Parameters:** `$requirementId = 'SUB-0212'`

**Invariant:** returns exactly one row, whose lists hold the requirement's direct neighbours only, without walking further.

**Expected:** 1 row — SUB-0212, subsystem, Brake control unit response time, statement "The brake control unit shall respond to a deceleration request within 20 ms."; derivesFrom [SYS-0076, SYS-0125]; derivedRequirements [CMP-0006, CMP-0176]; satisfiedBy ["DE-0166 Brake control unit electronics"]; testCases ["TC-0565 passed"]; changeRequests [].

**Sensitivity:** `$requirementId = 'STK-031'` returns 1 row with no parents, derived requirements [SYS-0076, SYS-0122, SYS-0125], no design elements, testCases ["TC-0547 passed"] and changeRequests ["CR-0028 approved"]. An unknown identifier returns no rows.

## Orphan design elements

**Parameters:** none.

**Invariant:** returns exactly the design elements with no SATISFIES: the four S5 orphans, and no background design element.

**Expected:** 4 rows, by designElementId:

| designElementId | name | discipline | parts | partsAlsoRealise |
| --- | --- | --- | --- | --- |
| DE-0315 | Trailer lamp control software | software | [] | [] |
| DE-0326 | Cargo area roof hatch assembly | mechanical | [PN-517716, PN-595507] | [] |
| DE-0338 | Seat heater circuit design | electrical | [PN-103134] | [] |
| DE-0351 | Brake control unit mounting bracket (superseded) | mechanical | [PN-329339, PN-418337] | [DE-0166, DE-0270] |

**Sensitivity:** DE-0166 and DE-0270, which share PN-329339 with DE-0351, satisfy requirements and are not returned. Linking DE-0351 to any requirement with SATISFIES would remove its row and leave 3.

## Failing tests with no open change request

**Parameters:** none.

**Invariant:** returns exactly the test cases whose latest result failed and is linked to no change request in a state other than closed or verified. Of the 24 test cases whose latest result failed, the other 21 each have an open change request on that result.

**Expected:** 3 rows, oldest failure first:

| testCaseId | title | latestResult | failedAt | requirements | closedChangeRequests |
| --- | --- | --- | --- | --- | --- |
| TC-0648 | Radiator salt spray bench test | TR-00167 | 2026-01-29T11:58:00Z | [CMP-0185] | ["CR-0176 closed"] |
| TC-0686 | Coolant pump noise bench test | TR-00170 | 2026-01-29T15:08:00Z | [CMP-0245] | [] |
| TC-0291 | Coolant temperature sensor accuracy bench test | TR-02134 | 2026-06-15T10:21:00Z | [CMP-0089] | [] |

**Sensitivity:** TC-0067's latest failure is linked to CR-0013 (inprogress) and is not returned; with CR-0013 closed it would be a fourth row. TC-0740 failed and then passed and is not returned, and nor is TC-0445, whose latest result is blocked rather than failed.

## Open change requests by impact

**Parameters:** `$limit = 10`

**Invariant:** only change requests that affect at least one requirement and whose state is not closed or verified (an empty state counts as open) are ranked, by parts reached, then test cases reached. CR-0117 (verified) affects STK-023 and reaches exactly what the top row reaches, and is never returned.

**Expected:** 10 rows, in order:

| changeRequestId | kind | state | priority | affects | requirements | designElements | parts | testCases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CR-0086 | Enhancement | inprogress | PriorityUnassigned | [STK-023] | 63 | 52 | 112 | 85 |
| CR-0128 | Enhancement | approved | PriorityUnassigned | [STK-024] | 29 | 22 | 49 | 31 |
| CR-0130 | Enhancement | approved | High | [STK-022] | 25 | 22 | 47 | 29 |
| CR-0037 | Enhancement | reviewed | PriorityUnassigned | [STK-021] | 25 | 21 | 44 | 30 |
| CR-0164 | Enhancement | inprogress | PriorityUnassigned | [STK-016] | 31 | 20 | 42 | 36 |
| CR-0168 | Enhancement | reviewed | Low | [STK-003] | 11 | 12 | 29 | 14 |
| CR-0112 | Enhancement | inprogress | Medium | [SYS-0022, SYS-0083] | 10 | 12 | 29 | 13 |
| CR-0016 | Enhancement | reviewed | Low | [STK-025] | 22 | 16 | 28 | 24 |
| CR-0153 | Enhancement | approved | Medium | [STK-025] | 22 | 16 | 28 | 24 |
| CR-0131 | Enhancement | null | Medium | [SYS-0015, SYS-0100] | 9 | 8 | 22 | 14 |

**Sensitivity:** `$limit = 100` returns all 78 open change requests that affect a requirement; the seeded CR-0028 (approved, High, on STK-031) ranks 18th with 10 requirements, 7 design elements, 14 parts and 9 test cases. CR-0016 and CR-0153 tie on every count and are ordered by changeRequestId.

## Impact of a requirement change

**Parameters:** `$requirementId = 'STK-031'`

**Invariant:** returns exactly the 14 parts that realise the seven design elements satisfying STK-031's ten-requirement tree, and the nine test cases that validate the tree, once each, with the fewest hops to each; nothing from outside the tree.

**Expected:** 23 rows — parts first, then test cases, nearest first:

| kind | id | name | hops |
| --- | --- | --- | --- |
| Part | PN-730247 | Brake pedal box machined body | 3 |
| Part | PN-828805 | Pedal travel sensor element | 3 |
| Part | PN-329339 | Brake control unit printed circuit board | 4 |
| Part | PN-503631 | Brake line pressure sensor element | 4 |
| Part | PN-643722 | Hydraulic modulator valve block | 4 |
| Part | PN-657087 | Brake controller software part | 4 |
| Part | PN-776084 | Control unit 24-pin connector | 4 |
| Part | PN-152339 | Wheel speed sensor element | 5 |
| Part | PN-155101 | Brake caliper housing, front | 5 |
| Part | PN-218217 | Wheel speed tone ring | 5 |
| Part | PN-602813 | Brake pad set, front | 5 |
| Part | PN-755983 | Brake caliper housing, rear | 5 |
| Part | PN-825259 | Brake caliper piston | 5 |
| Part | PN-835883 | Brake pad set, rear | 5 |
| TestCase | TC-0547 | Full-payload stopping distance demonstration | 1 |
| TestCase | TC-0474 | Regenerative blending vehicle test | 2 |
| TestCase | TC-0786 | Brake pedal feel vehicle test | 2 |
| TestCase | TC-0373 | Hydraulic brake circuit pressure rise rig test | 3 |
| TestCase | TC-0565 | Brake control unit response rig test | 3 |
| TestCase | TC-0114 | Brake caliper clamping force bench test | 4 |
| TestCase | TC-0353 | Brake pad set fitment inspection | 4 |
| TestCase | TC-0415 | Brake controller software timing analysis | 4 |
| TestCase | TC-0775 | Wheel speed sensor accuracy bench test | 4 |

Routes through SUB-0212 may pass through either SYS-0076 or SYS-0125, and PN-329339 and PN-657087 may also be reached through SYS-0122, SUB-0251 and DE-0270; any of these equal-length routes is correct. For example, PN-776084: STK-031 → SYS-0076 (or SYS-0125) → SUB-0212 → DE-0166 → PN-776084.

**Sensitivity:** SUB-0241, DE-0469, PN-643371 and TC-0024 are not returned, and nor is PN-418337 (on the orphan DE-0351 only). `$requirementId = 'STK-010'` returns 11 rows: 7 parts (PN-329339, PN-643371 and PN-657087 at 4 hops; PN-405733, PN-619197, PN-776084 and PN-887118 at 5) and 4 test cases (TC-0474 at 2, TC-0024 at 3, TC-0067 and TC-0506 at 4). `$requirementId = 'CMP-0006'` returns 4 rows: PN-329339, PN-657087 and PN-776084 at 2 hops and TC-0415 at 1.

## Unverified requirements

**Parameters:** none.

**Invariant:** returns exactly the five S3 requirements (CMP-0134 included), one row per stakeholder requirement above each, each with the fewest DERIVES_FROM steps; no requirement with a passing latest result anywhere in its derivation tree.

**Expected:** 7 rows, by requirementId then stakeholder requirement, all at 3 hops:

| requirementId | title | testCases | stakeholderRequirement | route |
| --- | --- | --- | --- | --- |
| CMP-0134 | Cell temperature sensor measurement accuracy | ["TC-0067 failed"] | STK-007 Safe operation in all climates | CMP-0134 → SUB-0053 → SYS-0112 → STK-007 |
| CMP-0134 | Cell temperature sensor measurement accuracy | ["TC-0067 failed"] | STK-010 Full-day urban delivery range | CMP-0134 → SUB-0167 → SYS-0098 → STK-010 |
| CMP-0134 | Cell temperature sensor measurement accuracy | ["TC-0067 failed"] | STK-019 Battery life over eight years of delivery use | CMP-0134 → SUB-0053 → SYS-0112 → STK-019, or → SUB-0167 → SYS-0098 → STK-019 |
| CMP-0169 | Headlamp levelling motor response time | ["TC-0251 never run"] | STK-027 Visibility at night on unlit roads | CMP-0169 → SUB-0050 → SYS-0104 → STK-027 |
| CMP-0203 | Steering torque sensor measurement accuracy | [] | STK-009 Low-effort manoeuvring in depots | CMP-0203 → SUB-0159 → SYS-0086 → STK-009 |
| CMP-0249 | Door latch release force | [] | STK-026 Secure cargo area | CMP-0249 → SUB-0072 → SYS-0054 → STK-026 |
| CMP-0270 | Steering assist motor fault reaction | ["TC-0445 blocked"] | STK-009 Low-effort manoeuvring in depots | CMP-0270 → SUB-0159 → SYS-0086 → STK-009 |

All five have level `component`.

**Sensitivity:** the parents SUB-0053, SUB-0167, SUB-0050, SUB-0072 and SUB-0159 have passing evidence in their own trees and are not returned; SUB-0159's own passing TC-0696 is what a parent-level check would take as covering CMP-0203 and CMP-0270. CMP-0006 (TC-0415 failed, then passed) is not returned, nor are the 20 background component requirements whose latest test failed, because each has a second, passing test case. A passing run of TC-0067 would remove CMP-0134's three rows.

## Trace from a failed test

**Parameters:** `$testCaseId = 'TC-0067'`

**Invariant:** returns exactly the stakeholder requirements reached from the requirements the test case validates, each once, with the fewest hops. STK-037, served by the design element under test (DE-0530) but not by CMP-0134's derivation chain, is not returned.

**Expected:** 3 rows, each with latestStatus failed, executedAt 2026-04-06T09:37:00Z, openChangeRequests [CR-0013] and 4 hops:

- STK-007 Safe operation in all climates: TC-0067 → CMP-0134 → SUB-0053 → SYS-0112 → STK-007.
- STK-010 Full-day urban delivery range: TC-0067 → CMP-0134 → SUB-0167 → SYS-0098 → STK-010.
- STK-019 Battery life over eight years of delivery use: TC-0067 → CMP-0134 → SUB-0053 → SYS-0112 → STK-019, or the equal-length route through SUB-0167 and SYS-0098.

**Sensitivity:** `$testCaseId = 'TC-0648'` returns 1 row: failed, no open change requests, STK-014 Component protection in hot climates at 4 hops (TC-0648 → CMP-0185 → SUB-0263 → SYS-0020 → STK-014). `$testCaseId = 'TC-0251'` (never run) returns 1 row with null latestStatus and executedAt: STK-027 at 4 hops.

## Stakeholder requirements behind a part

**Parameters:** `$partId = 'PN-776084'`

**Invariant:** returns exactly the stakeholder requirements above the requirements satisfied by DE-0166 and DE-0530, the two design elements the connector realises: five, across braking and battery, each once with the fewest hops.

**Expected:** 5 rows, nearest first:

- STK-031 Stopping distance when fully loaded, 4 hops: PN-776084 → DE-0166 → SUB-0212 → SYS-0076 (or SYS-0125) → STK-031.
- STK-037 Charge to 80 percent during a lunch break, 4 hops: PN-776084 → DE-0530 → SUB-0069 → SYS-0123 → STK-037.
- STK-007 Safe operation in all climates, 5 hops: PN-776084 → DE-0530 → CMP-0134 → SUB-0053 → SYS-0112 → STK-007.
- STK-010 Full-day urban delivery range, 5 hops: PN-776084 → DE-0530 → CMP-0134 → SUB-0167 → SYS-0098 → STK-010.
- STK-019 Battery life over eight years of delivery use, 5 hops: PN-776084 → DE-0530 → CMP-0134 → SUB-0053 → SYS-0112 → STK-019, or the equal-length route through SUB-0167 and SYS-0098.

**Sensitivity:** `$partId = 'PN-329339'` (Brake control unit printed circuit board) returns 2 rows at 4 hops: STK-010 (through DE-0270 → SUB-0251 → SYS-0122) and STK-031 (through DE-0166 → SUB-0212, or DE-0270 → SUB-0251 → SYS-0122); its third design element, the orphan DE-0351, adds nothing. `$partId = 'PN-418337'`, realised only by DE-0351, returns no rows.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Requirement.properties.level`: the four levels and their `one_of` values (stakeholder, system, subsystem, component) are this package's stipulation; the OSLC Requirements Management vocabulary has no level property. Check against the target organisation's requirement types; a pass is that every requirement type they use maps to one of the four.
- TODO(review): inferred description — `nodes.DesignElement`: an added concept with no OSLC reference, described as any design or architecture element (mechanical assembly, circuit, software component). Check that a SysML block or PLM design item maps onto it without loss.
- TODO(review): inferred description — `nodes.DesignElement.properties.discipline`: free text in lower case (mechanical, electrical, software) is a stipulation.
- TODO(review): inferred description — `nodes.Part.properties.cost` and `nodes.Part.properties.weight`: "zero for a software part" is this package's addition to the Configurable BOM card's definitions; confirm that zero, not null, is how software parts should carry them.
- TODO(review): inferred description — `nodes.TestCase.properties.method`: the four verification methods (test, analysis, inspection, demonstration) are common systems-engineering practice, not an OSLC Quality Management property. Confirm the list.
- TODO(review): inferred description — `nodes.TestResult.properties.status`: OSLC QM leaves status values to each tool; the five lower-case values (passed, failed, blocked, inconclusive, error) and the rule that only `passed` counts as evidence are stipulations. Check them against the test tool the users export from.
- TODO(review): inferred description — `nodes.ChangeRequest.properties.state`: the values come from the OSLC Change Management state vocabulary, but "open unless closed or verified" and "empty means not yet triaged" are this package's reading. A pass is a change-board owner agreeing that `fixed` changes still count as open.
- TODO(review): inferred description — `nodes.ChangeRequest.properties.kind`: the values are the names of the OSLC Change Management change-request types; using them as a closed `one_of` list is a stipulation.
- TODO(review): inferred description — `relationships.derivesFrom`: the reference is OSLC RM `decomposes`. Some tools record requirement flow-down with `satisfies` between requirements instead; confirm `decomposes` is the better fit.
- TODO(review): inferred description — `relationships.realisedBy`: an added relationship with no OSLC reference; confirm the direction (design element to part) matches how the users' PLM links them.
- TODO(review): inferred description — aliases: `DesignElement` (Model element, Architecture element, Design), `Part` (Component, Item), `TestCase` (Verification case, Test procedure), `TestResult` (Execution result, Test run), `ChangeRequest` (Engineering change request, ECR, Issue), `derivesFrom` (Decomposes, Refines, Flows down from), `satisfies` (Implements), `validates` (Verifies, Tests), `affects` (Impacts), `affectedBy` (Linked defect). Check that each is a term systems, PLM and quality engineers would recognise.
- TODO(review): the six-step bound on DERIVES_FROM walks is a starting point; a hierarchy deeper than six derivations needs a larger literal in every walk.
- TODO(review): licence position. The OSLC vocabulary and shapes Turtle files used for `reference` IRIs carry an Apache License 2.0 header and `dcterms:license`; the OSLC specification documents were not used, because their notices also say "All Rights Reserved" and forbid modification. Confirm with whoever owns licensing that the vocabulary-only position is acceptable; a pass is written agreement, a fail means removing every OSLC `reference` and the OSLC mentions in the package.
- TODO(review): the OSLC term IRIs (`http://open-services.net/ns/rm#Requirement` and the rest) resolve only by content negotiation: `Accept: text/turtle` returns the Apache-licensed vocabulary, a browser is redirected to the OASIS vocabulary HTML page. Open two of them in a browser and confirm they land on the matching term.
