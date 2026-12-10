---
name: biopharma-batch-deviation-capa
description: Investigate deviations in biologics drug-substance manufacturing at one site, built on the Industrial Ontologies Foundry (IOF) Biopharma ontologies, release 202603. Batches are traced through their process steps, the equipment and material lots each step used or made, and the process parameters and quality attributes measured on them, with the deviations raised against them, their root causes and the corrective and preventive actions (CAPAs) that address them. For QA, QC, manufacturing science and technology (MSAT) and process engineering. Provides a reference ontology, bundled sample data, and Cypher for deviation context, critical process parameter excursions with no deviation, root causes that recurred after a closed CAPA, the critical quality attributes a parameter can affect through chains of known impacts, batch genealogy through material lots within the site, what deviating batches share upstream, and the steps and equipment a CAPA's root cause touched but the CAPA does not cover.
metadata:
  neo4j-card-title: "Biopharma Manufacturing: Deviation Root Cause and CAPA"
  neo4j-card-category: Healthcare & Life Sciences
  neo4j-card-description: Biologics batches traced through their process steps, equipment, materials and critical parameters, to find what deviating batches share and whether corrective actions reached every affected step.
---

# Biopharma Manufacturing: Deviation Root Cause and CAPA

Use this skill for quality assurance and quality control, manufacturing science and technology (MSAT) and process engineering teams in biologics manufacturing, and developers building on their data, who need to find what deviating batches have in common, which critical quality attributes a parameter excursion can reach, and whether a corrective and preventive action (CAPA) reached every step and piece of equipment its root cause touched.

Source references:

- <https://spec.industrialontologies.org/portal/release/202603/about.html> — Industrial Ontologies Foundry (IOF) ontologies, release 202603, including the Biopharma ontologies
- <https://neo4j.com/developer/industry-use-cases/life-sciences/quality/deviation-root-cause/> — Deviation Root Cause and CAPA, Neo4j industry use case

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. Query results are leads for a qualified quality or process reviewer, not root-cause conclusions, batch disposition decisions or GMP compliance determinations. Do not present design choices or thresholds as validated guidance.

## Source ontology and license

The reference ontology is adapted from the Biopharma ontologies of the **Industrial Ontologies Foundry (IOF)**, release 202603, and the IOF Core terms they build on, published under the MIT License. Batch run, recipe, recipe operation occurrence, piece of equipment, the material and parameter classifications (critical process parameter, critical quality attribute and the rest), limit values, deviation event and its classification, root-cause description, CAPA plan and effectiveness check come from IOF, and `reference` fields in `ONTOLOGY.json` link to the IOF terms used. The deviation and CAPA terms come from IOF's deviation management module, which IOF marks Provisional in this release, so they may change. Descriptions use the pharmaceutical quality system vocabulary of ICH Q10 (deviation, CAPA, effectiveness), in the package's own words.

This is a simplification of IOF Biopharma for a graph demo, not IOF itself, and it is not endorsed by the Industrial Ontologies Foundry. Credit IOF as the source when explaining the reference ontology. The attribution, copyright notices, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: a deviation's cause rarely sits in the batch record where it was seen. It sits upstream — a chromatography column, a medium lot, a parameter excursion — shared with other batches, or along a chain of parameters that affect a critical quality attribute. Following steps to their equipment, lots and measurements shows what deviating batches share and whether a CAPA reached every step its cause touched.
- The reference ontology is built from the IOF Biopharma ontologies, a governed, openly licensed source, flattened to eight node labels: batch, recipe, process step, equipment, material lot, attribute, deviation and CAPA.
- The bundled sample data is a synthetic biologics drug-substance site that deliberately seeds the patterns the queries look for, alongside ordinary batches and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Execution: `(Batch {batchId, startedAt, status})-[:PRESCRIBED_BY]->(Recipe {recipeId, name, product, version, kind})`, `(Batch)-[:HAS_STEP]->(ProcessStep {stepId, name, kind, sequence})` and `(ProcessStep)-[:USES_EQUIPMENT]->(Equipment {equipmentId, name, kind})`. A `ProcessStep` is one recipe operation as carried out in one batch, not the operation in the abstract.
- Material lots: `(ProcessStep)-[:CONSUMES]->(Material {materialId, name, materialCode, kind})` and `(ProcessStep)-[:PRODUCES]->(Material)`. A lot one batch's step produces and a later batch's step consumes (a seed culture, a prepared medium, a buffer) is how genealogy runs within the site.
- Measurements: `(ProcessStep)-[:HAS_PARAMETER {measuredValue, inLimit}]->(Attribute {attributeId, name, kind, unit, lowerLimit, upperLimit})`. `inLimit` false is an excursion, or an out-of-specification result for a quality attribute. `Attribute.kind` separates critical and key process parameters, critical quality attributes, material attributes and performance indicators. `(Attribute)-[:IMPACTS]->(Attribute)` is a known effect from process characterisation or risk assessment: it can form loops and says nothing of size or direction.
- Quality events: `(Deviation {deviationId, title, type, severity, occurredAt})-[:RAISED_ON]->(Batch|ProcessStep)`, exactly one target; `(Deviation)-[:ROOT_CAUSE]->(Equipment|Material|Attribute)`, absent until the investigation concludes; `(CAPA {capaId, title, status, openedAt, closedAt, effective})-[:ADDRESSES]->(Deviation)`; `(CAPA)-[:APPLIES_TO]->(ProcessStep|Equipment)`, the scope its actions cover.
- Conventions: every timestamp is a `ZONED DATETIME` in UTC (Import does not accept `DATE` for local CSV files). Units are UCUM codes. `Deviation.type` is an open, site-specific list; `kind` on `ProcessStep` and `Equipment` uses IOF class labels where one fits and is open too. `effective` is empty until the effectiveness check is done. A step counts as covered by a CAPA when the CAPA applies to the step or to equipment the step used; the scope an attribute root cause touched is the steps where that attribute was outside limits.
- How it departs from IOF: IOF's class hierarchies for process types, equipment, material roles, parameter classifications and recipe levels become `kind` properties carrying IOF's labels; a measurement becomes one `HAS_PARAMETER` relationship with the value and an in-limit flag; limit value expressions become two numbers on `Attribute`; the root-cause description becomes `ROOT_CAUSE` and the effectiveness check a boolean. Added for the demo: `IMPACTS`, `RAISED_ON`, `ADDRESSES`, `APPLIES_TO`, batch disposition, deviation severity and CAPA status. Left out: the site's physical hierarchy, recipe levels below the operation, monitoring and sampling plans, procurement records, alert, action and normal operating ranges, and IOF's investigation, containment and impact-assessment processes.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Nonconformance` or `Unit operation` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Production run | `Batch` | One node per batch with a start time and a disposition, linked to the step occurrences carried out in it, so deviations and lots can be tied to a run |
| Unit operation occurrence | `ProcessStep` | One node per operation per batch, not per recipe operation, so equipment, lots, measurements and CAPA scope attach to what happened in that batch |
| Shared upstream resource | `Equipment`, `Material` | Nodes keyed by asset tag or lot number and reused across batches, so batches that shared a column or a lot meet at one node |
| Lot hand-over | `PRODUCES`, `CONSUMES` | Step-to-lot links in both directions, so a lot one batch made can be followed into the steps of later batches that consumed it |
| Controlled variable | `Attribute`, `HAS_PARAMETER`, `IMPACTS` | Per-step measurements with an in-limit flag, a criticality classification on the variable, and variable-to-variable impact links, so excursions and the quality attributes they can reach are findable |
| Quality event and its fix | `Deviation`, `CAPA` | A deviation tied to a batch or step and to its concluded root causes, and a corrective action tied to the deviations it addresses and the steps and equipment it covers, with status, closure date and effectiveness |

`Recipe` gives context only (product and version); any product field on the batch will do.

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the IOF source, licensing, copyright or attribution, or exactly which parts of IOF Biopharma were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.23 or later (including Aura) and Cypher 5: the queries use quantified path patterns, the `SHORTEST 1` path selector, `COLLECT {}` subqueries and a `CALL (…) {}` subquery with `UNION`. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$deviationId` given for Deviation context) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Several queries return `p`, the path itself. Show it as a graph where the client can draw one, alongside the table of names.
- Keep every walk bounded: `IMPACTS` chains to four hops, lot hand-overs to six. The bounds are literals because Cypher cannot parameterise them; if results stop at exactly the bound, raise it and say so.
- Genealogy stays within the site: a lot that leaves the site has no consuming step here. Distribution, customer shipments and recall across trading partners are out of scope, and no package in this collection covers them. Say so plainly rather than improvising a cross-site trace. Production schedules and contention for shared equipment, and electronic batch record documents, are out of scope too.
- Excursions read `inLimit` against one acceptable range per attribute. If the user's control strategy separates proven acceptable, normal operating and alert or action ranges, ask which range their deviations are raised against before treating `inLimit` as an excursion.
- Every pattern has innocent explanations. A shared element can be one nearly every batch uses (a working cell bank lot, a long-lived column); a high concentration over very few batches can be chance; `IMPACTS` says an effect is possible, not that it happened; a missing `ROOT_CAUSE` may only mean the investigation is open; and a CAPA gap may be justified by an impact assessment the graph does not hold. Present results as leads for a quality reviewer, never as findings.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
