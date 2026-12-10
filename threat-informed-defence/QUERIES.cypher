// # Threat-Informed Defence: ATT&CK Techniques and D3FEND Coverage — Query Guidance

// Cypher for the `threat-informed-defence` use case. Every query references only labels, relationship types and properties defined in the reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.26 or later, or Aura: the campaign query uses `SHORTEST` with a quantified path pattern and the leverage query a scoped `CALL (t) { … }` subquery. No APOC or Graph Data Science required.
// - The graph is loaded through the Import flow from `ONTOLOGY.json` — the bundled `sample-data/` CSVs, or the user's own data mapped onto the reference ontology. No `SETUP.md` statements are needed, and no query creates a label, relationship type or property.
// - **Covered** has one meaning in every query. A technique is covered when (1) a `Detection` with `deployed = true` `DETECTS` it, or (2) a `DefensiveTechnique` that a `Control` with `deployed = true` `MAPS_TO` either `RESTRICTS` it or `ACTS_ON` an `Artifact` the technique `ACTS_ON`, or a broader type of it reached up `SUBTYPE_OF`. A defensive technique counts as deployed only through a deployed control. Mitigations are shown for context and never count towards coverage.
// - A parent technique's deployed detection does not cover its sub-techniques: queries report it as `parentDetected`, a lead to check, not as coverage.
// - The walk up `SUBTYPE_OF` is unbounded (`*0..`) because the artifact hierarchy is a type hierarchy and acyclic by construction; a bound would silently drop defences on the broadest types.
// - A technique a group uses "through software" is one a `Software` entry the group `USES` itself `USES`. That is what the software can do, not proof the group has done it.
// - Queries run from lookups, through portfolio aggregates, to the path queries: group to gap, artifact exposure and campaign attribution.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Group profile

/*
 * @name           Group profile
 * @description    Summarises one ATT&CK group: its aliases, whether the
 *                 organisation treats it as a priority, how many techniques
 *                 it uses itself and how many more it can reach only through
 *                 its software, the software it uses, and the campaigns
 *                 attributed to it.
 * @params         groupId - Group.attackId, G followed by four digits.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: groupId, name, aliases (separated by a vertical
 *                 bar), priority, directTechniques, softwareOnlyTechniques
 *                 (techniques reached only through its software),
 *                 software as "name (kind)", campaigns. No row when the
 *                 groupId does not exist.
 * @usage          The starting point for any question about one group. Run
 *                 Group-to-gap path next to see which of its techniques
 *                 nothing deployed covers.
 * @tags           group, lookup, threat intelligence
 * @sample         Bundled sample data only: $groupId = 'G0056' (PROMETHIUM)
 *                 returns 1 row: priority true, 11 direct techniques, 20
 *                 more only through software, software StrongPity
 *                 (malware) and Truvasys (malware), campaign C0033.
 */
MATCH (g:Group {attackId: $groupId})
WITH g,
     COLLECT { MATCH (g)-[:USES]->(t:Technique) RETURN t.attackId } AS direct,
     COLLECT { MATCH (g)-[:USES]->(:Software)-[:USES]->(t:Technique) RETURN DISTINCT t.attackId } AS viaSoftware
RETURN g.attackId AS groupId, g.name AS name, g.aliases AS aliases, g.priority AS priority,
       size(direct) AS directTechniques,
       size([x IN viaSoftware WHERE NOT x IN direct]) AS softwareOnlyTechniques,
       COLLECT { MATCH (g)-[:USES]->(s:Software) RETURN s.name + ' (' + s.kind + ')' ORDER BY s.name } AS software,
       COLLECT { MATCH (c:Campaign)-[:ATTRIBUTED_TO]->(g) RETURN c.name ORDER BY c.name } AS campaigns;

// ## Technique coverage

/*
 * @name           Technique coverage
 * @description    Explains why one technique is or is not covered: its
 *                 tactics, its detection strategies and whether each is
 *                 deployed, the D3FEND defensive techniques that counter it
 *                 split into deployed and not deployed, the ATT&CK
 *                 mitigations that apply, and whether its parent technique
 *                 has a deployed detection.
 * @params         techniqueId - Technique.attackId, a technique (T1234) or
 *                     sub-technique (T1234.001).
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: techniqueId, name, tactics, detections as
 *                 "attackId deployed" or "attackId not deployed",
 *                 deployedCounters and candidateCounters (D3FEND ids that
 *                 counter it through a shared artifact or a direct
 *                 restriction, with and without a deployed control),
 *                 mitigations, covered, parentId and parentDetected. No row
 *                 when the techniqueId does not exist.
 * @usage          Use to check a gap before acting on it. A candidate
 *                 counter is a defensive technique no deployed control
 *                 maps to; deploying one would make the technique covered.
 *                 parentDetected true with covered false means only the
 *                 broader parent behaviour is watched. Counters reached
 *                 through broad artifact types (any file, any network
 *                 traffic) can make the lists long.
 * @tags           technique, coverage, lookup, detection, countermeasure
 * @sample         Bundled sample data only: $techniqueId = 'T1553.002'
 *                 (Code Signing) returns 1 row: detection DET0230 not
 *                 deployed, no deployed or candidate counters, no
 *                 mitigations, covered false, parent T1553 with
 *                 parentDetected true.
 */
MATCH (t:Technique {attackId: $techniqueId})
OPTIONAL MATCH (t)-[:SUBTECHNIQUE_OF]->(parent:Technique)
WITH t, parent,
     COLLECT { MATCH (t)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(dt:DefensiveTechnique)
               RETURN DISTINCT dt } +
     COLLECT { MATCH (t)<-[:RESTRICTS]-(dt:DefensiveTechnique) RETURN dt } AS counters
WITH t, parent,
     [dt IN counters WHERE EXISTS { (dt)<-[:MAPS_TO]-(:Control {deployed: true}) } | dt.d3fendId] AS deployedCounters,
     [dt IN counters WHERE NOT EXISTS { (dt)<-[:MAPS_TO]-(:Control {deployed: true}) } | dt.d3fendId] AS candidateCounters
RETURN t.attackId AS techniqueId, t.name AS name,
       COLLECT { MATCH (t)-[:ACHIEVES]->(ta:Tactic) RETURN ta.name } AS tactics,
       COLLECT { MATCH (d:Detection)-[:DETECTS]->(t)
                 RETURN d.attackId + CASE WHEN d.deployed THEN ' deployed' ELSE ' not deployed' END } AS detections,
       deployedCounters, candidateCounters,
       COLLECT { MATCH (m:Mitigation)-[:MITIGATES]->(t) RETURN m.name } AS mitigations,
       EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) } OR size(deployedCounters) > 0 AS covered,
       parent.attackId AS parentId,
       parent IS NOT NULL AND EXISTS { (parent)<-[:DETECTS]-(:Detection {deployed: true}) } AS parentDetected;

// ## Tactic coverage

/*
 * @name           Tactic coverage
 * @description    For every tactic, the share of the priority groups'
 *                 techniques under it that are covered, with the uncovered
 *                 ones listed. A group's techniques are those it uses
 *                 itself or through its software; each technique counts
 *                 once however many groups use it, and once under every
 *                 tactic it serves.
 * @params         None.
 * @prerequisites  At least one Group with priority = true.
 * @returns        One row per tactic that any priority group's technique
 *                 serves: tacticId, tactic, techniques, coveredCount,
 *                 coveredPct (percent, one decimal), gaps (uncovered
 *                 technique ids). Ordered by coveredPct ascending, so the
 *                 weakest tactic comes first.
 * @usage          A board-level view of where the priority threat model is
 *                 thin. A tactic with few techniques swings widely on one
 *                 gap, so read techniques next to coveredPct. Drill into a
 *                 gap with Technique coverage.
 * @tags           tactic, coverage, aggregate, reporting
 */
MATCH (:Group {priority: true})-[:USES*1..2]->(t:Technique)
WITH DISTINCT t
WITH t,
     EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
     OR EXISTS { (t)<-[:RESTRICTS]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
     OR EXISTS { (t)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
     AS covered
MATCH (t)-[:ACHIEVES]->(ta:Tactic)
WITH ta, count(t) AS techniques, sum(CASE WHEN covered THEN 1 ELSE 0 END) AS coveredCount,
     collect(CASE WHEN NOT covered THEN t.attackId END) AS gaps
RETURN ta.attackId AS tacticId, ta.name AS tactic, techniques, coveredCount,
       round(100.0 * coveredCount / techniques, 1) AS coveredPct, gaps
ORDER BY coveredPct, tacticId;

// ## Countermeasure leverage

/*
 * @name           Countermeasure leverage
 * @description    Ranks the D3FEND defensive techniques that would close the
 *                 most gaps for the priority groups if deployed. A gap is an
 *                 uncovered technique a priority group uses itself or through
 *                 its software; a defensive technique closes it when it acts
 *                 on an artifact the technique acts on (or a broader type of
 *                 it) or restricts the technique directly.
 * @params         limit - Rows to return. Start at 10.
 * @prerequisites  At least one Group with priority = true.
 * @returns        One row per defensive technique: d3fendId, defence, tactic
 *                 (D3FEND defensive tactic), groupCount, techniqueCount,
 *                 groups and techniques (the gaps it closes), and
 *                 plannedControls (the organisation's controls that map to
 *                 it, none of them deployed). Ordered by groupCount, then
 *                 techniqueCount, both descending, then d3fendId.
 * @usage          Every row is a defensive technique that nothing deployed
 *                 implements, since anything deployed would already cover
 *                 the gap. Ranking by distinct groups first favours a
 *                 countermeasure that helps against several adversaries
 *                 over one that closes many gaps for one. Gaps with no
 *                 D3FEND countermeasure at all appear in no row; Tactic
 *                 coverage still counts them.
 * @tags           countermeasure, D3FEND, prioritisation, aggregate
 * @sample         Bundled sample data only: $limit = 10 returns 5 rows,
 *                 led by D3-ST Session Termination (3 groups, 3 techniques,
 *                 planned control "Remote session idle timeout and forced
 *                 logoff"); the other four close gaps for 2 groups each.
 */
MATCH (g:Group {priority: true})-[:USES*1..2]->(t:Technique)
WITH DISTINCT g, t
WHERE NOT EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
  AND NOT EXISTS { (t)<-[:RESTRICTS]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
  AND NOT EXISTS { (t)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
CALL (t) {
  MATCH (t)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(dt:DefensiveTechnique)
  RETURN dt
  UNION
  MATCH (t)<-[:RESTRICTS]-(dt:DefensiveTechnique)
  RETURN dt
}
WITH dt, collect(DISTINCT g.name) AS groups, collect(DISTINCT t.attackId) AS techniques
RETURN dt.d3fendId AS d3fendId, dt.name AS defence, dt.tactic AS tactic,
       size(groups) AS groupCount, size(techniques) AS techniqueCount, groups, techniques,
       COLLECT { MATCH (c:Control)-[:MAPS_TO]->(dt) RETURN c.name ORDER BY c.name } AS plannedControls
ORDER BY groupCount DESC, techniqueCount DESC, d3fendId
LIMIT $limit;

// ## Group-to-gap path

/*
 * @name           Group-to-gap path
 * @description    For one group, the techniques it can use that nothing
 *                 deployed covers, and every route it has to each: directly,
 *                 or through a piece of software it uses. A technique
 *                 reachable only through one malware family is a gap that
 *                 the group's own technique list does not show.
 * @params         groupId - Group.attackId, G followed by four digits.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per route to an uncovered technique: techniqueId,
 *                 technique, via ('direct' or the software's name),
 *                 routeCount (routes to that technique), parentDetected
 *                 (its parent technique has a deployed detection), and p,
 *                 the route itself (Group, optional Software, Technique),
 *                 for display. Ordered by routeCount, so techniques that
 *                 hang on a single route come first.
 * @usage          Routes are one or two USES hops, so the result stays
 *                 within the group's own techniques and software. A
 *                 technique with one route through software is a gap that
 *                 disappears if that software leaves the group's toolkit,
 *                 and one to raise with whoever tracks that software.
 *                 parentDetected true is not coverage: the parent's
 *                 detection does not watch the sub-technique's behaviour.
 * @tags           group, gap, path, dependency, coverage
 * @sample         Bundled sample data only: $groupId = 'G0056' (PROMETHIUM)
 *                 returns 6 rows for 5 techniques: T1027.013, T1569.002,
 *                 T1680 and T1685, each reachable only via StrongPity; and
 *                 T1553.002 Code Signing, direct and via StrongPity, the
 *                 only row with parentDetected true.
 */
MATCH p = (g:Group {attackId: $groupId})-[:USES*1..2]->(t:Technique)
WITH t, collect(p) AS routes
WHERE NOT EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
  AND NOT EXISTS { (t)<-[:RESTRICTS]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
  AND NOT EXISTS { (t)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
OPTIONAL MATCH (t)-[:SUBTECHNIQUE_OF]->(parent:Technique)
WITH t, routes, parent IS NOT NULL AND EXISTS { (parent)<-[:DETECTS]-(:Detection {deployed: true}) } AS parentDetected
UNWIND routes AS p
RETURN t.attackId AS techniqueId, t.name AS technique,
       CASE length(p) WHEN 1 THEN 'direct' ELSE nodes(p)[1].name END AS via,
       size(routes) AS routeCount, parentDetected, p
ORDER BY routeCount, techniqueId, via;

// ## Shared artifact exposure

/*
 * @name           Shared artifact exposure
 * @description    For one technique, the digital artifacts it acts on and,
 *                 for each, the defensive techniques acting on that artifact
 *                 or a broader type of it. Where a deployed defence acts on
 *                 the artifact (overlap) it lists the deployed defences;
 *                 where none does it lists the defences that would, and so
 *                 shows where the attack and the deployed defences do not
 *                 meet. Each row also names the other techniques acting on
 *                 the same artifact, with their coverage.
 * @params         techniqueId - Technique.attackId of the technique to
 *                     examine.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per artifact and defensive technique: artifact,
 *                 actions (how the technique acts on it), overlap, d3fendId,
 *                 defence, deployed, levelsUp (SUBTYPE_OF steps from the
 *                 artifact to the one the defence acts on), othersOnArtifact
 *                 as "attackId covered|uncovered", and p, the technique's
 *                 path to the defence through the artifact, for display.
 *                 An artifact no defence acts on returns one row with
 *                 d3fendId null. Non-overlapping artifacts come first.
 * @usage          The SUBTYPE_OF walk is unbounded and relies on the
 *                 artifact hierarchy being acyclic. Each defence appears
 *                 once per artifact, by its shortest path. An artifact can
 *                 overlap while the technique still has a blind spot on
 *                 another artifact, and a technique that touches only that
 *                 blind spot is uncovered: othersOnArtifact shows which.
 *                 Broad artifacts (files, processes, network traffic) carry
 *                 many deployed defences; that length is the overlap.
 * @tags           artifact, D3FEND, surroundings, path, exposure
 * @sample         Bundled sample data only: $techniqueId = 'T1021.001'
 *                 (Remote Desktop Protocol) returns 8 rows: RDP Session
 *                 first, with no overlap and one candidate, D3-ST three
 *                 levels up, and T1563.002 uncovered on the same artifact;
 *                 then Administrative Network Traffic, overlapping through
 *                 7 deployed network-traffic defences.
 */
MATCH (t:Technique {attackId: $techniqueId})-[a:ACTS_ON]->(art:Artifact)
WITH t, art, collect(a.action) AS actions
OPTIONAL MATCH p = (t)-[:ACTS_ON]->(art)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(dt:DefensiveTechnique)
WITH t, art, actions, dt, p
ORDER BY length(p)
WITH t, art, actions, dt, head(collect(p)) AS p
WITH t, art, actions,
     collect({dt: dt, p: p,
              deployed: dt IS NOT NULL AND EXISTS { (dt)<-[:MAPS_TO]-(:Control {deployed: true}) }}) AS defences
WITH t, art, actions, defences, any(d IN defences WHERE d.deployed) AS overlap
UNWIND defences AS d
WITH t, art, actions, overlap, d
WHERE d.deployed OR NOT overlap
RETURN art.name AS artifact, actions, overlap,
       d.dt.d3fendId AS d3fendId, d.dt.name AS defence, d.deployed AS deployed,
       length(d.p) - 2 AS levelsUp,
       COLLECT { MATCH (art)<-[:ACTS_ON]-(o:Technique) WHERE o <> t
                 RETURN DISTINCT o.attackId + CASE
                   WHEN EXISTS { (o)<-[:DETECTS]-(:Detection {deployed: true}) }
                     OR EXISTS { (o)<-[:RESTRICTS]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
                     OR EXISTS { (o)-[:ACTS_ON]->(:Artifact)-[:SUBTYPE_OF*0..]->(:Artifact)<-[:ACTS_ON]-(:DefensiveTechnique)<-[:MAPS_TO]-(:Control {deployed: true}) }
                   THEN ' covered' ELSE ' uncovered' END } AS othersOnArtifact,
       d.p AS p
ORDER BY overlap, artifact, deployed DESC, d3fendId;

// ## Campaign attribution chain

/*
 * @name           Campaign attribution chain
 * @description    How a campaign connects to the groups the organisation
 *                 tracks: the shortest routes, up to three per group, from
 *                 the campaign to each priority group through shared
 *                 software, shared techniques, other campaigns and
 *                 attributions, ignoring techniques and software so common
 *                 that they link everything to everything.
 * @params         campaignId - Campaign.attackId, C followed by four digits.
 *                 maxGroups - A technique or software used directly by more
 *                     than this many groups may not sit on a route. Start
 *                     at 5, since an intermediary shared by more than a
 *                     handful of groups says little about who is behind a
 *                     campaign, and raise it a step at a time to admit
 *                     weaker links.
 * @prerequisites  At least one Group with priority = true.
 * @returns        One row per route: groupId, group, hops, via (names along
 *                 the route, campaign first), and p, the route itself, for
 *                 display. Up to three routes per group, shortest first.
 *                 Ordered by hops, then groupId.
 * @usage          Routes follow USES and ATTRIBUTED_TO in either direction,
 *                 one to three hops; a group more than three hops away does
 *                 not appear, which is not evidence of no link. A route is
 *                 a lead for an analyst, not an attribution: shared tooling
 *                 also comes from leaks, resale and copying. Among routes of
 *                 equal length the engine picks which three to show.
 * @tags           campaign, attribution, shortest path, route, threat intelligence
 * @sample         Bundled sample data only: $campaignId = 'C0043',
 *                 $maxGroups = 5 returns 1 path of 2 hops: Indian Critical
 *                 Infrastructure Intrusions uses FRP, which Volt Typhoon
 *                 uses.
 */
MATCH (x:Technique|Software)
WHERE COUNT { (x)<-[:USES]-(:Group) } > $maxGroups
WITH collect(x) AS generic
MATCH p = SHORTEST 3 (c:Campaign {attackId: $campaignId})
          (()-[:USES|ATTRIBUTED_TO]-(n) WHERE NOT n IN generic){1,3}
          (g:Group {priority: true})
RETURN g.attackId AS groupId, g.name AS group, length(p) AS hops,
       [v IN nodes(p) | v.name] AS via, p
ORDER BY hops, groupId;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database (`SHOW CONSTRAINTS`), not to be run: recreating them conflicts with the constraints Import already made.

CREATE CONSTRAINT tactic_attackId_key IF NOT EXISTS FOR (n:Tactic) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT technique_attackId_key IF NOT EXISTS FOR (n:Technique) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT group_attackId_key IF NOT EXISTS FOR (n:Group) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT campaign_attackId_key IF NOT EXISTS FOR (n:Campaign) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT software_attackId_key IF NOT EXISTS FOR (n:Software) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT mitigation_attackId_key IF NOT EXISTS FOR (n:Mitigation) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT detection_attackId_key IF NOT EXISTS FOR (n:Detection) REQUIRE n.attackId IS NODE KEY;
CREATE CONSTRAINT defensive_technique_d3fendId_key IF NOT EXISTS FOR (n:DefensiveTechnique) REQUIRE n.d3fendId IS NODE KEY;
CREATE CONSTRAINT artifact_uri_key IF NOT EXISTS FOR (n:Artifact) REQUIRE n.uri IS NODE KEY;
CREATE CONSTRAINT control_controlId_key IF NOT EXISTS FOR (n:Control) REQUIRE n.controlId IS NODE KEY;
