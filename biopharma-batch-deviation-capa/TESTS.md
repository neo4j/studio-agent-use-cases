# Biopharma Deviation Root Cause and CAPA — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.23+ database (Aura or local). No APOC or GDS is needed. The CAPA reach query uses a `CALL (…) {}` subquery, which needs 5.23 or later.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all twenty-one CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the eight node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required `Batch.startedAt`, `Batch.status`, `Recipe.name`, `Recipe.product`, `Recipe.kind`, `ProcessStep.name`, `ProcessStep.sequence`, `Equipment.kind`, `Material.name`, `Material.kind`, `Attribute.name`, `Attribute.kind`, `Attribute.unit`, `Deviation.type`, `Deviation.severity`, `Deviation.occurredAt`, `CAPA.status`, `CAPA.openedAt`, `HAS_PARAMETER.measuredValue` and `HAS_PARAMETER.inLimit`; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 17, standard library only). Every figure below was derived from the CSVs by an independent script (`expected.py`) that reads only the CSVs.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `Batch` | 201 (170 drug substance: XB-217 117, XB-305 53; 18 production-medium preparation; 13 Protein A elution buffer preparation. Released 192, quarantined 5, rejected 4) |
| `Recipe` | 5 (all master recipes: XB-217 versions 3 and 4, XB-305 version 1, production medium, elution buffer) |
| `ProcessStep` | 2,782 |
| `Equipment` | 82 |
| `Material` | 499 (process intermediate material 201, material product 170, raw material 67, production consumable 61) |
| `Attribute` | 62 (critical process parameter 15, key process parameter 12, process parameter 9, critical quality attribute 9, performance indicator 5, quality attribute 4, critical material attribute 4, key performance indicator 3, input material attribute 1) |
| `Deviation` | 40 |
| `CAPA` | 25 (closed 19, effectiveness check 3, in progress 1, open 1, cancelled 1) |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `PRESCRIBED_BY` | 201 | `batches.csv` |
| `HAS_STEP` | 2,782 | `process_steps.csv` |
| `USES_EQUIPMENT` | 3,796 | `step_equipment.csv` |
| `CONSUMES` | 2,291 | `step_inputs.csv` |
| `PRODUCES` | 371 | `step_outputs.csv` |
| `HAS_PARAMETER` | 9,273 | `step_parameters.csv` (27 with `inLimit` false) |
| `IMPACTS` | 33 | `attribute_impacts.csv` |
| `RAISED_ON` (`Deviation` → `Batch`) | 6 | `deviation_batches.csv` |
| `RAISED_ON` (`Deviation` → `ProcessStep`) | 34 | `deviation_steps.csv` |
| `ROOT_CAUSE` (`Deviation` → `Equipment`) | 13 | `root_cause_equipment.csv` |
| `ROOT_CAUSE` (`Deviation` → `Material`) | 4 | `root_cause_materials.csv` |
| `ROOT_CAUSE` (`Deviation` → `Attribute`) | 4 | `root_cause_attributes.csv` |
| `ADDRESSES` | 28 | `capa_deviations.csv` |
| `APPLIES_TO` (`CAPA` → `ProcessStep`) | 18 | `capa_steps.csv` |
| `APPLIES_TO` (`CAPA` → `Equipment`) | 15 | `capa_equipment.csv` |

The entry's data scale asked for 200 batches, 3,000 process steps, 80 pieces of equipment, 600 materials, 150 attributes, 40 deviations and 25 CAPAs. The generated counts follow the platform process: 16 steps per drug-substance batch (13 when the batch is seeded from an earlier batch's seed culture), 3 per medium batch and 2 per buffer batch give 2,782 steps; one attribute set serves both products, so 62 attributes cover every step's measurements, and the measurements, not the attribute count, carry the volume. Every material lot that exists is consumed or produced by a step (170 drug-substance lots leave the site and have no consuming step).

### How the data was generated

One synthetic biologics drug-substance site, January 2025 to October 2026. Two invented monoclonal antibody products, XB-217 and XB-305, run a 16-step platform process: vial thaw, shake flask and rocker expansion, N-1 seed bioreactor, production culture, harvest centrifugation, primary depth filtration, Protein A capture, low pH viral inactivation, secondary depth filtration, cation and anion exchange chromatography, viral filtration, ultrafiltration and diafiltration, formulation, and bulk fill with release sampling. Production-medium preparation batches make the prepared-medium lot that the next 6 to 11 production cultures consume; elution-buffer preparation batches make the buffer lot that the next 10 to 14 Protein A steps consume. Raw material and consumable lots are issued from two open lots at a time, so consecutive batches mostly, but not always, share a lot.

**Seeded patterns.**

- **S1, common upstream cause.** Five XB-217 batches, DS26-025 to DS26-029, each have one `high aggregate level` deviation (high molecular weight species above the 2.0 % limit at release, 2.36 to 3.05 %): DEV-26-0013, DEV-26-0015 and DEV-26-0016 are raised on the batch, DEV-26-0018 and DEV-26-0019 on the bulk fill step. All five share Protein A column PA-03 (23 batches use it), prepared-medium lot PM26-03 (8 batches: the five plus DS26-030 to DS26-032, which are XB-305 batches with no aggregate deviation) and working cell bank lot WCB217-L02 (81 batches). The investigation of the first two concluded `ROOT_CAUSE` PA-03, and CAPA-26-010 (in progress) replaces its resin; the other three have no root cause yet. Every other piece of equipment and every other lot the five use is shared by at most four of them. Near misses: seed-expansion-medium lot SEM-L013 is used by four of the five plus eight other batches; a Protein A load-density excursion (CPP, 41.2 to 42.3 g/L against 40) hits DS26-026, DS26-028 and the clean DS26-030, each with its own minor `process parameter excursion` deviation on the Protein A step.
- **S2, parameter impact chain.** `IMPACTS` links production culture temperature (ATT-011, CPP) → specific growth rate (ATT-018) → ammonium concentration (ATT-020) → galactosylated glycoforms (ATT-049, CQA), three hops. Temperature also reaches peak viable cell density and harvest titre (a key performance indicator, not a CQA). Production culture pH and lactate concentration impact each other (a loop), and lactate reaches galactosylated glycoforms through culture osmolality. Seed culture age reaches galactosylated glycoforms only in five hops, beyond the query's bound. Downstream parameters reach high molecular weight species, acidic charge variants, host cell protein, residual DNA and drug substance pH in one hop.
- **S3, CAPA reach.** Production culture temperature went out of limit (above 37.5 °C) in the production steps of DS25-072 on BR-101 (37.92), DS25-074 on BR-102 (38.05) and DS25-077 on BR-104 (37.81). The first two batches failed the galactosylated-glycoform specification (13.2 and 12.6 %, limit 15) and have `glycosylation out of specification` deviations DEV-25-0016 and DEV-25-0017 raised on the batch, both with `ROOT_CAUSE` the temperature attribute. CAPA-25-011, closed and marked effective, recalibrated BR-101 and BR-102 and does not apply to BR-104; DS25-077 passed its glycoform test (15.8 %) and nobody raised a deviation for its excursion. BR-103 ran temperature within limits throughout. A second gap: feed concentrate lot FDC-L019 was consumed by exactly five production steps (DS26-050 to DS26-054); the `low titre` deviation DEV-26-0023 (harvest titre 2.61 g/L, limit 3.0) names it as root cause; the open CAPA-26-014 applies to three of the five steps, and the cancelled CAPA-26-013 to one. Near misses with complete scope: the pH CAPA-25-006 on BR-106, the CF-02 and UF-02 CAPAs, and the material CAPAs CAPA-25-003, CAPA-25-004 and CAPA-26-012, each applied to every step that consumed the lot.
- **S4, recurrence after closure.** Centrifuge CF-02 stopped on a vibration alarm in DS25-019 (DEV-25-0002, 2025-04-08). CAPA-25-002 closed on 2025-06-07, marked effective; CF-02 failed again in DS25-058 (DEV-25-0012, 2025-09-01), and CAPA-25-008 (closed 2025-11-26) followed with no further CF-02 deviation. Near miss: UF-02 had two pump failures (DEV-26-0004, DEV-26-0005) both before CAPA-26-003 closed.
- **S5, genealogy.** A rolling seed train passes N-1 seed culture from DS25-014 to DS25-015, DS25-016, DS25-017 and DS25-019 in turn (each later batch's N-1 step consumes the previous batch's seed culture lot, and skips thaw, shake flask and rocker), and an XB-305 train runs DS25-021 → DS25-026 → DS25-028. Every other drug-substance batch thaws its own vial, so its seed culture goes only into its own production culture.
- **S6, excursions without a deviation.** Twelve CPP excursions exist. Four have no deviation on the step or its batch: DS25-077 (production culture temperature, the S3 gap), DS25-038 (AEX load conductivity 7.4, limit 7), DS25-082 (CEX elution conductivity 16.6, limit 16) and DS26-013 (viral inactivation hold time 128 min, limit 120). The other eight have one: DS25-043 pH on BR-106, the DS25-072 and DS25-074 temperature excursions (deviation on the batch), DS25-090 viral filtration pressure, the three Protein A load-density excursions and the MP25-05 medium filter integrity test. Near miss: three key process parameter excursions have no deviation either (N-1 final viable cell density in DS25-070 and DS26-039, centrifuge feed flow rate in DS25-087).

**Background.** 40 deviations of 13 types (procedure not followed 7, high aggregate level 5, process parameter excursion 5, equipment alarm 4, equipment malfunction 4, environmental monitoring excursion 3, low step yield 3, material out of specification 2, cleaning verification failure 2, glycosylation out of specification 2, filter integrity failure 1, labelling error 1, low titre 1); 21 have a root cause recorded. 25 CAPAs, most closed and marked effective; CAPA-25-007 closed with `effective` false (Protein A step yield, no root cause recorded) and two later low-yield deviations follow it. Measurements are drawn within limits except for 27 out-of-limit results, all seeded: the twelve CPP and three KPP excursions above, seven release results outside specification (five high molecular weight species in S1, two galactosylated glycoforms in S3), three low Protein A step yields (the background low-yield deviations) and two low harvest titres in the S3 feed-lot batches (DS26-050, with the deviation, and DS26-052, without one).

## Deviation context

**Parameters:** `$deviationId = 'DEV-26-0013'`

**Invariant:** returns exactly one row for the deviation. Raised on a batch, `batchId` is that batch and `step` is null; raised on a step, `batchId` is the step's batch and `step` is the step's name. `rootCauses` and `capas` list exactly the deviation's `ROOT_CAUSE` targets and the CAPAs that address it.

**Expected:** 1 row: DEV-26-0013, "High molecular weight species above specification at release", high aggregate level, major, occurredAt 2026-04-24T22:00:00Z, batchId DS26-025, batchStatus rejected, product XB-217, step null, rootCauses `["Equipment PA-03: Protein A chromatography column"]`, capas `["CAPA-26-010 (in progress)"]`.

**Sensitivity:** `$deviationId = 'DEV-26-0018'` (raised on a step) returns batch DS26-028 (quarantined), step "Bulk fill and release sampling", empty rootCauses and empty capas. An unknown identifier returns no rows.

## Critical process parameter excursions with no deviation

**Parameters:** `$kinds = ['critical process parameter']`

**Invariant:** returns exactly the four S6 unreported CPP excursions, including the S3 BR-104 temperature excursion, and none of the eight CPP excursions with a deviation on the step or its batch; no key process parameter or quality attribute row appears.

**Expected:** 4 rows, by batch start: DS25-038 / DS25-038-S12 Anion exchange chromatography, AEX load conductivity 7.4 (limits 4 to 7 mS/cm), equipment AX-03 and CS-04; DS25-077 / DS25-077-S05 Production culture, production culture temperature 37.81 (36 to 37.5 Cel), BR-104; DS25-082 / DS25-082-S11 Cation exchange chromatography, CEX elution conductivity 16.6 (12 to 16 mS/cm), CS-04 and CX-01; DS26-013 / DS26-013-S09 Low pH viral inactivation, viral inactivation hold time 128 (60 to 120 min), VI-01. The order of the equipment list in a row is not fixed.

**Sensitivity:** `$kinds = ['critical process parameter', 'key process parameter']` returns 7 rows: the four above plus DS25-070-S04 and DS26-039-S04 (N-1 final viable cell density 3.61 and 3.42, lower limit 4) and DS25-087-S06 (centrifuge feed flow rate 521, upper limit 500). Adding `'critical quality attribute'` adds nothing: every out-of-specification release result has a deviation on its batch or step.

## Root causes that recurred after a closed CAPA

**Parameters:** none; the query takes no parameters.

**Invariant:** returns exactly the S4 recurrence: the closed CAPA on the first CF-02 deviation, marked effective, followed by the second CF-02 deviation. Never the UF-02 pair (both before its CAPA closed), and never a CAPA that is not closed.

**Expected:** 1 row: causeType Equipment, causeId CF-02, cause "Disc-stack harvest centrifuge", capaId CAPA-25-002, capaClosed 2025-06-07T14:00:00Z, markedEffective true, addressed DEV-25-0002, recurrence DEV-25-0012, recurredAt 2025-09-01T23:00:00Z, timeAfterClosure P86D (86 whole days), laterCapas `["CAPA-25-008"]`.

**Sensitivity:** CAPA-25-008, closed 2025-11-26 on the same cause, has no later CF-02 deviation, so it never appears. Root causes recorded only for one deviation (every other cause in the data) cannot recur.

## Critical quality attributes a parameter can affect

**Parameters:** `$attributeId = 'ATT-011'`

**Invariant:** from production culture temperature, the only critical quality attribute within four `IMPACTS` hops is galactosylated glycoforms, reached in three hops through specific growth rate and ammonium concentration. Harvest titre and peak viable cell density are reachable but are not critical quality attributes, so they never appear.

**Expected:** 1 row: cqaId ATT-049, cqa galactosylated glycoforms, hops 3, chain `["production culture temperature", "specific growth rate", "ammonium concentration", "galactosylated glycoforms"]`, and the path.

**Sensitivity:** `$attributeId = 'ATT-012'` (production culture pH, in the pH and lactate loop) returns 2 rows: acidic charge variants in 1 hop, and galactosylated glycoforms in 3 hops through lactate concentration and culture osmolality; the loop adds no row. `$attributeId = 'ATT-041'` (AEX load conductivity) returns host cell protein and residual DNA, 1 hop each. `$attributeId = 'ATT-010'` (seed culture age) returns no rows, because its only CQA is five hops away; with the bound raised to `{1,5}` it returns galactosylated glycoforms in 5 hops.

## Later batches that received a batch's output lots

**Parameters:** `$batchId = 'DS25-014'`

**Invariant:** from the head of the XB-217 rolling seed train, returns exactly the four batches seeded from it in turn, at generations 1, 2, 3 and 4, each route handing over the seed culture lot of every batch before it; never DS25-014 itself.

**Expected:** 4 rows: DS25-015 (released, generation 1, lots SC25-014); DS25-016 (released, 2, SC25-014, SC25-015); DS25-017 (released, 3, SC25-014 to SC25-016); DS25-019 (released, 4, SC25-014 to SC25-017).

**Sensitivity:** `$batchId = 'MP26-03'` (the medium batch behind S1) returns 8 rows at generation 1 through PM26-03: DS26-025 to DS26-032. `$batchId = 'DS25-021'` returns DS25-026 (generation 1) and DS25-028 (generation 2). A batch that thawed its own vial and passed nothing on, such as DS25-001, returns no rows. With the bound lowered to `{1,2}`, DS25-014 returns only DS25-015 and DS25-016.

## Shared upstream elements of deviating batches

**Parameters:** `$deviationType = 'high aggregate level'`, `$minShare = 1.0`

**Invariant:** the deviating batches are the five S1 batches; the rows are exactly the three elements all five share, ordered by concentration: prepared-medium lot PM26-03 first, column PA-03 second, working cell bank lot WCB217-L02 last. The near-miss seed-expansion-medium lot SEM-L013 (four of five) and the Protein A load-density excursion (two of five) are absent.

**Expected:** 3 rows: Material PM26-03 "Prepared production medium", deviatingBatches 5 of 5, batchesUsing 8, concentration 0.63, citedAsRootCause 0, 5 paths; Equipment PA-03 "Protein A chromatography column", 5 of 5, 23, 0.22, cited 2, 5 paths; Material WCB217-L02 "XB-217 working cell bank vial", 5 of 5, 81, 0.06, cited 0, 5 paths.

**Sensitivity:** the starting value 1.0 is the plain common-cause question, not a value tuned to the seed. `$minShare = 0.8` returns 10 rows, adding SEM-L013 (4 of 5, 12 batches, 0.33, 12 paths because three steps consume it), primary depth filter lot PDF-L009 (4, 18, 0.22) and the widely used HPLC-04, VI-03, CS-02, CS-04 and DF-01 (0.08 down to 0.04). `$minShare = 0.6` returns 23 rows and `$minShare = 0.4` returns 45, with the Protein A load-density attribute ATT-029 at the top (2 of 5, 3 batches with the excursion, 0.67): a high concentration over very few batches, which the `@usage` warns can be chance.

## CAPA reach gaps

**Parameters:** none; the query takes no parameters.

**Invariant:** returns exactly the S3 gaps: the closed temperature CAPA's uncovered BR-104 production step, and the open feed-lot CAPA's two uncovered consuming steps. Never the cancelled feed-lot CAPA, and no CAPA whose scope is complete.

**Expected:** 3 rows, closed CAPAs first: CAPA-25-011 (closed), Attribute ATT-011, uncoveredStep DS25-077-S05, uncoveredEquipment BR-104, viaDeviations DEV-25-0016 and DEV-25-0017; CAPA-26-014 (open), Material FDC-L019, DS26-053-S05, BR-106, viaDeviations DEV-26-0023; CAPA-26-014 (open), Material FDC-L019, DS26-054-S05, BR-106, DEV-26-0023. The order of `viaDeviations`, and so which deviation the first row's path passes through, is not fixed; the path always ends CAPA-25-011 → deviation → ATT-011 → DS25-077-S05 → BR-104.

**Sensitivity:** without the `c.status <> 'cancelled'` filter, CAPA-26-013 adds 4 rows: DS26-051-S05 to DS26-054-S05, since it applies only to DS26-050-S05. Both feed-lot gaps sit on BR-106 by chance; the equipment is not part of the seed.

## Review items

Reviewer actions for the curating engineer. None of these reaches the consuming agent.

- `TODO(review): inferred description` `nodes.Batch.properties.status`: the four disposition values and their meanings are a stipulation. Check against the site's batch disposition states; pass = every state the site uses maps to one value.
- `TODO(review): inferred description` `nodes.Deviation.properties.severity`: critical, major and minor is common practice, not taken from IOF or ICH text. Check against the site's deviation SOP; pass = the classification has exactly these three levels with the same meaning.
- `TODO(review): inferred description` `nodes.Deviation.properties.type`: the open list and its example labels are invented for the sample. Check the description reads as an open classification; pass = no reviewer expects a closed list.
- `TODO(review): inferred description` `nodes.CAPA.properties.status`: the five lifecycle states are a stipulation. Check against the site's CAPA procedure; pass = every state maps to one value, including an effectiveness-check stage.
- `TODO(review): inferred description` `nodes.CAPA.properties.effective`: empty until the check is done, true or false after it. Check this matches how the quality system records effectiveness; pass = no third outcome (for example "partially effective") is needed.
- `TODO(review): inferred description` `nodes.Attribute.properties.lowerLimit`: one acceptable range per attribute, without distinguishing proven acceptable range from normal operating range or action limits. Check which range a deviation is raised against; pass = the description names that range.
- `TODO(review): inferred description` `nodes.Attribute.properties.upperLimit`: as for lowerLimit.
- `TODO(review): inferred description` `nodes.Attribute.properties.unit`: UCUM coding is a stipulation. Check that sites can supply UCUM codes; pass = accepted, or the description is relaxed to "unit symbol".
- `TODO(review): inferred description` `relationships.hasParameter.properties.inLimit`: assumes the flag is set by comparing the value with the attribute's limits, and treats a false quality-attribute result as out of specification. Pass = a domain reviewer agrees.
- `TODO(review): inferred description` `relationships.impacts`: IMPACTS carries no strength or direction. Check whether the target audience needs a direction (increase or decrease) or a criticality score on the link; pass = presence only is enough for impact screening.
- `TODO(review): inferred description` `relationships.rootCauseAttribute`: the CAPA reach query treats the steps where the root-cause attribute was outside limits as the scope that cause touched. Pass = a quality reviewer agrees this is the scope a CAPA should cover.
- `TODO(review): inferred description` `relationships.appliesToStep`: a step counts as covered when the CAPA applies to the step or to equipment the step used. Pass = a quality reviewer agrees.
- `TODO(review): inferred description` `nodes.ProcessStep.properties.sequence`: recipe position with gaps where a batch skips operations. Pass = accepted, or changed to a dense per-batch order.
- `TODO(review): inferred description` `nodes.Material.properties.kind`: a working cell bank vial is classed as raw material. Check with an MSAT reviewer; pass = accepted or reclassified.
- IOF maturity: `biopharma/BiopharmaDeviationManagement.rdf` is Provisional in release 202603. It supplies the `reference` of `Deviation`, `Deviation.type`, `CAPA`, `CAPA.effective` and the three `ROOT_CAUSE` entries. At the next IOF release, open each of those IRIs; pass = they still resolve and the module is Released, otherwise update the references and NOTICE.md.
- Reference IRIs: open each `reference` in the reference ontology (the `https://spec.industrialontologies.org/ontology/construct/<Name>` terms and the `https://spec.industrialontologies.org/ontology/biopharma/<Module>/` module IRIs used on `kind` properties and on `Material` and `Attribute`). Pass = each resolves to the IOF term or module at release 202603, whether as the ontology file or a portal page (`https://spec.industrialontologies.org/portal/release/202603/…`), and the agent or UI can show it usefully.
- Step and equipment kinds: `mixing process` (formulation) and `membrane filtration process` (bulk fill) are the closest IOF process labels; biosafety cabinet, filtration skid, mixing vessel, tangential flow filtration system, filling station and cell counter are plain types with no IOF equipment class. Pass = a process engineer accepts the labels.
- Aura parity: run the CAPA reach query on Aura (it relies on `CALL (…) {}` with `UNION` inside) and the genealogy query (a quantified path pattern between two fixed node patterns); pass = the rows match this file.
