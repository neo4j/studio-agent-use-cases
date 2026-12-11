// # Biopharma Deviation Root Cause and CAPA — Query Guidance

// Cypher for the `biopharma-batch-deviation-capa` use case. Every query
// references only labels, relationship types and properties defined in the
// reference ontology (`ONTOLOGY.json`), and no query writes to the database.
// The queries start from one deviation and widen out: the context of a
// deviation, parameter excursions nobody raised a deviation for, root causes
// that came back after a CAPA closed, the critical quality attributes a
// parameter can reach, the later batches a batch's output lots went into,
// what the batches with one kind of deviation share upstream, and the steps
// and equipment a CAPA's root cause touched but the CAPA does not cover.

// ## Prerequisites

// - **Neo4j 5.23 or later (including Aura), Cypher 5.** The path queries use
//   quantified path patterns and the `SHORTEST 1` path selector; two queries
//   use `COLLECT {}` subqueries and one a `CALL (…) {}` subquery with
//   `UNION`. No APOC and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own batch, quality and
//   equipment records mapped onto the reference ontology. No `SETUP.md`
//   statements are needed.
// - The node keys in `ONTOLOGY.json` make `Batch.batchId`,
//   `ProcessStep.stepId`, `Equipment.equipmentId`, `Material.materialId`,
//   `Attribute.attributeId`, `Recipe.recipeId`, `Deviation.deviationId` and
//   `CAPA.capaId` unique, so every query anchored on one starts from an
//   index seek.
// - **A deviation is raised on a batch or on one of its steps.** Queries that
//   need the batch take the batch itself, or the batch that `HAS_STEP` the
//   step, from the one `RAISED_ON` relationship.
// - **Excursions come from `HAS_PARAMETER.inLimit = false`**: the measured
//   value lay outside the attribute's `lowerLimit`–`upperLimit` range.
// - **Variable-length bounds cannot be parameterised in Cypher.** Each walk
//   carries a literal bound: four `IMPACTS` hops, six material hand-overs. A
//   bound that is too small makes a reachable attribute or batch look
//   unreachable; raise the literal if results stop at exactly the bound.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   deviation, batch or attribute they mean, or take one from an earlier
//   query's output. Do not invent identifiers.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the
// user's database differs — their own ontology, a modified one, or a database
// that predates this package — the queries are patterns to rebuild, not
// Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`)
//    rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no
//    counterpart means the pattern below it has no analogue — say so rather
//    than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe
//    what the rewritten query actually does.

// ## Deviation context

/*
 * @name           Deviation context
 * @description    Returns one deviation with the batch it concerns (the batch
 *                 it is RAISED_ON, or the batch that HAS_STEP the step it is
 *                 RAISED_ON), that batch's status and product, the step name
 *                 when it was raised on a step, the root causes its
 *                 investigation recorded, and the CAPAs that address it.
 * @params         deviationId - The deviationId of the deviation. Find
 *                     candidates first if the user describes one:
 *                     MATCH (d:Deviation) RETURN d.deviationId, d.title,
 *                     d.type, d.occurredAt ORDER BY d.occurredAt DESC.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: deviationId, title, type, severity, occurredAt,
 *                 batchId, batchStatus, product, step (null when raised on the
 *                 batch), rootCauses (label, identifier and name of each
 *                 ROOT_CAUSE target; empty while the investigation is open)
 *                 and capas (capaId with status).
 * @usage          The starting point for an investigation: it names the batch
 *                 to pass to the genealogy query, the type to pass to the
 *                 shared-upstream query and the CAPAs to check for reach.
 * @tags           deviation, batch, root cause, CAPA, lookup
 * @sample         Bundled sample data only: $deviationId = 'DEV-26-0013'
 *                 returns 1 row: batch DS26-025 (rejected, XB-217), raised on
 *                 the batch, root cause Equipment PA-03, addressed by
 *                 CAPA-26-010 (in progress).
 */
MATCH (d:Deviation {deviationId: $deviationId})-[:RAISED_ON]->(t)
OPTIONAL MATCH (sb:Batch)-[:HAS_STEP]->(t)
WITH d, t, coalesce(sb, t) AS b
OPTIONAL MATCH (b)-[:PRESCRIBED_BY]->(r:Recipe)
RETURN d.deviationId AS deviationId, d.title AS title, d.type AS type,
       d.severity AS severity, d.occurredAt AS occurredAt,
       b.batchId AS batchId, b.status AS batchStatus, r.product AS product,
       CASE WHEN t:ProcessStep THEN t.name END AS step,
       COLLECT { MATCH (d)-[:ROOT_CAUSE]->(x)
                 RETURN labels(x)[0] + ' ' + coalesce(x.equipmentId, x.materialId, x.attributeId)
                        + ': ' + x.name } AS rootCauses,
       COLLECT { MATCH (c:CAPA)-[:ADDRESSES]->(d)
                 RETURN c.capaId + ' (' + c.status + ')' } AS capas;

// ## Critical process parameter excursions with no deviation

/*
 * @name           Critical process parameter excursions with no deviation
 * @description    Finds measurements outside limits (HAS_PARAMETER.inLimit =
 *                 false) of attributes of the given kinds where no deviation
 *                 is RAISED_ON the step or on its batch: excursions the
 *                 quality system may never have investigated.
 * @params         kinds - List of Attribute.kind values whose excursions
 *                     should each have a deviation. Start with
 *                     ['critical process parameter'], the kind whose
 *                     excursions put a critical quality attribute at risk;
 *                     add 'critical quality attribute' or 'critical material
 *                     attribute' to widen the sweep.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unreported excursion: batchId, stepId, step
 *                 name, attribute, kind, measured value, lowerLimit,
 *                 upperLimit, unit, the equipment the step used, and when the
 *                 batch started; oldest batch first.
 * @usage          A deviation raised on another step of the same batch does
 *                 not count as reporting the excursion, so a batch with an
 *                 unrelated deviation still shows its unreported excursions;
 *                 a deviation raised on the batch as a whole does count. Read
 *                 each row against the batch record before calling it a gap.
 * @tags           excursion, critical process parameter, deviation, compliance
 * @sample         Bundled sample data only:
 *                 $kinds = ['critical process parameter'] returns 4 rows:
 *                 DS25-038 (AEX load conductivity), DS25-077 (production
 *                 culture temperature on BR-104), DS25-082 (CEX elution
 *                 conductivity) and DS26-013 (viral inactivation hold time).
 */
MATCH (b:Batch)-[:HAS_STEP]->(s:ProcessStep)-[m:HAS_PARAMETER]->(a:Attribute)
WHERE a.kind IN $kinds AND m.inLimit = false
  AND NOT EXISTS { (:Deviation)-[:RAISED_ON]->(s) }
  AND NOT EXISTS { (:Deviation)-[:RAISED_ON]->(b) }
RETURN b.batchId AS batchId, s.stepId AS stepId, s.name AS step,
       a.name AS attribute, a.kind AS kind, m.measuredValue AS measured,
       a.lowerLimit AS lowerLimit, a.upperLimit AS upperLimit, a.unit AS unit,
       [(s)-[:USES_EQUIPMENT]->(e:Equipment) | e.equipmentId] AS equipment,
       b.startedAt AS batchStarted
ORDER BY batchStarted, stepId;

// ## Root causes that recurred after a closed CAPA

/*
 * @name           Root causes that recurred after a closed CAPA
 * @description    Finds closed CAPAs whose addressed deviation has a root
 *                 cause that is also the ROOT_CAUSE of a deviation occurring
 *                 after the CAPA's closedAt: the cause came back, whatever the
 *                 effectiveness check said.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per closed CAPA and later deviation: causeType
 *                 (Equipment, Material or Attribute), causeId, cause name,
 *                 capaId, capaClosed, markedEffective (the CAPA's effective
 *                 flag), the deviation it addressed, the recurrence and when it
 *                 occurred, timeAfterClosure (whole days, as a duration), and
 *                 laterCapas (CAPAs that address the recurrence); earliest
 *                 recurrence first.
 * @usage          A row with markedEffective true is the strongest signal: the
 *                 check passed and the cause returned. Only recorded root
 *                 causes are compared, so recurrences still under
 *                 investigation do not appear until their root cause is set.
 * @tags           CAPA, effectiveness, recurrence, root cause
 * @sample         Bundled sample data only: returns 1 row: equipment CF-02,
 *                 CAPA-25-002 closed and marked effective, recurred as
 *                 DEV-25-0012 about 86 days later, addressed by CAPA-25-008.
 */
MATCH (c:CAPA {status: 'closed'})-[:ADDRESSES]->(d1:Deviation)-[:ROOT_CAUSE]->(x)<-[:ROOT_CAUSE]-(d2:Deviation)
WHERE d2.occurredAt > c.closedAt
RETURN labels(x)[0] AS causeType,
       coalesce(x.equipmentId, x.materialId, x.attributeId) AS causeId, x.name AS cause,
       c.capaId AS capaId, c.closedAt AS capaClosed, c.effective AS markedEffective,
       d1.deviationId AS addressed, d2.deviationId AS recurrence, d2.occurredAt AS recurredAt,
       duration.inDays(c.closedAt, d2.occurredAt) AS timeAfterClosure,
       COLLECT { MATCH (c2:CAPA)-[:ADDRESSES]->(d2) RETURN c2.capaId } AS laterCapas
ORDER BY recurredAt, capaId;

// ## Critical quality attributes a parameter can affect

/*
 * @name           Critical quality attributes a parameter can affect
 * @description    Follows known IMPACTS links forward from one attribute,
 *                 usually a process parameter that went outside its limits,
 *                 and returns each critical quality attribute it can reach in
 *                 one to four hops, with the shortest chain of intermediate
 *                 attributes to it.
 * @params         attributeId - The attributeId of the starting attribute,
 *                     for example one from the excursion query or a
 *                     deviation's root cause.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per critical quality attribute reached: cqaId, cqa
 *                 name, hops, chain (attribute names from the start to the
 *                 CQA) and p, the chain itself, for display.
 * @usage          IMPACTS says an effect is known, not its size or direction,
 *                 so a row is a candidate impact to assess, not a confirmed
 *                 one. SHORTEST 1 finds each reachable CQA once, along its
 *                 fewest-hop chain, so loops between attributes do not
 *                 multiply rows. The bound of four hops is a literal: a CQA
 *                 further away is reported as unreachable; raise it if the
 *                 control strategy has longer chains.
 * @tags           impact, critical quality attribute, control strategy, dependency, path
 * @sample         Bundled sample data only: $attributeId = 'ATT-011'
 *                 (production culture temperature) returns 1 row:
 *                 galactosylated glycoforms in 3 hops, through specific
 *                 growth rate and ammonium concentration.
 */
MATCH p = SHORTEST 1 (a:Attribute {attributeId: $attributeId})-[:IMPACTS]->{1,4}(q:Attribute {kind: 'critical quality attribute'})
RETURN q.attributeId AS cqaId, q.name AS cqa, length(p) AS hops,
       [n IN nodes(p) | n.name] AS chain, p
ORDER BY hops, cqa;

// ## Later batches that received a batch's output lots

/*
 * @name           Later batches that received a batch's output lots
 * @description    Follows material forward from one batch: a step of the
 *                 batch PRODUCES a lot, a step of another batch CONSUMES it,
 *                 and so on for up to six hand-overs, returning every other
 *                 batch at the site the batch's output reached, such as the
 *                 batches a prepared-medium lot fed or the batches seeded
 *                 from its seed culture.
 * @params         batchId - The batchId of the batch to trace forward from.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per later batch: batchId, status, generations (the
 *                 number of lots handed over on the shortest route), lots
 *                 (their materialIds in order) and p, the route itself, for
 *                 display.
 * @usage          Genealogy within the site only: a lot that leaves the site
 *                 has no consuming step here, so distribution is not traced.
 *                 The walk enumerates routes in the direction material
 *                 flows, which stays small because a lot feeds a bounded
 *                 number of steps; the bound of six hand-overs is a literal,
 *                 and a batch further downstream is reported as unreached.
 *                 A lot consumed by a later step of the same batch is
 *                 followed but that batch is not returned.
 * @tags           genealogy, material lot, batch, traceability, route, path
 * @sample         Bundled sample data only: $batchId = 'DS25-014' returns 4
 *                 rows: DS25-015, DS25-016, DS25-017 and DS25-019 at 1 to 4
 *                 generations, each through the previous batch's seed
 *                 culture.
 */
MATCH p = (b0:Batch {batchId: $batchId})-[:HAS_STEP]->(:ProcessStep)
          ((:ProcessStep)-[:PRODUCES]->(:Material)<-[:CONSUMES]-(:ProcessStep)){1,6}
          (:ProcessStep)<-[:HAS_STEP]-(later:Batch)
WHERE later <> b0
WITH later, p, size([n IN nodes(p) WHERE n:Material]) AS generations
ORDER BY generations
WITH later, collect(p)[0] AS p, min(generations) AS generations
RETURN later.batchId AS batchId, later.status AS status, generations,
       [n IN nodes(p) WHERE n:Material | n.materialId] AS lots, p
ORDER BY generations, batchId;

// ## Shared upstream elements of deviating batches

/*
 * @name           Shared upstream elements of deviating batches
 * @description    Takes every batch with a deviation of the given type and
 *                 finds what their steps share upstream: equipment they
 *                 USES_EQUIPMENT, material lots they CONSUMES, and parameter
 *                 or material-attribute excursions (HAS_PARAMETER with
 *                 inLimit = false). Each shared element is compared with how
 *                 many batches used it in all, so an element every batch
 *                 uses ranks below one that the deviating batches
 *                 concentrate on.
 * @params         deviationType - The Deviation.type to investigate.
 *                 minShare - Fraction of the deviating batches an element
 *                     must be shared by, from 0 to 1. Start at 1.0, the
 *                     common-cause question of what every deviating batch has
 *                     in common; lower it towards 0.6 when the deviation type
 *                     may group more than one cause.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per shared element: elementType (Equipment,
 *                 Material or Attribute), elementId, name, deviatingBatches
 *                 (how many of the deviating batches share it), ofDeviating,
 *                 batchesUsing (all batches that used it or had the
 *                 excursion), concentration (deviatingBatches / batchesUsing),
 *                 citedAsRootCause (deviations of this type already naming it
 *                 as ROOT_CAUSE) and paths, the subgraph from each deviating
 *                 batch to the element, for display; highest concentration
 *                 first.
 * @usage          Quality attribute excursions are left out because they are
 *                 the symptom, not an upstream cause. A shared element is a
 *                 lead for the investigation, not a root cause: a high
 *                 concentration over few batches can be chance. Compare the
 *                 rows with citedAsRootCause to see what the investigations
 *                 have already settled on.
 * @tags           root cause, common cause, equipment, material lot, dependency, subgraph
 * @sample         Bundled sample data only:
 *                 $deviationType = 'high aggregate level', $minShare = 1.0
 *                 returns 3 rows: prepared-medium lot
 *                 PM26-03 (5 of the 5 deviating batches, 8 batches in all),
 *                 column PA-03 (5, of 23; cited by 2) and cell bank lot
 *                 WCB217-L02 (5, of 81).
 */
MATCH (d:Deviation {type: $deviationType})-[:RAISED_ON]->(t)
OPTIONAL MATCH (sb:Batch)-[:HAS_STEP]->(t)
WITH collect(DISTINCT coalesce(sb, t)) AS deviating
UNWIND deviating AS b
MATCH p = (b)-[:HAS_STEP]->(:ProcessStep)-[r:USES_EQUIPMENT|CONSUMES|HAS_PARAMETER]->(u)
WHERE NOT r:HAS_PARAMETER
   OR (r.inLimit = false AND u.kind IN ['process parameter', 'critical process parameter',
       'key process parameter', 'input material attribute', 'critical material attribute'])
WITH deviating, u, collect(DISTINCT b) AS sharedBy, collect(p) AS paths
WHERE size(sharedBy) >= $minShare * size(deviating)
WITH deviating, u, sharedBy, paths,
     size(COLLECT { MATCH (o:Batch)-[:HAS_STEP]->(:ProcessStep)-[r2:USES_EQUIPMENT|CONSUMES|HAS_PARAMETER]->(u)
                    WHERE NOT r2:HAS_PARAMETER OR r2.inLimit = false
                    RETURN DISTINCT o }) AS batchesUsing
RETURN labels(u)[0] AS elementType,
       coalesce(u.equipmentId, u.materialId, u.attributeId) AS elementId,
       u.name AS name, size(sharedBy) AS deviatingBatches, size(deviating) AS ofDeviating,
       batchesUsing, round(toFloat(size(sharedBy)) / batchesUsing, 2) AS concentration,
       COUNT { (u)<-[:ROOT_CAUSE]-(:Deviation {type: $deviationType}) } AS citedAsRootCause,
       paths
ORDER BY concentration DESC, elementId;

// ## CAPA reach gaps

/*
 * @name           CAPA reach gaps
 * @description    For every CAPA that is not cancelled, follows the
 *                 deviations it ADDRESSES to their ROOT_CAUSE and on to what
 *                 that cause touched: an equipment root cause touches the
 *                 equipment itself; a material lot touches every step that
 *                 CONSUMES it; an attribute touches every step where it was
 *                 measured outside limits. Returns each touched step or piece
 *                 of equipment the CAPA does not cover, a step being covered
 *                 when the CAPA APPLIES_TO the step or to equipment the step
 *                 used.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per CAPA and uncovered target: capaId, capaStatus,
 *                 causeType, causeId, uncoveredStep (null for an equipment
 *                 root cause), uncoveredEquipment, viaDeviations (the
 *                 addressed deviations that lead there) and p, the route from
 *                 the CAPA to the uncovered target, for display; closed CAPAs
 *                 first.
 * @usage          A closed CAPA with a gap is the finding that matters: the
 *                 record says the problem is dealt with, yet the same cause
 *                 touched equipment or batches the actions never reached. An
 *                 open CAPA with gaps may simply be incomplete. Root causes
 *                 not yet recorded are not followed. On a large site, filter
 *                 to one CAPA (add c.capaId = $capaId to the first WHERE)
 *                 before showing the paths.
 * @tags           CAPA, root cause, scope, equipment, failure, path
 * @sample         Bundled sample data only: returns 3 rows: CAPA-25-011
 *                 (closed) does not cover BR-104, where production culture
 *                 temperature also went out of limit in step DS25-077-S05;
 *                 CAPA-26-014 (open) does not cover steps DS26-053-S05 and
 *                 DS26-054-S05, which consumed its root-cause feed lot.
 */
MATCH (c:CAPA)-[:ADDRESSES]->(d:Deviation)-[:ROOT_CAUSE]->(x)
WHERE c.status <> 'cancelled'
CALL (c, d, x) {
  MATCH p = (c)-[:ADDRESSES]->(d)-[:ROOT_CAUSE]->(x:Equipment)
  WHERE NOT EXISTS { (c)-[:APPLIES_TO]->(x) }
  RETURN p, null AS step, x AS equipment
  UNION
  MATCH p = (c)-[:ADDRESSES]->(d)-[:ROOT_CAUSE]->(x)<-[m:CONSUMES|HAS_PARAMETER]-(s:ProcessStep)-[:USES_EQUIPMENT]->(e:Equipment)
  WHERE (m:CONSUMES OR m.inLimit = false)
    AND NOT EXISTS { (c)-[:APPLIES_TO]->(s) }
    AND NOT EXISTS { (c)-[:APPLIES_TO]->(:Equipment)<-[:USES_EQUIPMENT]-(s) }
  RETURN p, s AS step, e AS equipment
}
WITH c, x, step, equipment, collect(d.deviationId) AS viaDeviations, collect(p)[0] AS p
RETURN c.capaId AS capaId, c.status AS capaStatus, labels(x)[0] AS causeType,
       coalesce(x.equipmentId, x.materialId, x.attributeId) AS causeId,
       step.stepId AS uncoveredStep, equipment.equipmentId AS uncoveredEquipment,
       viaDeviations, p
ORDER BY CASE capaStatus WHEN 'closed' THEN 0 ELSE 1 END, capaId, uncoveredStep, uncoveredEquipment;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT batchId_Batch_key IF NOT EXISTS FOR (n:Batch) REQUIRE (n.batchId) IS NODE KEY;
CREATE CONSTRAINT recipeId_Recipe_key IF NOT EXISTS FOR (n:Recipe) REQUIRE (n.recipeId) IS NODE KEY;
CREATE CONSTRAINT stepId_ProcessStep_key IF NOT EXISTS FOR (n:ProcessStep) REQUIRE (n.stepId) IS NODE KEY;
CREATE CONSTRAINT equipmentId_Equipment_key IF NOT EXISTS FOR (n:Equipment) REQUIRE (n.equipmentId) IS NODE KEY;
CREATE CONSTRAINT materialId_Material_key IF NOT EXISTS FOR (n:Material) REQUIRE (n.materialId) IS NODE KEY;
CREATE CONSTRAINT attributeId_Attribute_key IF NOT EXISTS FOR (n:Attribute) REQUIRE (n.attributeId) IS NODE KEY;
CREATE CONSTRAINT deviationId_Deviation_key IF NOT EXISTS FOR (n:Deviation) REQUIRE (n.deviationId) IS NODE KEY;
CREATE CONSTRAINT capaId_CAPA_key IF NOT EXISTS FOR (n:CAPA) REQUIRE (n.capaId) IS NODE KEY;
