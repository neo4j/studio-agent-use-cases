# Biopharma Manufacturing: Deviation Root Cause and CAPA

Biologics batches traced through their process steps, equipment, materials and critical parameters, to find what deviating batches share and whether corrective actions reached every affected step.

## Overview

### Biopharmaceutical manufacturing

A biologics site makes a drug substance, such as a monoclonal antibody, by culturing cells in bioreactors and purifying the protein they secrete. Each batch runs a fixed recipe of unit operations: cell expansion, production culture, harvest, chromatography, viral inactivation and filtration, formulation and fill. Every operation runs on named equipment, consumes material lots, and is measured against the limits in the site's control strategy.

When something departs from the approved process, quality assurance records a deviation. The pharmaceutical quality system expects each one to be investigated to a root cause and closed with a corrective and preventive action (CAPA), whose effectiveness is then checked. Quality assurance and quality control, manufacturing science and technology (MSAT) and process engineering share this work.

What makes it hard:

- The cause usually sits upstream of where the deviation was seen. A column, a medium lot or a parameter excursion may be shared with batches that looked fine.
- Records are scattered across batch records, equipment logs, lot genealogy and the quality management system, and the links between them are rarely kept in one place.
- A parameter rarely affects a critical quality attribute directly. The effect runs through other parameters and attributes, so its reach is easy to underestimate.
- A CAPA can close on the equipment that was investigated while an affected step on another unit is never covered.

### What it helps with

The reference ontology connects batches, the steps carried out in them, what those steps used and made, what was measured, and the quality events raised against them. Questions that need several records joined by hand become a walk along those connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| Several batches failed the same release test. What do they have in common? | Each batch's steps link to the equipment they ran on, the material lots they consumed and the measurements outside limits, so the elements every failing batch shares stand out, along with how many other batches used them. |
| A process parameter went out of limits. Which critical quality attributes can it affect? | Known impacts link one attribute to another, so the chains from a parameter to each critical quality attribute it can reach are explicit and bounded. |
| Has the CAPA reached every step and piece of equipment its root cause touched? | A root cause links to the equipment, lot or parameter concerned, and a CAPA links to the steps and equipment it covers, so the affected steps it does not cover can be listed. |
| Which later batches received this batch's output? | Steps link to the lots they produced and consumed, so a seed culture or prepared medium can be followed into the later batches at the site that used it. |
| Did a root cause come back after its CAPA was closed as effective? | Deviations, their root causes and the CAPAs that address them carry dates, so a recurrence after closure is a direct comparison. |
| Which excursions on critical parameters never had a deviation raised? | Measurements carry an in-limit flag and link to the step and batch, so excursions with no deviation on either are visible. |

## Ontology

The reference ontology is adapted from the Biopharma ontologies of the Industrial Ontologies Foundry (IOF). A batch follows a recipe and is carried out as process steps. Each step runs on equipment, consumes and produces material lots, and carries measurements of attributes, which are linked to each other by known impacts. Deviations are raised on a batch or a step and point to their root causes; CAPAs address deviations and cover steps and equipment.

The deviation and CAPA concepts come from an IOF module that is still provisional, so their reference definitions may change in later IOF releases.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Batch` | One execution of a master recipe that makes a finite quantity of material: a drug-substance batch, or a preparation batch for a medium or buffer lot used by later batches. |
| `Recipe` | Approved instructions for making one product or intermediate: the ordered operations, the equipment they need and the parameter ranges to hold. |
| `ProcessStep` | One recipe operation as carried out within one batch, such as production culture or Protein A capture: a unit operation occurrence. |
| `Equipment` | A piece of equipment identified by its asset tag: a bioreactor, centrifuge, chromatography system or column, filtration skid, vessel or analytical instrument. |
| `Material` | One lot of material at the site: a bought-in raw material or consumable, a working cell bank lot, or an intermediate or product lot made by a step. |
| `Attribute` | A variable monitored or controlled during process steps, or a property of the material they make, with its acceptable range: process parameters, quality attributes, material attributes and performance indicators. |
| `Deviation` | A recorded departure from an approved instruction, specification or parameter range, which must be investigated. |
| `CAPA` | A corrective and preventive action plan: the actions decided after investigating one or more deviations, the steps and equipment they cover, and whether they worked. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Batch` | `batchId` | String | Batch identifier from the batch record, carried by its output lots; unique at the site. |
| `Batch` | `startedAt` | Zoned datetime | When the first process step began, in UTC. |
| `Batch` | `status` | String | Quality disposition: in process, quarantined, released or rejected. |
| `Recipe` | `recipeId` | String | Identifier of the recipe version in the site's recipe management system. |
| `Recipe` | `name` | String | Name of the recipe. |
| `Recipe` | `product` | String | Product or intermediate the recipe makes, as a product code or material name. |
| `Recipe` | `version` | Integer | Approved version number, raised each time the process or its ranges change. |
| `Recipe` | `kind` | String | Level in the recipe hierarchy: general, site, master or control recipe. Batches follow master recipes. |
| `ProcessStep` | `stepId` | String | Identifier of the step occurrence, unique across batches. |
| `ProcessStep` | `name` | String | Name of the recipe operation the step carries out. |
| `ProcessStep` | `kind` | String | Type of manufacturing process, using IOF's labels where one fits (for example capture step, viral inactivation, polishing process); an open list. |
| `ProcessStep` | `sequence` | Integer | Position of the operation in the recipe, from 1. Skipped operations leave gaps, so compare positions only within one batch. |
| `Equipment` | `equipmentId` | String | Asset tag, unique at the site. |
| `Equipment` | `name` | String | Descriptive name: the equipment type and, where useful, its size. |
| `Equipment` | `kind` | String | Equipment class, using IOF's labels where one fits (for example production bioreactor, centrifuge, chromatography column); an open list. |
| `Material` | `materialId` | String | Lot number, unique at the site. |
| `Material` | `name` | String | Name of the material the lot is of, shared by every lot of that material. |
| `Material` | `materialCode` | String | Item code in the site's enterprise resource planning system, shared by every lot of the material. |
| `Material` | `kind` | String | Role in manufacturing: raw material, production consumable, process intermediate material or material product. |
| `Attribute` | `attributeId` | String | Identifier in the site's control strategy. |
| `Attribute` | `name` | String | Name of the attribute, naming the step or material it is measured on where that matters. |
| `Attribute` | `kind` | String | Classification: process parameter, critical or key process parameter, quality attribute or critical quality attribute, input or critical material attribute, performance indicator or key performance indicator. |
| `Attribute` | `unit` | String | Unit of measured values and limits, as a UCUM code (for example `Cel` for degrees Celsius). |
| `Attribute` | `lowerLimit` | Float | Lower limit of the acceptable range, in the attribute's unit; empty when only an upper limit applies. |
| `Attribute` | `upperLimit` | Float | Upper limit of the acceptable range, in the attribute's unit; empty when only a lower limit applies. |
| `Deviation` | `deviationId` | String | Identifier of the deviation record in the quality management system. |
| `Deviation` | `title` | String | Short statement of what happened, as recorded when the deviation was raised. |
| `Deviation` | `type` | String | Category from the site's deviation classification, such as equipment malfunction or process parameter excursion; an open list that differs between sites. |
| `Deviation` | `severity` | String | Risk-based classification of its potential effect on quality and patient safety: critical, major or minor. |
| `Deviation` | `occurredAt` | Zoned datetime | When the deviation occurred, or was detected if that is all that is known, in UTC. |
| `CAPA` | `capaId` | String | Identifier of the CAPA record in the quality management system. |
| `CAPA` | `title` | String | Short statement of the action the CAPA takes. |
| `CAPA` | `status` | String | Lifecycle state: open, in progress, effectiveness check, closed or cancelled. |
| `CAPA` | `openedAt` | Zoned datetime | When the CAPA was opened, in UTC. |
| `CAPA` | `closedAt` | Zoned datetime | When the CAPA was closed, in UTC; empty until then. |
| `CAPA` | `effective` | Boolean | Outcome of the effectiveness check: true if the actions worked, false if not, empty until the check is done. |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `PRESCRIBED_BY` | `Batch` → `Recipe` | The recipe version the batch was executed against. Every batch follows exactly one recipe. |
| `HAS_STEP` | `Batch` → `ProcessStep` | A process step carried out as part of the batch. A batch has one or more steps; every step belongs to exactly one batch. |
| `USES_EQUIPMENT` | `ProcessStep` → `Equipment` | A piece of equipment the step ran on. Every step uses at least one; equipment is reused across batches. |
| `CONSUMES` | `ProcessStep` → `Material` | A lot the step took in: a raw material, consumable, cell bank vial or intermediate made by an earlier step. |
| `PRODUCES` | `ProcessStep` → `Material` | A lot the step made, such as a seed culture, prepared medium, buffer or drug substance. Each lot made at the site has exactly one producing step. |
| `HAS_PARAMETER` | `ProcessStep` → `Attribute` | One measurement of the attribute taken during the step, with the value and whether it was within limits. |
| `IMPACTS` | `Attribute` → `Attribute` | A change in the first attribute is known to change the second, from process characterisation, risk assessment or prior knowledge. It says an effect exists, not its size or direction; impacts can form loops. |
| `RAISED_ON` | `Deviation` → `Batch` | The batch the deviation was raised against, when it concerns the batch as a whole, such as a release result. Every deviation is raised on exactly one batch or one step. |
| `RAISED_ON` | `Deviation` → `ProcessStep` | The step where the deviation occurred or was detected. |
| `ROOT_CAUSE` | `Deviation` → `Equipment` | A piece of equipment the investigation concluded was a root cause, or the most probable one. |
| `ROOT_CAUSE` | `Deviation` → `Material` | A lot the investigation concluded was a root cause, such as an out-of-specification raw material or consumable lot. |
| `ROOT_CAUSE` | `Deviation` → `Attribute` | An attribute the investigation concluded was a root cause, typically a parameter outside its limits. The steps where it was outside limits are the scope the cause touched. |
| `ADDRESSES` | `CAPA` → `Deviation` | A deviation the CAPA was raised to correct. Every CAPA addresses at least one; a deviation may be addressed by several CAPAs over time. |
| `APPLIES_TO` | `CAPA` → `ProcessStep` | A step the CAPA's actions cover, for example a step of an affected batch that must be assessed. |
| `APPLIES_TO` | `CAPA` → `Equipment` | A piece of equipment the CAPA's actions cover, such as a repair, recalibration or requalification. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `HAS_PARAMETER` | `measuredValue` | Float | Value measured during the step, in the attribute's unit; for a quality attribute, the result for the material the step made. |
| `HAS_PARAMETER` | `inLimit` | Boolean | Whether the value lay within the attribute's limits. False marks a process excursion, or an out-of-specification result for a quality attribute. |
