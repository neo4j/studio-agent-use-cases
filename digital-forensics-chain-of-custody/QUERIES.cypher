// # Digital Forensics Evidence Provenance — Query Guidance

// Cypher for the `digital-forensics-chain-of-custody` use case. Every query
// references only labels, relationship types and properties defined in the
// reference ontology (`ONTOLOGY.json`), and no query writes to the database.
// The queries start from an investigation, an item or a tool version, then
// follow the chain of investigative actions that links each item to the item
// it was derived from: how an exhibit was derived from a seized item, which
// exhibits descend from one item, which steps in an exhibit's provenance have
// no custody record or no authority in force, and which exhibits a tool
// version touched.

// ## Prerequisites

// - **Neo4j 5.21 or later (including Aura), Cypher 5.** The path queries use
//   quantified path patterns and the `SHORTEST k` path selector, and several
//   queries use `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries. No APOC
//   and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own case data mapped onto the
//   reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `Investigation.investigationId`,
//   `Authorization.authorizationId`, `InvestigativeAction.actionId`,
//   `Evidence.evidenceId`, `ProvenanceRecord.provenanceRecordId`,
//   `Tool.toolId` and `Person.personId` unique, so every query anchored on
//   one of them starts from an index seek.
// - **Direction of derivation.** An action ACTED_ON its input items and
//   PRODUCED its output items. Walking back towards the seized item follows
//   PRODUCED backwards, then ACTED_ON forwards; walking forward to derived
//   items does the reverse. Every derivation walk below keeps that order.
// - **Exhibits.** An exhibit is a ProvenanceRecord with an `exhibitNumber`;
//   its items are the Evidence it DOCUMENTS. Exhibit numbers are unique only
//   within an investigation, so an exhibit is always named by investigation
//   and number together.
// - **Authority in force.** An action is covered when one of its
//   investigation's Authorization nodes has `startTime` at or before the
//   action's `startTime` and an `endTime` at or after it, or no `endTime`.
// - **Variable-length bounds cannot be parameterised in Cypher.** Each walk
//   carries a literal bound of ten derivation steps. A bound that is too small
//   makes an exhibit look underived or a tool's reach look smaller than it is;
//   raise the literal if results stop at exactly the bound.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   investigation, exhibit, item or tool version they mean, or take one from
//   an earlier query's output. Do not invent identifiers.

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

// ## Investigation overview

/*
 * @name           Investigation overview
 * @description    Returns one investigation's form, status, focus and dates,
 *                 the authorities it is AUTHORIZED_BY with their windows, the
 *                 people it INVOLVES with their role, and how many actions it
 *                 INCLUDES and how many of their custody records are exhibits
 *                 (a ProvenanceRecord with an exhibitNumber).
 * @params         investigationId - The investigationId of the investigation.
 *                     Look one up by name first if the user gives a name:
 *                     MATCH (i:Investigation) RETURN i.investigationId,
 *                     i.name, i.investigationStatus.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: investigation name, investigationForm,
 *                 investigationStatus, focus, opened and closed (startTime and
 *                 endTime; closed is null while open), authorizations (a list
 *                 of maps with type, identifier, startTime and endTime, in
 *                 start order; endTime is null where the authority has no
 *                 fixed end), people (a list of "role: name" strings ordered
 *                 by role, then name), actions and exhibits.
 * @usage          The starting point for the other queries: it shows the
 *                 authority windows that Custody gaps in exhibit provenance
 *                 checks against, and a gap between two windows is where an
 *                 uncovered action can fall.
 * @tags           investigation, authorisation, people, lookup
 * @sample         Bundled sample data only: $investigationId = 'INV-0007'
 *                 (Operation Ferncastle, case, closed, stalking) returns 1 row:
 *                 search warrant SW/2025/03895 to 2025-07-19T23:59:59Z, court
 *                 order CO-2025-4927 from 2025-07-23T00:00:00Z, six people,
 *                 69 actions and 25 exhibits.
 */
MATCH (inv:Investigation {investigationId: $investigationId})
RETURN inv.name AS investigation, inv.investigationForm AS form,
       inv.investigationStatus AS status, inv.focus AS focus,
       inv.startTime AS opened, inv.endTime AS closed,
       COLLECT { MATCH (inv)-[:AUTHORIZED_BY]->(a:Authorization)
                 WITH a ORDER BY a.startTime
                 RETURN {type: a.authorizationType, identifier: a.authorizationIdentifier,
                         startTime: a.startTime, endTime: a.endTime} } AS authorizations,
       COLLECT { MATCH (inv)-[i:INVOLVES]->(p:Person)
                 WITH i, p ORDER BY i.role, p.name
                 RETURN i.role + ': ' + p.name } AS people,
       COUNT { (inv)-[:INCLUDES]->(:InvestigativeAction) } AS actions,
       COUNT { (inv)-[:INCLUDES]->(:InvestigativeAction)-[:RECORDED_IN]->(r:ProvenanceRecord)
               WHERE r.exhibitNumber IS NOT NULL } AS exhibits;

// ## Custody history of an item

/*
 * @name           Custody history of an item
 * @description    Lists every investigative action that PRODUCED one item or
 *                 ACTED_ON it, in time order: who performed it, the tool
 *                 versions it USED, the custody record it is RECORDED_IN, and
 *                 whether one of its investigation's authorities was in force
 *                 at the action's startTime.
 * @params         evidenceId - The evidenceId of the item. Take it from an
 *                     earlier query, or look one up by name and kind:
 *                     MATCH (e:Evidence) RETURN e.evidenceId, e.name,
 *                     e.kind, e.serialNumber.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per action: actionId, actionType, link (PRODUCED or
 *                 ACTED_ON), actionStatus, startTime, performedBy, tools (a
 *                 list of "name version" strings), record (the
 *                 provenanceRecordId, null where the action has no record),
 *                 recordExhibit (the exhibitNumber on that record, which
 *                 belongs to what the action produced, or null) and
 *                 authorityInForce (true or false). Ordered by startTime.
 * @usage          The chain of custody of one item as an examiner or a court
 *                 reads it: seizure, each hand-over, each check and each
 *                 derivation that used it. A false authorityInForce or a null
 *                 record is a break in that chain; use Custody gaps in exhibit
 *                 provenance to find every exhibit affected. Hand-overs and
 *                 hash checks appear here but produce no items, so they are
 *                 not part of a derivation route.
 * @tags           custody, chain of custody, item, authorisation, lookup
 * @sample         Bundled sample data only: $evidenceId = 'EV-00634' (Blue
 *                 smartphone, INV-0007) returns 5 rows: seize ACT-00492,
 *                 transfers ACT-00494 and ACT-00495, acquire ACT-00498 at
 *                 2025-07-20T10:05:00Z with authorityInForce false, and
 *                 transfer ACT-00507.
 */
MATCH (e:Evidence {evidenceId: $evidenceId})<-[link:PRODUCED|ACTED_ON]-(act:InvestigativeAction)
      <-[:INCLUDES]-(inv:Investigation)
OPTIONAL MATCH (act)-[:PERFORMED_BY]->(who:Person)
OPTIONAL MATCH (act)-[:RECORDED_IN]->(rec:ProvenanceRecord)
RETURN act.actionId AS actionId, act.actionType AS actionType, type(link) AS link,
       act.actionStatus AS actionStatus, act.startTime AS startTime, who.name AS performedBy,
       COLLECT { MATCH (act)-[:USED]->(t:Tool)
                 WITH t ORDER BY t.name, t.version
                 RETURN t.name + ' ' + t.version } AS tools,
       rec.provenanceRecordId AS record, rec.exhibitNumber AS recordExhibit,
       EXISTS { MATCH (inv)-[:AUTHORIZED_BY]->(a:Authorization)
                WHERE a.startTime <= act.startTime
                  AND (a.endTime IS NULL OR act.startTime <= a.endTime) } AS authorityInForce
ORDER BY startTime, actionId;

// ## Tool versions in use

/*
 * @name           Tool versions in use
 * @description    Lists every tool version with how many actions USED it,
 *                 across how many investigations, how many items those actions
 *                 PRODUCED, and the first and last action startTime.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per Tool: toolId, tool name, version, toolType,
 *                 actions, investigations, itemsProduced, firstUsed and
 *                 lastUsed (null for a version no action used). Ordered by
 *                 tool name, then version as text.
 * @usage          Use to find the toolId of a version the user names before
 *                 running Exhibits exposed to a tool version, and to see which
 *                 versions are still in use. Hash verifiers produce no items,
 *                 so their itemsProduced is 0 by design.
 * @tags           tool, version, usage, aggregation
 * @sample         Bundled sample data only: returns 25 rows; Gravelpit Carver
 *                 2.4.0 (TL-012) has 3 actions in 3 investigations and 18
 *                 items produced, and the three Tallyreed Hash versions
 *                 produce 0 items.
 */
MATCH (t:Tool)
OPTIONAL MATCH (t)<-[:USED]-(act:InvestigativeAction)<-[:INCLUDES]-(inv:Investigation)
WITH t, count(DISTINCT act) AS actions, count(DISTINCT inv) AS investigations,
     min(act.startTime) AS firstUsed, max(act.startTime) AS lastUsed
RETURN t.toolId AS toolId, t.name AS tool, t.version AS version, t.toolType AS toolType,
       actions, investigations,
       COUNT { (t)<-[:USED]-(:InvestigativeAction)-[:PRODUCED]->(:Evidence) } AS itemsProduced,
       firstUsed, lastUsed
ORDER BY tool, version;

// ## Provenance of an exhibit

/*
 * @name           Provenance of an exhibit
 * @description    For each item an exhibit DOCUMENTS, walks its derivation
 *                 back to the seized item it descends from: PRODUCED backwards
 *                 to the action that made it, ACTED_ON forwards to that
 *                 action's input, repeated for at most ten derivation steps,
 *                 until it reaches an item whose producing action acted on no
 *                 item (the seizure that brought it into custody). Returns
 *                 every such route with the people and tool versions behind
 *                 each action on it.
 * @params         investigationId - The investigationId the exhibit belongs
 *                     to.
 *                 exhibitNumber - The exhibitNumber as written on the custody
 *                     record. Exhibit numbers repeat across investigations,
 *                     so both parameters are needed. List an investigation's
 *                     exhibits with MATCH (:Investigation {investigationId:
 *                     $investigationId})-[:INCLUDES]->(:InvestigativeAction)
 *                     -[:RECORDED_IN]->(r:ProvenanceRecord) WHERE
 *                     r.exhibitNumber IS NOT NULL RETURN r.exhibitNumber.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per item and route: evidenceId and item name, the
 *                 rootEvidenceId and rootItem it descends from, actions (the
 *                 number of actions on the route, the seizure included),
 *                 actionTypes and performedBy (one entry per action, from the
 *                 seizure forwards), tools (the distinct "name version"
 *                 strings used on the route), handling (the PERFORMED_BY and
 *                 USED links of those actions, as paths, so people and tools
 *                 can be drawn with the route) and p, the route itself from
 *                 the item back to the seizure, for display. Ordered by item,
 *                 then longest route first.
 * @usage          Answers "which actions, people and tools lie between the
 *                 seized device and this exhibit?" — the question an
 *                 examiner's statement or a defence challenge turns on. An
 *                 item built from several inputs, such as a report, has one
 *                 route per input chain, so several rows. The walk is bounded
 *                 at ten derivation steps: a longer chain, or one whose
 *                 earliest item has no recorded producing action, returns no
 *                 route for that item; check it with Custody history of an
 *                 item. Hand-overs are not on the route; they belong to each
 *                 item's custody history.
 * @tags           provenance, exhibit, derivation, chain of custody, path
 * @sample         Bundled sample data only: $investigationId = 'INV-0003',
 *                 $exhibitNumber = '1-1-1' returns 1 row: EV-00204 (Chat
 *                 messages from recovered database) from root EV-00195
 *                 (Silver 14-inch laptop), 4 actions — seize, acquire, carve,
 *                 parse — with tools Corbelstone SQLite Reader 3.3, Gravelpit
 *                 Carver 2.3.2 and Kerfline Imager 3.2.0.
 */
MATCH (:Investigation {investigationId: $investigationId})-[:INCLUDES]->(:InvestigativeAction)
      -[:RECORDED_IN]->(:ProvenanceRecord {exhibitNumber: $exhibitNumber})-[:DOCUMENTS]->(item:Evidence)
MATCH p = (item) (()<-[:PRODUCED]-(:InvestigativeAction)-[:ACTED_ON]->()){0,10}
          (root:Evidence)<-[:PRODUCED]-(origin:InvestigativeAction)
WITH item, root, origin, p
WHERE NOT EXISTS { (origin)-[:ACTED_ON]->(:Evidence) }
WITH item, root, p, reverse([n IN nodes(p) WHERE n:InvestigativeAction]) AS steps
RETURN item.evidenceId AS evidenceId, item.name AS item,
       root.evidenceId AS rootEvidenceId, root.name AS rootItem,
       size(steps) AS actions,
       [a IN steps | a.actionType] AS actionTypes,
       [a IN steps | head([(a)-[:PERFORMED_BY]->(per:Person) | per.name])] AS performedBy,
       COLLECT { UNWIND steps AS a
                 MATCH (a)-[:USED]->(t:Tool)
                 WITH DISTINCT t ORDER BY t.name, t.version
                 RETURN t.name + ' ' + t.version } AS tools,
       COLLECT { UNWIND steps AS a
                 MATCH h = (a)-[:PERFORMED_BY|USED]->()
                 RETURN h } AS handling,
       p
ORDER BY evidenceId, actions DESC, rootEvidenceId;

// ## Exhibits derived from an item

/*
 * @name           Exhibits derived from an item
 * @description    From one item, follows derivation forwards — ACTED_ON
 *                 backwards to an action that used the item, PRODUCED forwards
 *                 to its output — for one to ten steps, and returns every
 *                 exhibit whose items are reached, with the fewest steps to
 *                 it and that route.
 * @params         evidenceId - The evidenceId of the item, usually a seized
 *                     device or storage medium. Take it from the
 *                     rootEvidenceId of Provenance of an exhibit, or look one
 *                     up by name as in Custody history of an item.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exhibit reached: investigationId,
 *                 exhibitNumber, items (how many of the exhibit's items
 *                 descend from the anchor), steps (the fewest actions between
 *                 the anchor and one of them), actionTypes along that route,
 *                 and p, that route, for display. Ordered by steps, then
 *                 exhibitNumber.
 * @usage          Answers "if this item is excluded — its seizure ruled
 *                 unlawful, its image found corrupt — which exhibits fall with
 *                 it?" Each derived item is found once, by its shortest route;
 *                 other routes to the same exhibit are not listed. The walk is
 *                 bounded at ten steps: too small a bound drops deep exhibits
 *                 from the answer.
 * @tags           derivation, exhibit, dependency, impact, path
 * @sample         Bundled sample data only: $evidenceId = 'EV-00195' (Silver
 *                 14-inch laptop, INV-0003) returns 4 rows: exhibit 1-1 in 1
 *                 step, 1-1-2 in 2, 1-1-1 and R1 in 3.
 */
MATCH (src:Evidence {evidenceId: $evidenceId})
MATCH p = SHORTEST 1 (src) ((:Evidence)<-[:ACTED_ON]-(:InvestigativeAction)-[:PRODUCED]->(:Evidence)){1,10}
          (d:Evidence)
MATCH (d)<-[:DOCUMENTS]-(rec:ProvenanceRecord)<-[:RECORDED_IN]-(:InvestigativeAction)<-[:INCLUDES]-(inv:Investigation)
WHERE rec.exhibitNumber IS NOT NULL
WITH inv, rec, d, p ORDER BY length(p), d.evidenceId
WITH inv, rec, count(DISTINCT d) AS items, min(length(p)) / 2 AS steps, collect(p)[0] AS p
RETURN inv.investigationId AS investigationId, rec.exhibitNumber AS exhibitNumber,
       items, steps,
       [n IN nodes(p) WHERE n:InvestigativeAction | n.actionType] AS actionTypes, p
ORDER BY steps, exhibitNumber;

// ## Custody gaps in exhibit provenance

/*
 * @name           Custody gaps in exhibit provenance
 * @description    For every exhibit, walks each of its items back along its
 *                 derivation (PRODUCED backwards, ACTED_ON forwards, at most
 *                 ten steps) and checks every action on the way, the seizure
 *                 included: an action with no ProvenanceRecord it is
 *                 RECORDED_IN, or one whose startTime falls inside none of its
 *                 own investigation's Authorization windows, is a gap.
 *                 Returns one row per exhibit and gap.
 * @params         limit - Number of rows to return. Start at 50.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exhibit and gap action: investigationId,
 *                 exhibitNumber, actionId, actionType and startTime of the
 *                 gap, gap ("no provenance record", "no authorisation in
 *                 force", or both), items (how many of the exhibit's items
 *                 have the gap on their route), stepsBack (the fewest actions
 *                 from an exhibit item back to the gap, 1 when the gap
 *                 produced the item itself), and p, the route from an item to
 *                 the gap, for display. Ordered by investigation, exhibit,
 *                 then stepsBack.
 * @usage          The admissibility check: one gap taints every exhibit
 *                 derived through it, so a single late or unrecorded step can
 *                 return several rows. Only derivation steps are checked;
 *                 hand-overs and hash checks are not on a derivation route,
 *                 so check them with Custody history of an item. The walk is
 *                 bounded at ten derivation steps: a gap further back than
 *                 that is missed. An empty result means no gap within the
 *                 bound.
 * @tags           custody gap, authorisation, admissibility, provenance, path
 * @sample         Bundled sample data only: $limit = 50 returns 4 rows: three
 *                 INV-0007 exhibits (1-1, 1-1-1, R1) tainted by acquire
 *                 ACT-00498 with no authorisation in force, 1, 2 and 3 steps
 *                 back, and INV-0011 exhibit 4-1-1 behind carve ACT-00857
 *                 with no provenance record, 2 steps back.
 */
MATCH (inv:Investigation)-[:INCLUDES]->(:InvestigativeAction)-[:RECORDED_IN]->(rec:ProvenanceRecord)
      -[:DOCUMENTS]->(item:Evidence)
WHERE rec.exhibitNumber IS NOT NULL
MATCH p = SHORTEST 1 (item) (()<-[:PRODUCED]-(:InvestigativeAction)-[:ACTED_ON]->()){0,10}
          (:Evidence)<-[:PRODUCED]-(step:InvestigativeAction)
WITH inv, rec, item, step, p
MATCH (stepInv:Investigation)-[:INCLUDES]->(step)
WITH inv, rec, item, step, p,
     NOT EXISTS { (step)-[:RECORDED_IN]->(:ProvenanceRecord) } AS noRecord,
     NOT EXISTS { MATCH (stepInv)-[:AUTHORIZED_BY]->(a:Authorization)
                  WHERE a.startTime <= step.startTime
                    AND (a.endTime IS NULL OR step.startTime <= a.endTime) } AS noAuthority
WHERE noRecord OR noAuthority
WITH inv, rec, step, noRecord, noAuthority, item, p ORDER BY length(p), item.evidenceId
WITH inv, rec, step, noRecord, noAuthority,
     count(DISTINCT item) AS items, (min(length(p)) + 1) / 2 AS stepsBack, collect(p)[0] AS p
RETURN inv.investigationId AS investigationId, rec.exhibitNumber AS exhibitNumber,
       step.actionId AS actionId, step.actionType AS actionType, step.startTime AS startTime,
       CASE WHEN noRecord AND noAuthority THEN 'no provenance record; no authorisation in force'
            WHEN noRecord THEN 'no provenance record'
            ELSE 'no authorisation in force' END AS gap,
       items, stepsBack, p
ORDER BY investigationId, exhibitNumber, stepsBack
LIMIT $limit;

// ## Exhibits exposed to a tool version

/*
 * @name           Exhibits exposed to a tool version
 * @description    From one tool version, takes every item an action that
 *                 USED it PRODUCED, then follows derivation forwards from
 *                 those items — ACTED_ON backwards, PRODUCED forwards — for up
 *                 to ten more steps, and returns every exhibit whose items are
 *                 reached: directly, when the tool's own action produced
 *                 them, or downstream.
 * @params         toolId - The toolId of the tool version. Tool names repeat
 *                     across versions; find the right one with Tool versions
 *                     in use.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exhibit reached: investigationId, investigation
 *                 name, exhibitNumber, items (how many of its items the tool
 *                 reaches), steps (the fewest actions from the tool's action
 *                 to one of them, that action included), direct (true when
 *                 steps is 1), actionTypes along that route, and p, the route
 *                 from the tool, for display. Ordered by steps, then
 *                 investigation and exhibit.
 * @usage          Answers "a tool version has been found faulty: which
 *                 exhibits did it touch, directly or downstream, and must be
 *                 re-examined?" Items the tool only read, such as an image it
 *                 checked or a device it imaged, are not counted, because the
 *                 fault can only enter through what the tool produced. Each
 *                 item is reached once, by its shortest route. The walk is
 *                 bounded at ten steps after the tool's own action: too small
 *                 a bound under-reports the downstream reach.
 * @tags           tool, exposure, dependency, impact, path
 * @sample         Bundled sample data only: $toolId = 'TL-012' (Gravelpit
 *                 Carver 2.4.0) returns 4 rows: INV-0009 exhibit 3-1-1
 *                 directly (6 items), INV-0005 2-1-1 and INV-0009 3-1-2 at 2
 *                 steps, and INV-0005 R1 at 3 steps.
 */
MATCH (t:Tool {toolId: $toolId})
MATCH p = SHORTEST 1 (t)<-[:USED]-(:InvestigativeAction)-[:PRODUCED]->(:Evidence)
          ((:Evidence)<-[:ACTED_ON]-(:InvestigativeAction)-[:PRODUCED]->(:Evidence)){0,10}
          (d:Evidence)
MATCH (d)<-[:DOCUMENTS]-(rec:ProvenanceRecord)<-[:RECORDED_IN]-(:InvestigativeAction)<-[:INCLUDES]-(inv:Investigation)
WHERE rec.exhibitNumber IS NOT NULL
WITH inv, rec, d, p ORDER BY length(p), d.evidenceId
WITH inv, rec, count(DISTINCT d) AS items, min(length(p)) / 2 AS steps, collect(p)[0] AS p
RETURN inv.investigationId AS investigationId, inv.name AS investigation,
       rec.exhibitNumber AS exhibitNumber, items, steps, steps = 1 AS direct,
       [n IN nodes(p) WHERE n:InvestigativeAction | n.actionType] AS actionTypes, p
ORDER BY steps, investigationId, exhibitNumber;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT investigationId_Investigation_key IF NOT EXISTS FOR (n:Investigation) REQUIRE (n.investigationId) IS NODE KEY;
CREATE CONSTRAINT authorizationId_Authorization_key IF NOT EXISTS FOR (n:Authorization) REQUIRE (n.authorizationId) IS NODE KEY;
CREATE CONSTRAINT actionId_InvestigativeAction_key IF NOT EXISTS FOR (n:InvestigativeAction) REQUIRE (n.actionId) IS NODE KEY;
CREATE CONSTRAINT evidenceId_Evidence_key IF NOT EXISTS FOR (n:Evidence) REQUIRE (n.evidenceId) IS NODE KEY;
CREATE CONSTRAINT provenanceRecordId_ProvenanceRecord_key IF NOT EXISTS FOR (n:ProvenanceRecord) REQUIRE (n.provenanceRecordId) IS NODE KEY;
CREATE CONSTRAINT toolId_Tool_key IF NOT EXISTS FOR (n:Tool) REQUIRE (n.toolId) IS NODE KEY;
CREATE CONSTRAINT personId_Person_key IF NOT EXISTS FOR (n:Person) REQUIRE (n.personId) IS NODE KEY;
