// # Production Operations: Critical Path and Resource Dependency — Query Guidance

// Cypher for the `production-operations-critical-path` use case. Every query
// references only labels, relationship types and properties defined in the
// reference ontology (`ONTOLOGY.json`), and no query writes to the database.
// The queries start from one operations request and its segment requirements,
// then ask which resources are thin and where requirements compete for a unit,
// which chain of steps decides when a request can finish, and what an outage
// of one piece of equipment holds up downstream.

// ## Prerequisites

// - **Neo4j 5.6 or later (including Aura), Cypher 5.** The queries use `COLLECT {}`,
//   `COUNT {}` and `EXISTS {}` subqueries, label expressions and bounded
//   variable-length patterns. No APOC and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own schedule mapped onto the
//   reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `OperationsRequest.requestId`,
//   `SegmentRequirement.segmentRequirementId`, `ProcessSegment.processSegmentId`,
//   `Equipment.equipmentId`, `Person.personId`, `Material.materialId` and
//   `ResourceClass.resourceClassId` unique, so every query anchored on one of
//   them starts from an index seek.
// - **Direction of dependency.** `DEPENDS_ON` points from a segment
//   requirement to the one it waits for: the from-requirement cannot start
//   until the to-requirement has finished. Walk it backwards
//   (`<-[:DEPENDS_ON]-`) to go downstream, towards the end of the request.
// - **Open and closed.** A segment requirement whose `segmentState` is
//   Completed, Closed, Cancelled or Aborted no longer needs its resources.
//   Any other state, or none, is open, and every query that asks about
//   resources counts open requirements only.
// - **Times.** Datetime parameters are ISO 8601 strings with a time zone,
//   converted with `datetime()`. Durations are whole minutes
//   (`durationMinutes`), so a chain's length in time is the sum along it.
// - **Variable-length bounds cannot be parameterised in Cypher.** Dependency
//   walks carry the literal bound 14: `DEPENDS_ON` stays inside one request,
//   and a request is expected to have at most 15 segment requirements, so no
//   chain is longer than 14 steps. A request with more needs the literal
//   raised; a bound that is too small silently drops the end of a chain.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   request or piece of equipment they mean, or take one from an earlier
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

// ## Operations request overview

/*
 * @name           Operations request overview
 * @description    Returns the segment requirements of one operations request
 *                 in time order: the process segment each runs, its window
 *                 (earliestStartTime to latestEndTime), durationMinutes and
 *                 segmentState, the segment requirements it waits for through
 *                 DEPENDS_ON, and the equipment and people it REQUIRES.
 * @params         requestId - The requestId of the operations request. Look
 *                     one up first if the user describes the work instead:
 *                     MATCH (r:OperationsRequest) RETURN r.requestId,
 *                     r.description, r.requestState, r.startTime.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per segment requirement: the request's description,
 *                 operationsType, priority, requestState, startTime and
 *                 endTime; segmentRequirementId, processSegmentId and the
 *                 process segment's description, earliestStartTime,
 *                 latestEndTime, durationMinutes, segmentState; waitsFor (the
 *                 segmentRequirementIds it depends on), equipment
 *                 (equipmentIds) and people (names). Lists are empty where
 *                 there is nothing to list.
 * @usage          The starting point for Critical path of an operations
 *                 request and for explaining any row of the other queries. A
 *                 requirement with an empty waitsFor is where the request
 *                 starts.
 * @tags           operations request, segment requirement, lookup
 * @sample         Bundled sample data only: $requestId = 'OR-1116' (Body wash
 *                 750 mL bottle) returns 12 rows, from OR-1116-010 and
 *                 OR-1116-040 at 06:00 to OR-1116-120 on PZ-391.
 */
MATCH (r:OperationsRequest {requestId: $requestId})-[:HAS_SEGMENT_REQUIREMENT]->(sr:SegmentRequirement)-[:RUNS]->(ps:ProcessSegment)
RETURN r.description AS request, r.operationsType AS operationsType, r.priority AS priority,
       r.requestState AS requestState, r.startTime AS requestStart, r.endTime AS requestEnd,
       sr.segmentRequirementId AS segmentRequirementId, ps.processSegmentId AS processSegmentId,
       ps.description AS processSegment, sr.earliestStartTime AS earliestStartTime,
       sr.latestEndTime AS latestEndTime, sr.durationMinutes AS durationMinutes,
       sr.segmentState AS segmentState,
       COLLECT { MATCH (sr)-[:DEPENDS_ON]->(pre:SegmentRequirement)
                 RETURN pre.segmentRequirementId AS id ORDER BY id } AS waitsFor,
       COLLECT { MATCH (sr)-[:REQUIRES]->(e:Equipment)
                 RETURN e.equipmentId AS id ORDER BY id } AS equipment,
       COLLECT { MATCH (sr)-[:REQUIRES]->(pe:Person)
                 RETURN pe.name AS name ORDER BY name } AS people
ORDER BY earliestStartTime, segmentRequirementId;

// ## Material requirements in a time window

/*
 * @name           Material requirements in a time window
 * @description    Totals what open segment requirements starting in a window
 *                 need of each material, for one materialUse: the summed
 *                 quantity per unitOfMeasure, how many segment requirements
 *                 and operations requests need it, and when it is first
 *                 needed. A segment requirement counts when its
 *                 earliestStartTime falls in the window.
 * @params         windowStart - Start of the window, an ISO 8601 string with
 *                     a time zone. Start at the beginning of the period the
 *                     stores or planners are preparing for.
 *                 windowEnd - End of the window, exclusive. Start with the
 *                     period's end, such as seven days after windowStart.
 *                 materialUse - One B2MML material use value. Start with
 *                     'Consumed' for the inputs to stage; 'Produced' gives
 *                     the outputs to expect instead.
 *                 limit - Number of materials to return. Start at 10 and
 *                     raise for a full staging list.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per material and unitOfMeasure: materialId,
 *                 description, unitOfMeasure, totalQuantity (rounded to three
 *                 decimals), segmentRequirements, requests and firstNeeded.
 *                 Ordered by requests, then materialId.
 * @usage          Quantities are summed only within one unitOfMeasure; a
 *                 material stated in two units appears on two rows. The total
 *                 is what the schedule asks for, not stock on hand: compare it
 *                 with inventory before calling anything short. Closed segment
 *                 requirements are left out.
 * @tags           material, demand, staging, aggregation
 * @sample         Bundled sample data only: $windowStart =
 *                 '2026-03-10T06:00:00Z', $windowEnd = '2026-03-17T06:00:00Z',
 *                 $materialUse = 'Consumed', $limit = 10 returns 10 rows,
 *                 first PK-2072 (Stretch film, 31.85 kg across 33 requests).
 */
MATCH (r:OperationsRequest)-[:HAS_SEGMENT_REQUIREMENT]->(sr:SegmentRequirement)-[q:REQUIRES]->(m:Material)
WHERE q.materialUse = $materialUse
  AND sr.earliestStartTime >= datetime($windowStart)
  AND sr.earliestStartTime < datetime($windowEnd)
  AND NOT coalesce(sr.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted']
WITH m, q.unitOfMeasure AS unitOfMeasure, sum(q.quantity) AS totalQuantity,
     count(DISTINCT sr) AS segmentRequirements, count(DISTINCT r) AS requests,
     min(sr.earliestStartTime) AS firstNeeded
RETURN m.materialId AS materialId, m.description AS material, unitOfMeasure,
       round(totalQuantity, 3) AS totalQuantity, segmentRequirements, requests, firstNeeded
ORDER BY requests DESC, materialId
LIMIT $limit;

// ## Single-qualified resources

/*
 * @name           Single-qualified resources
 * @description    Finds the resource classes that some process segment NEEDS
 *                 but that have few members — equipment classes with few units
 *                 able to run the step, personnel classes with few people
 *                 qualified for it — with the process segments that need each
 *                 class and how many open segment requirements run those
 *                 segments.
 * @params         maxMembers - Largest member count to report. Start at 1 for
 *                     true single points of failure, then 2 for thin cover.
 *                     A class with no member at all is also returned: nothing
 *                     can run the segments that need it.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per resource class: resourceClassId, kind,
 *                 description, qualifiedMembers, members (equipmentIds or
 *                 personIds), processSegments (processSegmentIds) and
 *                 openRequirements. Ordered by fewest members, then most open
 *                 requirements.
 * @usage          A class with one member means one breakdown, absence or
 *                 lapsed certification stops every segment that needs it.
 *                 Membership is what the data records; a unit or person that
 *                 could be qualified but is not recorded as a member does not
 *                 count. Classes that no process segment needs are left out.
 * @tags           resource class, single point of failure, qualification, aggregation
 * @sample         Bundled sample data only: $maxMembers = 1 returns 4 rows —
 *                 EC-PALLET (PZ-391), EC-HSM (MX-201), EC-TLINE (TL-341) and
 *                 PC-ALLERGEN (EMP-10005).
 */
MATCH (ps:ProcessSegment)-[:NEEDS]->(c:ResourceClass)
WITH c, ps ORDER BY ps.processSegmentId
WITH c, collect(ps) AS segments
WITH c, segments,
     COLLECT { MATCH (c)<-[:MEMBER_OF]-(m:Equipment|Person)
               RETURN coalesce(m.equipmentId, m.personId) AS memberId ORDER BY memberId } AS members
WHERE size(members) <= $maxMembers
RETURN c.resourceClassId AS resourceClassId, c.kind AS kind, c.description AS resourceClass,
       size(members) AS qualifiedMembers, members,
       [s IN segments | s.processSegmentId] AS processSegments,
       COUNT { MATCH (sr:SegmentRequirement)-[:RUNS]->(s:ProcessSegment)
               WHERE s IN segments
                 AND NOT coalesce(sr.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted'] } AS openRequirements
ORDER BY qualifiedMembers, openRequirements DESC, resourceClassId;

// ## Resource contention on equipment

/*
 * @name           Resource contention on equipment
 * @description    For each piece of equipment, counts the pairs of open
 *                 segment requirements that REQUIRES it with overlapping
 *                 windows inside a horizon, and names the pairs that cannot
 *                 both fit: neither order — one starting at its
 *                 earliestStartTime and running durationMinutes, the other
 *                 starting when it finishes — ends both before their
 *                 latestEndTime.
 * @params         horizonStart - Start of the horizon, an ISO 8601 string
 *                     with a time zone. Start at now.
 *                 horizonEnd - End of the horizon. Start with the planners'
 *                     scheduling horizon, such as seven days after
 *                     horizonStart; a longer horizon finds clashes earlier
 *                     but more of them will be resolved by rescheduling.
 *                 limit - Number of pieces of equipment to return. Start at
 *                     10.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per piece of equipment with at least one
 *                 overlapping pair: equipmentId, description,
 *                 overlappingPairs, unsequenceablePairs and unsequenceable
 *                 (each pair as two segmentRequirementIds). Ordered by
 *                 unsequenceable pairs, then overlapping pairs.
 * @usage          Overlapping windows alone are normal: a window leaves room
 *                 to move. An unsequenceable pair is a real clash on its own,
 *                 before any third requirement is considered; a set of three
 *                 or more can clash while every pair fits, so treat zero as
 *                 no pairwise clash, not as a feasible schedule. Windows
 *                 that only touch (one ends when the other starts) do not
 *                 overlap.
 * @tags           equipment, contention, scheduling, aggregation
 * @sample         Bundled sample data only: $horizonStart =
 *                 '2026-03-10T06:00:00Z', $horizonEnd = '2026-03-17T06:00:00Z',
 *                 $limit = 10 returns 10 rows, first BL-303 with one
 *                 unsequenceable pair, OR-1104-080 / OR-1105-100.
 */
WITH datetime($horizonStart) AS horizonStart, datetime($horizonEnd) AS horizonEnd
MATCH (a:SegmentRequirement)-[:REQUIRES]->(e:Equipment)<-[:REQUIRES]-(b:SegmentRequirement)
WHERE a.segmentRequirementId < b.segmentRequirementId
  AND a.earliestStartTime < b.latestEndTime AND b.earliestStartTime < a.latestEndTime
  AND a.earliestStartTime < horizonEnd AND a.latestEndTime > horizonStart
  AND b.earliestStartTime < horizonEnd AND b.latestEndTime > horizonStart
  AND NOT coalesce(a.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted']
  AND NOT coalesce(b.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted']
WITH e, a, b,
     a.earliestStartTime + duration({minutes: a.durationMinutes}) AS aAlone,
     b.earliestStartTime + duration({minutes: b.durationMinutes}) AS bAlone
WITH e, a, b,
     aAlone <= a.latestEndTime
       AND (CASE WHEN b.earliestStartTime > aAlone THEN b.earliestStartTime ELSE aAlone END)
           + duration({minutes: b.durationMinutes}) <= b.latestEndTime AS aThenB,
     bAlone <= b.latestEndTime
       AND (CASE WHEN a.earliestStartTime > bAlone THEN a.earliestStartTime ELSE bAlone END)
           + duration({minutes: a.durationMinutes}) <= a.latestEndTime AS bThenA
WITH e, count(*) AS overlappingPairs,
     collect(CASE WHEN NOT aThenB AND NOT bThenA
                  THEN a.segmentRequirementId + ' / ' + b.segmentRequirementId END) AS unsequenceable
RETURN e.equipmentId AS equipmentId, e.description AS equipment, overlappingPairs,
       size(unsequenceable) AS unsequenceablePairs, unsequenceable
ORDER BY unsequenceablePairs DESC, overlappingPairs DESC, equipmentId
LIMIT $limit;

// ## Critical path of an operations request

/*
 * @name           Critical path of an operations request
 * @description    Walks every chain of DEPENDS_ON through one operations
 *                 request, from a segment requirement that waits for nothing
 *                 to one that nothing waits for, sums durationMinutes along
 *                 each, and ranks the chains: the longest is the critical
 *                 path, the chain that decides how soon the request can
 *                 finish. Each row also gives how far a chain falls short of
 *                 the critical one, and the request's slack: its window from
 *                 startTime to endTime less the critical chain.
 * @params         requestId - The requestId of the operations request.
 *                 limit - Number of chains to return. Start at 3: the
 *                     critical chain and the two nearest it show how much
 *                     float the other branches have.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per chain, longest first: rank, chainMinutes,
 *                 minutesBelowCritical, requestWindowMinutes,
 *                 requestSlackMinutes, segmentRequirements and
 *                 processSegments (descriptions) in time order, and p, the
 *                 chain itself from first step to last, for display.
 * @usage          Durations only: waiting for a busy unit, a person or a
 *                 material is not in the sum, so the critical path is the
 *                 shortest the request could take with every resource free. A
 *                 negative requestSlackMinutes means the window is too short
 *                 even then. The walk enumerates every chain, bounded at 14
 *                 steps, and relies on requests of at most 15 segment
 *                 requirements; a larger request needs the bound raised and
 *                 has more chains to rank. Chains of equal length tie in rank
 *                 order.
 * @tags           critical path, dependency, scheduling, path
 * @sample         Bundled sample data only: $requestId = 'OR-1116', $limit =
 *                 3 returns 3 rows — 745, 700 and 675 minutes; the window is
 *                 840 minutes, so the request has 95 minutes of slack.
 */
MATCH (r:OperationsRequest {requestId: $requestId})-[:HAS_SEGMENT_REQUIREMENT]->(first:SegmentRequirement)
WHERE NOT EXISTS { (first)-[:DEPENDS_ON]->(:SegmentRequirement) }
MATCH p = (first)<-[:DEPENDS_ON*0..14]-(last:SegmentRequirement)
WHERE NOT EXISTS { (last)<-[:DEPENDS_ON]-(:SegmentRequirement) }
WITH r, p, reduce(total = 0, n IN nodes(p) | total + n.durationMinutes) AS chainMinutes
ORDER BY chainMinutes DESC, length(p) DESC
WITH r, collect({p: p, minutes: chainMinutes}) AS chains
WITH r, chains, chains[0].minutes AS criticalMinutes,
     duration.inSeconds(r.startTime, r.endTime).minutes AS windowMinutes
UNWIND range(1, size(chains)) AS rank
WITH criticalMinutes, windowMinutes, rank, chains[rank - 1] AS chain
WHERE rank <= $limit
RETURN rank, chain.minutes AS chainMinutes, criticalMinutes - chain.minutes AS minutesBelowCritical,
       windowMinutes AS requestWindowMinutes, windowMinutes - criticalMinutes AS requestSlackMinutes,
       [n IN nodes(chain.p) | n.segmentRequirementId] AS segmentRequirements,
       [n IN nodes(chain.p) | head([(n)-[:RUNS]->(s:ProcessSegment) | s.description])] AS processSegments,
       chain.p AS p
ORDER BY rank;

// ## Outage propagation from a piece of equipment

/*
 * @name           Outage propagation from a piece of equipment
 * @description    Finds the open segment requirements that REQUIRES one piece
 *                 of equipment with a window overlapping an outage, and
 *                 follows DEPENDS_ON downstream from each to the end of its
 *                 operations request. Each is 'reassignable' when another
 *                 member of an equipment class its process segment NEEDS, and
 *                 the out-of-service unit is MEMBER_OF, has no open segment
 *                 requirement overlapping its window; otherwise 'delayed'.
 * @params         equipmentId - The equipmentId of the unit going out of
 *                     service.
 *                 outageStart - Start of the outage, an ISO 8601 string with
 *                     a time zone. For a breakdown, start at now.
 *                 outageEnd - Expected return to service. Take it from the
 *                     maintenance notice; a longer window reaches more
 *                     requests.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per hit segment requirement: impact, requestId,
 *                 request description, priority, requestEnd,
 *                 segmentRequirementId, processSegment, earliestStartTime,
 *                 latestEndTime, segmentState, freeAlternatives
 *                 (equipmentIds), downstreamRequirements (how many segment
 *                 requirements wait on it, directly or through others),
 *                 minutesToFinish (durations along the longest chain from it
 *                 to the end of the request), startBy (the request's endTime
 *                 less minutesToFinish), slack (a duration, from its
 *                 earliestStartTime to startBy; negative when already late),
 *                 and p, the route from the equipment through that chain to
 *                 the request, for display. Delayed first, then by priority
 *                 and start.
 * @usage          startBy is the latest the hit step can start for its request
 *                 to meet endTime with every later resource free, and slack
 *                 is how far it can slip from earliestStartTime; an outage
 *                 that holds it past startBy makes the request late. A free
 *                 alternative only has no overlapping open window: check its
 *                 condition and the people the step needs before moving work
 *                 onto it. The downstream walk is bounded at 14 steps, enough
 *                 for requests of at most 15 segment requirements.
 * @tags           outage, equipment, impact, dependency, path
 * @sample         Bundled sample data only: $equipmentId = 'MX-201',
 *                 $outageStart = '2026-03-10T06:00:00Z', $outageEnd =
 *                 '2026-03-11T06:00:00Z' returns 3 rows — OR-1096-050 and
 *                 OR-1101-050 delayed, OR-1102-040 reassignable to MX-202 to
 *                 MX-205.
 */
MATCH (e:Equipment {equipmentId: $equipmentId})<-[:REQUIRES]-(hit:SegmentRequirement)
WHERE hit.earliestStartTime < datetime($outageEnd)
  AND hit.latestEndTime > datetime($outageStart)
  AND NOT coalesce(hit.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted']
MATCH (r:OperationsRequest)-[:HAS_SEGMENT_REQUIREMENT]->(hit)-[:RUNS]->(ps:ProcessSegment)
WITH e, hit, r, ps,
     COLLECT {
       MATCH (ps)-[:NEEDS]->(c:ResourceClass)<-[:MEMBER_OF]-(e)
       MATCH (c)<-[:MEMBER_OF]-(alt:Equipment)
       WHERE alt <> e
         AND NOT EXISTS {
           MATCH (alt)<-[:REQUIRES]-(other:SegmentRequirement)
           WHERE other.earliestStartTime < hit.latestEndTime
             AND other.latestEndTime > hit.earliestStartTime
             AND NOT coalesce(other.segmentState, '') IN ['Completed', 'Closed', 'Cancelled', 'Aborted']
         }
       RETURN DISTINCT alt.equipmentId AS alternative ORDER BY alternative
     } AS freeAlternatives
MATCH p = (e)<-[:REQUIRES]-(hit)<-[:DEPENDS_ON*0..14]-(last:SegmentRequirement)<-[:HAS_SEGMENT_REQUIREMENT]-(r)
WHERE NOT EXISTS { (last)<-[:DEPENDS_ON]-(:SegmentRequirement) }
WITH hit, r, ps, freeAlternatives, p,
     reduce(total = 0, n IN [x IN nodes(p) WHERE x:SegmentRequirement] | total + n.durationMinutes) AS chainMinutes
ORDER BY chainMinutes DESC, length(p) DESC
WITH hit, r, ps, freeAlternatives, collect(p)[0] AS p, max(chainMinutes) AS minutesToFinish
WITH hit, r, ps, freeAlternatives, p, minutesToFinish,
     CASE WHEN size(freeAlternatives) > 0 THEN 'reassignable' ELSE 'delayed' END AS impact,
     size(COLLECT { MATCH (hit)<-[:DEPENDS_ON*1..14]-(d:SegmentRequirement)
                    RETURN DISTINCT d.segmentRequirementId AS id }) AS downstreamRequirements
RETURN impact, r.requestId AS requestId, r.description AS request, r.priority AS priority,
       r.endTime AS requestEnd, hit.segmentRequirementId AS segmentRequirementId,
       ps.description AS processSegment, hit.earliestStartTime AS earliestStartTime,
       hit.latestEndTime AS latestEndTime, hit.segmentState AS segmentState,
       freeAlternatives, downstreamRequirements, minutesToFinish,
       r.endTime - duration({minutes: minutesToFinish}) AS startBy,
       duration.inSeconds(hit.earliestStartTime, r.endTime - duration({minutes: minutesToFinish})) AS slack,
       p
ORDER BY CASE impact WHEN 'delayed' THEN 0 ELSE 1 END, priority, earliestStartTime;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT requestId_OperationsRequest_key IF NOT EXISTS FOR (n:OperationsRequest) REQUIRE (n.requestId) IS NODE KEY;
CREATE CONSTRAINT segmentRequirementId_SegmentRequirement_key IF NOT EXISTS FOR (n:SegmentRequirement) REQUIRE (n.segmentRequirementId) IS NODE KEY;
CREATE CONSTRAINT processSegmentId_ProcessSegment_key IF NOT EXISTS FOR (n:ProcessSegment) REQUIRE (n.processSegmentId) IS NODE KEY;
CREATE CONSTRAINT equipmentId_Equipment_key IF NOT EXISTS FOR (n:Equipment) REQUIRE (n.equipmentId) IS NODE KEY;
CREATE CONSTRAINT personId_Person_key IF NOT EXISTS FOR (n:Person) REQUIRE (n.personId) IS NODE KEY;
CREATE CONSTRAINT materialId_Material_key IF NOT EXISTS FOR (n:Material) REQUIRE (n.materialId) IS NODE KEY;
CREATE CONSTRAINT resourceClassId_ResourceClass_key IF NOT EXISTS FOR (n:ResourceClass) REQUIRE (n.resourceClassId) IS NODE KEY;
