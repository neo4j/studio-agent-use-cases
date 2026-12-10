// # Threat-Informed Defence: ATT&CK Techniques and Control Coverage — Query Guidance

// Cypher for the `threat-informed-defence` use case. Every query references only labels, relationship types and properties defined in the reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.26 or later, or Aura: the campaign query uses `SHORTEST` with a quantified path pattern. No APOC or Graph Data Science required.
// - The graph is loaded through the Import flow from `ONTOLOGY.json` — the bundled `sample-data/` CSVs, or the user's own data mapped onto the reference ontology. No `SETUP.md` statements are needed, and no query creates a label, relationship type or property.
// - **Covered** has one meaning in every query. A technique is covered when (1) a `Detection` with `deployed = true` `DETECTS` it, or (2) a `Control` with `deployed = true` `IMPLEMENTS` a `Mitigation` that `MITIGATES` it. A planned control (`deployed = false`) never counts, and a mitigation no deployed control implements is only a candidate.
// - A parent technique's deployed detection does not cover its sub-techniques: queries report it as `parentDetected`, a lead to check, not as coverage.
// - A technique a group uses "through software" is one a `Software` entry the group `USES` itself `USES`. That is what the software can do, not proof the group has done it.
// - Queries run from lookups, through portfolio aggregates, to the path queries: group to gap and campaign attribution.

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
 *                 deployed, the ATT&CK mitigations that apply to it, the
 *                 organisation's controls implementing those mitigations
 *                 split into deployed and planned, and whether its parent
 *                 technique has a deployed detection.
 * @params         techniqueId - Technique.attackId, a technique (T1234) or
 *                     sub-technique (T1234.001).
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: techniqueId, name, tactics, detections as
 *                 "attackId deployed" or "attackId not deployed",
 *                 mitigations as "attackId name", deployedControls and
 *                 plannedControls as "controlId name (mitigation attackId)",
 *                 covered, parentId and parentDetected. No row when the
 *                 techniqueId does not exist.
 * @usage          Use to check a gap before acting on it. A planned control
 *                 listed here would make the technique covered once
 *                 deployed; a mitigation with no control in either list is
 *                 one the organisation has nothing for yet. A control that
 *                 implements several of the technique's mitigations appears
 *                 once per mitigation. parentDetected true with covered
 *                 false means only the broader parent behaviour is watched.
 * @tags           technique, coverage, lookup, detection, mitigation, control
 * @sample         Bundled sample data only: $techniqueId = 'T1005' (Data
 *                 from Local System) returns 1 row: its detection not
 *                 deployed, one mitigation, M1057 Data Loss Prevention, no
 *                 deployed control and one planned control, CTL-036
 *                 Endpoint and email data loss prevention; covered false,
 *                 no parent.
 */
MATCH (t:Technique {attackId: $techniqueId})
OPTIONAL MATCH (t)-[:SUBTECHNIQUE_OF]->(parent:Technique)
RETURN t.attackId AS techniqueId, t.name AS name,
       COLLECT { MATCH (t)-[:ACHIEVES]->(ta:Tactic) RETURN ta.name } AS tactics,
       COLLECT { MATCH (d:Detection)-[:DETECTS]->(t)
                 RETURN d.attackId + CASE WHEN d.deployed THEN ' deployed' ELSE ' not deployed' END } AS detections,
       COLLECT { MATCH (m:Mitigation)-[:MITIGATES]->(t) RETURN m.attackId + ' ' + m.name ORDER BY m.attackId } AS mitigations,
       COLLECT { MATCH (t)<-[:MITIGATES]-(m:Mitigation)<-[:IMPLEMENTS]-(c:Control {deployed: true})
                 RETURN c.controlId + ' ' + c.name + ' (' + m.attackId + ')' ORDER BY c.controlId, m.attackId } AS deployedControls,
       COLLECT { MATCH (t)<-[:MITIGATES]-(m:Mitigation)<-[:IMPLEMENTS]-(c:Control {deployed: false})
                 RETURN c.controlId + ' ' + c.name + ' (' + m.attackId + ')' ORDER BY c.controlId, m.attackId } AS plannedControls,
       EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
       OR EXISTS { (t)<-[:MITIGATES]-(:Mitigation)<-[:IMPLEMENTS]-(:Control {deployed: true}) } AS covered,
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
 *                 gap, so read techniques next to coveredPct. Techniques
 *                 that happen before an intrusion reaches the
 *                 organisation's systems often have no mitigation a control
 *                 can implement, so only a detection covers them. Drill into
 *                 a gap with Technique coverage.
 * @tags           tactic, coverage, aggregate, reporting
 */
MATCH (:Group {priority: true})-[:USES*1..2]->(t:Technique)
WITH DISTINCT t
WITH t,
     EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
     OR EXISTS { (t)<-[:MITIGATES]-(:Mitigation)<-[:IMPLEMENTS]-(:Control {deployed: true}) }
     AS covered
MATCH (t)-[:ACHIEVES]->(ta:Tactic)
WITH ta, count(t) AS techniques, sum(CASE WHEN covered THEN 1 ELSE 0 END) AS coveredCount,
     collect(CASE WHEN NOT covered THEN t.attackId END) AS gaps
RETURN ta.attackId AS tacticId, ta.name AS tactic, techniques, coveredCount,
       round(100.0 * coveredCount / techniques, 1) AS coveredPct, gaps
ORDER BY coveredPct, tacticId;

// ## Planned control leverage

/*
 * @name           Planned control leverage
 * @description    Ranks the organisation's planned controls by how many
 *                 gaps they would close for the priority groups once
 *                 deployed. A gap is an uncovered technique a priority
 *                 group uses itself or through its software; a control
 *                 closes it when it implements an ATT&CK mitigation that
 *                 mitigates the technique.
 * @params         limit - Rows to return. Start at 10.
 * @prerequisites  At least one Group with priority = true, and Control
 *                 nodes with deployed = false.
 * @returns        One row per control: controlId, control, category,
 *                 mitigations (the attackIds through which it closes a
 *                 gap), groupCount, techniqueCount, groups and techniques
 *                 (the gaps it closes). Ordered by groupCount, then
 *                 techniqueCount, both descending, then controlId.
 * @usage          Every row is a planned control: a deployed one
 *                 implementing a technique's mitigation would already
 *                 cover it. Ranking by distinct groups first favours a
 *                 control that helps against several adversaries over one
 *                 that closes many gaps for one. A planned control whose
 *                 mitigations a deployed control already implements closes
 *                 nothing and has no row. Gaps whose mitigations no control
 *                 implements, or that have none, appear in no row; Tactic
 *                 coverage still counts them.
 * @tags           control, mitigation, prioritisation, aggregate
 * @sample         Bundled sample data only: $limit = 10 returns 3 rows,
 *                 led by CTL-036 Endpoint and email data loss prevention
 *                 (M1057; 3 groups, 1 technique), then CTL-037 Workstation
 *                 and server hardening baseline (M1028; 2 groups, 3
 *                 techniques).
 */
MATCH (g:Group {priority: true})-[:USES*1..2]->(t:Technique)
WITH DISTINCT g, t
WHERE NOT EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
  AND NOT EXISTS { (t)<-[:MITIGATES]-(:Mitigation)<-[:IMPLEMENTS]-(:Control {deployed: true}) }
MATCH (t)<-[:MITIGATES]-(m:Mitigation)<-[:IMPLEMENTS]-(c:Control)
WITH c, collect(DISTINCT m.attackId) AS mitigations, collect(DISTINCT g.name) AS groups,
     collect(DISTINCT t.attackId) AS techniques
RETURN c.controlId AS controlId, c.name AS control, c.category AS category, mitigations,
       size(groups) AS groupCount, size(techniques) AS techniqueCount, groups, techniques
ORDER BY groupCount DESC, techniqueCount DESC, controlId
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
 *                 returns 6 rows for 5 techniques: T1020, T1070.004,
 *                 T1560.003 and T1680, each reachable only via StrongPity;
 *                 and T1553.002 Code Signing, direct and via StrongPity, the
 *                 only row with parentDetected true.
 */
MATCH p = (g:Group {attackId: $groupId})-[:USES*1..2]->(t:Technique)
WITH t, collect(p) AS routes
WHERE NOT EXISTS { (t)<-[:DETECTS]-(:Detection {deployed: true}) }
  AND NOT EXISTS { (t)<-[:MITIGATES]-(:Mitigation)<-[:IMPLEMENTS]-(:Control {deployed: true}) }
OPTIONAL MATCH (t)-[:SUBTECHNIQUE_OF]->(parent:Technique)
WITH t, routes, parent IS NOT NULL AND EXISTS { (parent)<-[:DETECTS]-(:Detection {deployed: true}) } AS parentDetected
UNWIND routes AS p
RETURN t.attackId AS techniqueId, t.name AS technique,
       CASE length(p) WHEN 1 THEN 'direct' ELSE nodes(p)[1].name END AS via,
       size(routes) AS routeCount, parentDetected, p
ORDER BY routeCount, techniqueId, via;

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
CREATE CONSTRAINT control_controlId_key IF NOT EXISTS FOR (n:Control) REQUIRE n.controlId IS NODE KEY;
