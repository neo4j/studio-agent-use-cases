// # Engineering Traceability — Query Guidance

// Cypher for the `engineering-requirements-traceability` use case. Every query
// references only labels, relationship types and properties defined in the
// reference ontology (`ONTOLOGY.json`), and no query writes to the database.
// The queries follow the digital thread both ways: down from a requirement
// through the requirements derived from it to the design elements, parts and
// test cases that answer it, and up from a test case or a part to the
// stakeholder requirements it serves. They answer what a requirement change
// reaches, which requirements have no passing test below them, which
// stakeholder needs a failed test puts at risk, which failures nobody is
// working on, and which design elements trace to no requirement.

// ## Prerequisites

// - **Neo4j 5.23 or later (including Aura), Cypher 5.** The path queries use
//   quantified path patterns and the `SHORTEST k` path selector, Impact of a
//   requirement change uses a scoped `CALL (x) { … }` subquery, and most
//   queries use `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries. No APOC
//   and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own requirements, design, test
//   and change data mapped onto the reference ontology. No `SETUP.md`
//   statements are needed.
// - The node keys in `ONTOLOGY.json` make `Requirement.requirementId`,
//   `DesignElement.designElementId`, `Part.partId`, `TestCase.testCaseId`,
//   `TestResult.testResultId` and `ChangeRequest.changeRequestId` unique, so
//   every query anchored on one of them starts from an index seek.
// - **Direction of derivation.** `DERIVES_FROM` points from a derived
//   requirement up to the requirement it was derived from. Walking it
//   backwards fans out from a requirement to everything it flows down to;
//   walking it forwards climbs to the stakeholder requirements, the ones with
//   no outgoing `DERIVES_FROM`.
// - **Latest result.** A test case passes now if its latest `TestResult`, the
//   one with the greatest `executedAt`, has status `passed`. A test case with
//   no results has never been run and counts as not passing.
// - **Open change request.** A change request is open unless its `state` is
//   `closed` or `verified`; a change request with no state has not been
//   triaged yet and counts as open.
// - **Variable-length bounds cannot be parameterised in Cypher.** Every
//   `DERIVES_FROM` walk carries a literal bound of six steps, more than the
//   four or five levels a requirements hierarchy usually has. A bound that is
//   too small hides deep requirements; raise the literal if results stop at
//   exactly the bound.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   requirement, test case or part they mean, or take one from an earlier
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

// ## Requirement trace summary

/*
 * @name           Requirement trace summary
 * @description    Returns one requirement with its immediate trace links: the
 *                 requirements it DERIVES_FROM and those derived from it, the
 *                 design elements that SATISFY it, the test cases that
 *                 VALIDATE it with each one's latest result, and the change
 *                 requests that AFFECT it with their state.
 * @params         requirementId - The requirementId of the requirement. Look
 *                     one up by title first if the user gives a title:
 *                     MATCH (r:Requirement) WHERE toLower(r.title) CONTAINS
 *                     toLower($text) RETURN r.requirementId, r.level, r.title.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: requirementId, level, title, statement, and lists
 *                 of parent requirementIds, derived requirementIds, design
 *                 elements (id and name), test cases (id and latest status,
 *                 or 'never run') and change requests (id and state, or
 *                 'not triaged'). Empty lists where a link is missing.
 * @usage          The starting point before a walk: it shows which way a
 *                 requirement connects. An empty satisfiedBy on a component
 *                 requirement, or an empty testCases list, is a trace gap in
 *                 itself; use Unverified requirements to find them all.
 * @tags           requirement, trace, lookup
 * @sample         Bundled sample data only: $requirementId = 'SUB-0212'
 *                 (Brake control unit response time) returns 1 row — derived
 *                 from SYS-0076 and SYS-0125, derived into CMP-0006 and
 *                 CMP-0176, satisfied by DE-0166, validated by TC-0565
 *                 (passed), no change requests.
 */
MATCH (req:Requirement {requirementId: $requirementId})
RETURN req.requirementId AS requirementId, req.level AS level, req.title AS title,
       req.description AS statement,
       COLLECT { MATCH (req)-[:DERIVES_FROM]->(up:Requirement)
                 RETURN up.requirementId ORDER BY up.requirementId } AS derivesFrom,
       COLLECT { MATCH (req)<-[:DERIVES_FROM]-(down:Requirement)
                 RETURN down.requirementId ORDER BY down.requirementId } AS derivedRequirements,
       COLLECT { MATCH (req)<-[:SATISFIES]-(de:DesignElement)
                 RETURN de.designElementId + ' ' + de.name ORDER BY de.designElementId } AS satisfiedBy,
       COLLECT { MATCH (req)<-[:VALIDATES]-(tc:TestCase)
                 RETURN tc.testCaseId + ' ' + coalesce(COLLECT {
                          MATCH (tc)<-[:REPORTS_ON]-(res:TestResult)
                          RETURN res.status ORDER BY res.executedAt DESC, res.testResultId DESC LIMIT 1 }[0],
                        'never run')
                 ORDER BY tc.testCaseId } AS testCases,
       COLLECT { MATCH (req)<-[:AFFECTS]-(cr:ChangeRequest)
                 RETURN cr.changeRequestId + ' ' + coalesce(cr.state, 'not triaged')
                 ORDER BY cr.changeRequestId } AS changeRequests;

// ## Orphan design elements

/*
 * @name           Orphan design elements
 * @description    Lists design elements that SATISFY no requirement, with the
 *                 parts that realise them and the other design elements those
 *                 parts also realise.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per orphan design element: designElementId, name,
 *                 discipline, the partIds it is REALISED_BY (empty if none),
 *                 and the designElementIds that share any of those parts.
 *                 Ordered by designElementId.
 * @usage          Each orphan is either design work with no requirement behind
 *                 it (gold plating, or a requirement never written down) or a
 *                 superseded element left in the model. Shared parts matter
 *                 before cleaning up: a part that also realises a traced design
 *                 element must stay. On a large model, add a discipline filter.
 * @tags           design element, orphan, trace gap, lookup
 * @sample         Bundled sample data only: returns 4 rows — DE-0315 Trailer
 *                 lamp control software (no parts), DE-0326 Cargo area roof
 *                 hatch assembly, DE-0338 Seat heater circuit design, and
 *                 DE-0351 Brake control unit mounting bracket (superseded),
 *                 whose board PN-329339 also realises DE-0166 and DE-0270.
 */
MATCH (de:DesignElement)
WHERE NOT EXISTS { (de)-[:SATISFIES]->(:Requirement) }
RETURN de.designElementId AS designElementId, de.name AS name, de.discipline AS discipline,
       COLLECT { MATCH (de)-[:REALISED_BY]->(part:Part)
                 RETURN part.partId ORDER BY part.partId } AS parts,
       COLLECT { MATCH (de)-[:REALISED_BY]->(:Part)<-[:REALISED_BY]-(other:DesignElement)
                 WHERE other <> de
                 RETURN DISTINCT other.designElementId AS sharedWith ORDER BY sharedWith } AS partsAlsoRealise
ORDER BY designElementId;

// ## Failing tests with no open change request

/*
 * @name           Failing tests with no open change request
 * @description    Lists test cases whose latest TestResult failed and whose
 *                 latest result is AFFECTED_BY no open change request: failures
 *                 nobody is tracking. Change requests linked to the latest
 *                 result that are closed or verified are returned alongside.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per test case: testCaseId, title, the latest
 *                 testResultId and its executedAt, the requirementIds the test
 *                 case VALIDATES, and the closed or verified change requests on
 *                 that result with their state. Oldest failure first.
 * @usage          Use in a verification review: each row needs a defect
 *                 raised, or a closed one reopened. A closed change request on
 *                 a result that still fails usually means the fix was closed
 *                 without a passing re-run. A failure with an open change
 *                 request on an earlier result only is still returned, because
 *                 nothing is raised against the current failure.
 * @tags           test case, test result, change request, verification, lookup
 * @sample         Bundled sample data only: returns 3 rows — TC-0648 Radiator
 *                 salt spray bench test (closed CR-0176 on its latest result),
 *                 TC-0686 Coolant pump noise bench test and TC-0291 Coolant
 *                 temperature sensor accuracy bench test.
 */
MATCH (tc:TestCase)
WITH tc, COLLECT { MATCH (tc)<-[:REPORTS_ON]-(res:TestResult)
                   RETURN res ORDER BY res.executedAt DESC, res.testResultId DESC LIMIT 1 } AS latestResult
WHERE size(latestResult) = 1 AND latestResult[0].status = 'failed'
WITH tc, latestResult[0] AS latest
WHERE NOT EXISTS {
  MATCH (latest)-[:AFFECTED_BY]->(cr:ChangeRequest)
  WHERE NOT coalesce(cr.state, '') IN ['closed', 'verified']
}
RETURN tc.testCaseId AS testCaseId, tc.title AS title,
       latest.testResultId AS latestResult, latest.executedAt AS failedAt,
       COLLECT { MATCH (tc)-[:VALIDATES]->(r:Requirement)
                 RETURN r.requirementId ORDER BY r.requirementId } AS requirements,
       COLLECT { MATCH (latest)-[:AFFECTED_BY]->(cr:ChangeRequest)
                 RETURN cr.changeRequestId + ' ' + cr.state ORDER BY cr.changeRequestId } AS closedChangeRequests
ORDER BY failedAt, testCaseId;

// ## Open change requests by impact

/*
 * @name           Open change requests by impact
 * @description    Ranks open change requests by how much of the product they
 *                 reach: for each change request that AFFECTS one or more
 *                 requirements, counts the requirements derived from them
 *                 (DERIVES_FROM walked backwards, at most six steps, the
 *                 affected requirements included), the design elements that
 *                 SATISFY those, the parts that realise the design elements,
 *                 and the test cases that VALIDATE the requirements.
 * @params         limit - Number of change requests to return. Start at 10;
 *                     the ranking is only useful at the top.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per change request: changeRequestId, kind, state,
 *                 priority, the affected requirementIds, and distinct counts of
 *                 requirements, design elements, parts and test cases reached.
 *                 Ordered by parts, then test cases.
 * @usage          Use in a change board to see which pending changes carry the
 *                 most redesign and re-verification. Counts are reach, not
 *                 effort: a change affecting a stakeholder requirement reaches
 *                 everything below it even if only one branch really changes.
 *                 Change requests raised only against test results affect no
 *                 requirement and are not ranked.
 * @tags           change request, impact, ranking, requirement
 * @sample         Bundled sample data only: $limit = 10 returns 10 rows,
 *                 headed by CR-0086 on STK-023 (63 requirements, 52 design
 *                 elements, 112 parts, 85 test cases), then CR-0128 on STK-024
 *                 (49 parts) and CR-0130 on STK-022 (47 parts).
 */
MATCH (cr:ChangeRequest)
WHERE NOT coalesce(cr.state, '') IN ['closed', 'verified']
  AND EXISTS { (cr)-[:AFFECTS]->(:Requirement) }
RETURN cr.changeRequestId AS changeRequestId, cr.kind AS kind, cr.state AS state,
       cr.priority AS priority,
       COLLECT { MATCH (cr)-[:AFFECTS]->(r:Requirement)
                 RETURN r.requirementId ORDER BY r.requirementId } AS affects,
       COUNT { MATCH (cr)-[:AFFECTS]->(:Requirement)(()<-[:DERIVES_FROM]-()){0,6}(req:Requirement)
               RETURN DISTINCT req } AS requirements,
       COUNT { MATCH (cr)-[:AFFECTS]->(:Requirement)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)
                     <-[:SATISFIES]-(de:DesignElement)
               RETURN DISTINCT de } AS designElements,
       COUNT { MATCH (cr)-[:AFFECTS]->(:Requirement)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)
                     <-[:SATISFIES]-(:DesignElement)-[:REALISED_BY]->(part:Part)
               RETURN DISTINCT part } AS parts,
       COUNT { MATCH (cr)-[:AFFECTS]->(:Requirement)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)
                     <-[:VALIDATES]-(tc:TestCase)
               RETURN DISTINCT tc } AS testCases
ORDER BY parts DESC, testCases DESC, changeRequestId
LIMIT $limit;

// ## Impact of a requirement change

/*
 * @name           Impact of a requirement change
 * @description    Given one requirement that is changing, returns every part
 *                 and every test case it reaches, each with the shortest trace
 *                 route to it. Walks DERIVES_FROM backwards from the
 *                 requirement, at most six steps, to the requirements derived
 *                 from it; parts are reached through the design elements that
 *                 SATISFY any of those requirements and are REALISED_BY the
 *                 part, and test cases through VALIDATES.
 * @params         requirementId - The requirementId of the changing
 *                     requirement. Take one from Open change requests by
 *                     impact or Requirement trace summary, or ask the user.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per part or test case reached: kind ('Part' or
 *                 'TestCase'), its id and name, hops, the ids along the route,
 *                 and p, the route itself, for display. Parts first, then test
 *                 cases, each nearest first.
 * @usage          Use when a requirement changes to list what must be
 *                 reassessed: parts to review for redesign and test cases to
 *                 re-run. Where several routes of the same length exist, the
 *                 route returned is one of them. Design elements that satisfy
 *                 no requirement are not reached even if they share a part;
 *                 check Orphan design elements. The walk is bounded at six
 *                 steps; too small a bound misses deep requirements.
 * @tags           impact, change, requirement, part, test case, dependency, path
 * @sample         Bundled sample data only: $requirementId = 'STK-031'
 *                 (Stopping distance when fully loaded) returns 23 rows — 14
 *                 parts (3 to 5 hops, among them PN-776084, a connector also
 *                 used by the battery management design) and 9 test cases (1 to
 *                 4 hops, from TC-0547 at 1 hop).
 */
MATCH (changed:Requirement {requirementId: $requirementId})
CALL (changed) {
  MATCH p = SHORTEST 1 (changed)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)
            <-[:SATISFIES]-(:DesignElement)-[:REALISED_BY]->(item:Part)
  RETURN 'Part' AS kind, item.partId AS id, item.description AS name, p
  UNION
  MATCH p = SHORTEST 1 (changed)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)<-[:VALIDATES]-(item:TestCase)
  RETURN 'TestCase' AS kind, item.testCaseId AS id, item.title AS name, p
}
RETURN kind, id, name, length(p) AS hops,
       [n IN nodes(p) | coalesce(n.requirementId, n.designElementId, n.partId, n.testCaseId)] AS route, p
ORDER BY kind, hops, id;

// ## Unverified requirements

/*
 * @name           Unverified requirements
 * @description    Lists requirements with no passing evidence anywhere in
 *                 their derivation tree: no test case that VALIDATES the
 *                 requirement, or any requirement derived from it (at most six
 *                 DERIVES_FROM steps), has a latest TestResult of passed. For
 *                 each one, returns the shortest DERIVES_FROM route up to every
 *                 stakeholder requirement it serves.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unverified requirement and stakeholder
 *                 requirement above it: requirementId, level, title, its own
 *                 test cases with their latest status ('never run' if none),
 *                 the stakeholder requirementId and title, hops, the ids along
 *                 the route, and p, the route itself, for display.
 * @usage          Use before a design review or certification milestone to
 *                 find the verification gaps a level-by-level check misses: a
 *                 component requirement with no passing test is reported even
 *                 when its parent has passing tests of its own. A requirement
 *                 with a passing test anywhere below it counts as covered here,
 *                 so a failing branch shows up as its own row rather than on
 *                 the parent. Where several routes up have the same length,
 *                 the route returned is one of them. Both walks are bounded at
 *                 six steps.
 * @tags           verification, coverage, test case, requirement, failure, path
 * @sample         Bundled sample data only: returns 7 rows for 5 requirements
 *                 — CMP-0134 (latest result failed; under STK-007, STK-010 and
 *                 STK-019), CMP-0169 (never run), CMP-0203 (no test case),
 *                 CMP-0249 (no test case) and CMP-0270 (latest result
 *                 blocked).
 */
MATCH (req:Requirement)
WHERE NOT EXISTS {
  MATCH (req)(()<-[:DERIVES_FROM]-()){0,6}(:Requirement)<-[:VALIDATES]-(tc:TestCase)
  WHERE COLLECT { MATCH (tc)<-[:REPORTS_ON]-(res:TestResult)
                  RETURN res.status ORDER BY res.executedAt DESC, res.testResultId DESC LIMIT 1 } = ['passed']
}
MATCH p = (req)(()-[:DERIVES_FROM]->()){0,6}(root:Requirement)
WHERE NOT EXISTS { (root)-[:DERIVES_FROM]->(:Requirement) }
WITH req, root, p ORDER BY length(p)
WITH req, root, collect(p)[0] AS p
RETURN req.requirementId AS requirementId, req.level AS level, req.title AS title,
       COLLECT { MATCH (req)<-[:VALIDATES]-(tc:TestCase)
                 RETURN tc.testCaseId + ' ' + coalesce(COLLECT {
                          MATCH (tc)<-[:REPORTS_ON]-(res:TestResult)
                          RETURN res.status ORDER BY res.executedAt DESC, res.testResultId DESC LIMIT 1 }[0],
                        'never run')
                 ORDER BY tc.testCaseId } AS testCases,
       root.requirementId AS stakeholderRequirement, root.title AS need, length(p) AS hops,
       [n IN nodes(p) | n.requirementId] AS route, p
ORDER BY requirementId, stakeholderRequirement;

// ## Trace from a failed test

/*
 * @name           Trace from a failed test
 * @description    Given one test case, returns its latest result and every
 *                 stakeholder requirement it ultimately validates, each with
 *                 the shortest trace route: the requirements the test case
 *                 VALIDATES, then DERIVES_FROM forwards, at most six steps, to
 *                 requirements with no parent.
 * @params         testCaseId - The testCaseId of the test case. Take one from
 *                     Failing tests with no open change request or Unverified
 *                     requirements, or ask the user.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per stakeholder requirement reached: testCaseId, the
 *                 latest status and executedAt (null if never run), the open
 *                 change requests on the latest result, the stakeholder
 *                 requirementId and title, hops, the ids along the route, and
 *                 p, the route itself, for display. Nearest first.
 * @usage          Use after a test failure to say which customer, user or
 *                 regulatory needs are at risk and through which derived
 *                 requirements, for triage and for the defect report. Needs
 *                 reached only through the design element under test, and not
 *                 through a requirement the test validates, are not returned.
 *                 Where several routes of the same length exist, the route
 *                 returned is one of them. The walk is bounded at six steps.
 * @tags           test case, test result, failure, root cause, requirement, route, path
 * @sample         Bundled sample data only: $testCaseId = 'TC-0067' (Cell
 *                 temperature sensor calibration bench test, latest result
 *                 failed, open CR-0013) returns 3 rows — STK-007, STK-010 and
 *                 STK-019, each 4 hops through CMP-0134.
 */
MATCH (tc:TestCase {testCaseId: $testCaseId})
WITH tc, COLLECT { MATCH (tc)<-[:REPORTS_ON]-(res:TestResult)
                   RETURN res ORDER BY res.executedAt DESC, res.testResultId DESC LIMIT 1 }[0] AS latest
MATCH p = SHORTEST 1 (tc)-[:VALIDATES]->(:Requirement)(()-[:DERIVES_FROM]->()){0,6}(root:Requirement)
WHERE NOT EXISTS { (root)-[:DERIVES_FROM]->(:Requirement) }
RETURN tc.testCaseId AS testCaseId, latest.status AS latestStatus, latest.executedAt AS executedAt,
       COLLECT { MATCH (latest)-[:AFFECTED_BY]->(cr:ChangeRequest)
                 WHERE NOT coalesce(cr.state, '') IN ['closed', 'verified']
                 RETURN cr.changeRequestId ORDER BY cr.changeRequestId } AS openChangeRequests,
       root.requirementId AS stakeholderRequirement, root.title AS need, length(p) AS hops,
       [n IN nodes(p) | coalesce(n.testCaseId, n.requirementId)] AS route, p
ORDER BY hops, stakeholderRequirement;

// ## Stakeholder requirements behind a part

/*
 * @name           Stakeholder requirements behind a part
 * @description    Given one part, returns every stakeholder requirement it
 *                 serves, each with the shortest trace route: the design
 *                 elements REALISED_BY the part, the requirements they
 *                 SATISFY, then DERIVES_FROM forwards, at most six steps, to
 *                 requirements with no parent.
 * @params         partId - The partId of the part. Look one up by description
 *                     first if the user gives a name: MATCH (p:Part) WHERE
 *                     toLower(p.description) CONTAINS toLower($text) RETURN
 *                     p.partId, p.description.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per stakeholder requirement reached: partId, the
 *                 stakeholder requirementId and title, hops, the ids along
 *                 the route, and p, the route itself, for display. Nearest
 *                 first.
 * @usage          Use before a part change — a supplier change, a cost-down,
 *                 an obsolescence notice — to see which needs could be
 *                 affected, including those in other subsystems that share the
 *                 part. A part whose design elements satisfy no requirement
 *                 returns no rows. Where several routes of the same length
 *                 exist, the route returned is one of them. The walk is
 *                 bounded at six steps.
 * @tags           part, where used, impact, requirement, dependency, path
 * @sample         Bundled sample data only: $partId = 'PN-776084' (Control
 *                 unit 24-pin connector) returns 5 rows — STK-031 through the
 *                 brake control unit design DE-0166 and STK-037 through the
 *                 battery management design DE-0530 at 4 hops, then STK-007,
 *                 STK-010 and STK-019 at 5 hops.
 */
MATCH (part:Part {partId: $partId})
MATCH p = SHORTEST 1 (part)<-[:REALISED_BY]-(:DesignElement)-[:SATISFIES]->(:Requirement)
          (()-[:DERIVES_FROM]->()){0,6}(root:Requirement)
WHERE NOT EXISTS { (root)-[:DERIVES_FROM]->(:Requirement) }
RETURN part.partId AS partId, root.requirementId AS stakeholderRequirement, root.title AS need,
       length(p) AS hops,
       [n IN nodes(p) | coalesce(n.partId, n.designElementId, n.requirementId)] AS route, p
ORDER BY hops, stakeholderRequirement;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT requirementId_Requirement_key IF NOT EXISTS FOR (n:Requirement) REQUIRE (n.requirementId) IS NODE KEY;
CREATE CONSTRAINT designElementId_DesignElement_key IF NOT EXISTS FOR (n:DesignElement) REQUIRE (n.designElementId) IS NODE KEY;
CREATE CONSTRAINT partId_Part_key IF NOT EXISTS FOR (n:Part) REQUIRE (n.partId) IS NODE KEY;
CREATE CONSTRAINT testCaseId_TestCase_key IF NOT EXISTS FOR (n:TestCase) REQUIRE (n.testCaseId) IS NODE KEY;
CREATE CONSTRAINT testResultId_TestResult_key IF NOT EXISTS FOR (n:TestResult) REQUIRE (n.testResultId) IS NODE KEY;
CREATE CONSTRAINT changeRequestId_ChangeRequest_key IF NOT EXISTS FOR (n:ChangeRequest) REQUIRE (n.changeRequestId) IS NODE KEY;
