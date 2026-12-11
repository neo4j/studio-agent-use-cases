// # Data Usage Policies — Query Guidance

// Cypher for the `data-usage-policy` use case. Every query references only
// labels, relationship types and properties defined in the reference ontology
// (`ONTOLOGY.json`), and no query writes to the database. The queries start
// from a party, an asset, a policy or a rule: why a party may perform an
// action on an asset, which rules apply to an asset, what a policy holds and
// inherits, what is attached to a rule, where a permission and a prohibition
// collide for one party and how the conflict strategies settle it, and which
// policies a change to a parent policy reaches.

// ## Prerequisites

// - **Neo4j 5.23 or later (including Aura), Cypher 5.** The queries use
//   `CALL () {}` subqueries with a variable scope clause, `UNION` inside them,
//   and `COLLECT {}` and `COUNT {}` subqueries. No APOC and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own policies mapped onto the
//   reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `Policy.policyId`, `Rule.ruleId`,
//   `Asset.assetId`, `Party.partyId` and `Constraint.constraintId` unique, so
//   every query anchored on one of them starts from an index seek.
// - **How a rule reaches a party.** A rule's own `ASSIGNEE` names the party it
//   is addressed to. A rule with no assignee of its own takes the policy-level
//   `ASSIGNEE` of every policy that holds it or inherits it through
//   `INHERITS_FROM`. Either party may be a collection, reached from its members
//   by walking `MEMBER_OF` upwards. Offers, requests and assertions grant
//   nothing, so they are never a granting context.
// - **How a rule reaches an asset.** A rule `TARGETS` one asset; when that is
//   a collection, the rule reaches every asset below it, found by walking
//   `PART_OF` upwards from the asset.
// - **Actions match exactly.** `Rule.action` holds the ODRL action term, and
//   the queries compare it as text. The ODRL action hierarchy is not walked:
//   a rule about `use` is not returned for `read`.
// - **Conditions are reported, not evaluated.** Constraints such as a purpose
//   or an end date are returned next to each rule for a person to judge; no
//   query decides whether they hold today.
// - **Variable-length bounds cannot be parameterised in Cypher.** Every walk
//   over `MEMBER_OF`, `PART_OF` and `INHERITS_FROM` carries a literal bound of
//   five steps; duty chains are at most two steps by ODRL's own rules.
//   Collection membership and inheritance must not loop, so the bound only guards
//   against bad data. A bound that is too small hides grants and inherited
//   rules; raise the literal if a result stops at exactly five steps.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   party, asset, policy or rule they mean, or take one from an earlier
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

// ## Policy estate summary

/*
 * @name           Policy estate summary
 * @description    Counts policies by ODRL policy subclass (`kind`) and stated
 *                 conflict strategy (`conflict`), with how many of them inherit
 *                 from another policy, how many carry a policy-level assignee,
 *                 and how many rules they hold directly.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per kind and conflict strategy: kind, conflict
 *                 (`not set` where the policy states none, which ODRL reads as
 *                 invalid), policies, inheriting, withAssignee and ownRules.
 *                 Ordered by kind, then conflict strategy.
 * @usage          A first look at a policy estate: whether offers have been
 *                 taken up as agreements, how widely inheritance is used, and
 *                 how many policies leave the conflict strategy to ODRL's
 *                 default, which voids a policy wherever a permission and a
 *                 prohibition collide.
 * @tags           policy, conflict strategy, inheritance, summary
 * @sample         Bundled sample data only: returns 13 rows, one per kind and
 *                 conflict strategy in use.
 */
MATCH (pol:Policy)
RETURN pol.kind AS kind, coalesce(pol.conflict, 'not set') AS conflict,
       count(*) AS policies,
       sum(CASE WHEN EXISTS { (pol)-[:INHERITS_FROM]->(:Policy) } THEN 1 ELSE 0 END) AS inheriting,
       sum(CASE WHEN EXISTS { (pol)-[:ASSIGNEE]->(:Party) } THEN 1 ELSE 0 END) AS withAssignee,
       sum(COUNT { (pol)-[:HAS_RULE]->(:Rule) }) AS ownRules
ORDER BY kind, conflict;

// ## Policy overview

/*
 * @name           Policy overview
 * @description    Returns every rule a policy holds directly or inherits
 *                 through INHERITS_FROM, at most five levels up, with the
 *                 policy it is defined in, how many levels up that is, the
 *                 rule's kind, action and target, and the party it is
 *                 addressed to: the rule's own ASSIGNEE, or else the policy's
 *                 policy-level ASSIGNEE.
 * @params         policyId - The policyId of the policy. Look one up by name
 *                     first if the user gives a name: MATCH (p:Policy) WHERE
 *                     toLower(p.name) CONTAINS toLower($text) RETURN
 *                     p.policyId, p.name, p.kind.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per rule in force: levelsUp (0 for the policy's own
 *                 rules), definedIn, ruleId, kind, action, target,
 *                 assignee, assigneeFrom (`rule`, `policy`, or null where
 *                 neither names one), and the number of conditions,
 *                 refinements, and duties and remedies attached. Ordered by
 *                 levelsUp, definedIn, kind and action.
 * @usage          Read a policy as it actually applies, inherited rules
 *                 included; inheritance is easy to forget when a policy is
 *                 read on its own. A rule reached through two parents is
 *                 listed once, at its nearest level. Follow a rule with
 *                 Conditions, duties and remedies of a rule. The walk is
 *                 bounded at five levels.
 * @tags           policy, inheritance, rule, lookup
 * @sample         Bundled sample data only: $policyId = 'POL-0094' (Data
 *                 Science access to customer data, an agreement) returns 8
 *                 rows: its own delete duty, 3 rules from Customer data domain
 *                 terms and 4 from Enterprise data baseline.
 */
MATCH (pol:Policy {policyId: $policyId})
MATCH up = (pol)-[:INHERITS_FROM*0..5]->(holder:Policy)
WITH pol, holder, min(length(up)) AS levelsUp
MATCH (holder)-[:HAS_RULE]->(r:Rule)
OPTIONAL MATCH (r)-[:TARGETS]->(t:Asset)
OPTIONAL MATCH (r)-[:ASSIGNEE]->(own:Party)
OPTIONAL MATCH (pol)-[:ASSIGNEE]->(pa:Party)
RETURN levelsUp, holder.name AS definedIn, r.ruleId AS ruleId, r.kind AS kind,
       r.action AS action, t.name AS target,
       coalesce(own.name, pa.name) AS assignee,
       CASE WHEN own IS NOT NULL THEN 'rule' WHEN pa IS NOT NULL THEN 'policy' END AS assigneeFrom,
       COUNT { (r)-[:HAS_CONSTRAINT]->(:Constraint) } AS conditions,
       COUNT { (r)-[:HAS_REFINEMENT]->(:Constraint) } AS refinements,
       COUNT { (r)-[:HAS_DUTY|HAS_REMEDY]->(:Rule) } AS dutiesAndRemedies
ORDER BY levelsUp, definedIn, kind, action, ruleId;

// ## Rules that apply to an asset

/*
 * @name           Rules that apply to an asset
 * @description    Returns every rule held by a policy that targets the asset
 *                 itself or a collection it is PART_OF, at most five levels
 *                 up, with the collection it is reached through, the policy
 *                 that holds it, and who it is addressed to: the rule's own
 *                 ASSIGNEE, or, for a rule without one, the policy-level
 *                 ASSIGNEE of each policy that holds or inherits it.
 * @params         assetId - The assetId of the asset. Look one up by name
 *                     first if the user gives a name: MATCH (a:Asset) WHERE
 *                     toLower(a.name) CONTAINS toLower($text) RETURN
 *                     a.assetId, a.name, a.assetType.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per rule: ruleId, kind, action, targetedThrough
 *                 (the asset or collection the rule targets), levelsUp (0 when
 *                 the rule targets the asset itself), policy, policyKind,
 *                 ruleAssignee, and, for a rule without an assignee of its
 *                 own, policyAssigneeCount and policyAssignees (up to five,
 *                 each as `party via policy`, alphabetical). Offers, requests
 *                 and assertions are included, so check policyKind and the
 *                 policies named. Ordered by levelsUp, kind, action and
 *                 ruleId.
 * @usage          Use to review everything that governs one asset before it
 *                 is shared, archived or reclassified: collections such as
 *                 classifications and data domains often carry rules nobody
 *                 thinks of when looking at the asset. A rule on a broad
 *                 collection can reach many policy-level assignees; the count
 *                 says how many, and Policies affected by a change to a
 *                 policy lists them. Duties that hang off another rule are
 *                 not listed; see Conditions, duties and remedies of a rule.
 *                 The walk is bounded at five levels.
 * @tags           asset, collection, rule, lookup
 * @sample         Bundled sample data only: $assetId = 'AST-0271' (Customer
 *                 churn features) returns 21 rows, through the asset itself,
 *                 Customer 360, Personal data, Customer data domain and All
 *                 enterprise data.
 */
MATCH (a:Asset {assetId: $assetId})
MATCH up = (a)-[:PART_OF*0..5]->(t:Asset)<-[:TARGETS]-(r:Rule)
WITH t, r, min(length(up)) - 1 AS levelsUp
MATCH (holder:Policy)-[:HAS_RULE]->(r)
OPTIONAL MATCH (r)-[:ASSIGNEE]->(own:Party)
WITH r, t, levelsUp, holder, own,
     CASE WHEN own IS NULL THEN COLLECT {
       MATCH (ctx:Policy)-[:INHERITS_FROM*0..5]->(holder)
       MATCH (ctx)-[:ASSIGNEE]->(x:Party)
       RETURN DISTINCT x.name + ' via ' + ctx.name AS who ORDER BY who
     } ELSE [] END AS viaPolicies
RETURN r.ruleId AS ruleId, r.kind AS kind, r.action AS action,
       t.name AS targetedThrough, levelsUp, holder.name AS policy, holder.kind AS policyKind,
       own.name AS ruleAssignee, size(viaPolicies) AS policyAssigneeCount,
       viaPolicies[0..5] AS policyAssignees
ORDER BY levelsUp, kind, action, ruleId;

// ## Why can this party do this?

/*
 * @name           Why can this party do this?
 * @description    Returns every route by which a party holds a permission
 *                 for an action on an asset. A route climbs MEMBER_OF from
 *                 the party to the collection the permission is addressed
 *                 to, then either reaches the permission through its own
 *                 ASSIGNEE, or reaches a policy through its policy-level
 *                 ASSIGNEE and climbs INHERITS_FROM to the policy holding a
 *                 permission that names no assignee of its own; it then
 *                 follows TARGETS to the asset or collection the permission
 *                 is about and descends PART_OF to the asset. Offers,
 *                 requests and assertions are not granting policies. Every
 *                 walk is bounded at five steps.
 * @params         partyId - The partyId of the party. Look one up by name
 *                     first: MATCH (x:Party) WHERE toLower(x.name) CONTAINS
 *                     toLower($text) RETURN x.partyId, x.name, x.partyType.
 *                 assetId - The assetId of the asset, looked up the same way
 *                     on Asset.
 *                 action - The ODRL action term, compared exactly, such as
 *                     read, derive or distribute.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per route: assignedThrough (`rule` or `policy`),
 *                 grantingPolicy and its kind, definedIn (the policy holding
 *                 the permission), ruleId, addressedTo (the party or
 *                 collection named as assignee), targeted (the asset or
 *                 collection the permission targets), hops, the conditions
 *                 and duties attached to the permission, and p, the route
 *                 itself, for display. Ordered by hops.
 * @usage          Answers an access review's question of why someone may do
 *                 something, with every route rather than the first one
 *                 found: removing one route leaves the others in force, so
 *                 revoking access means dealing with each. Conditions and
 *                 duties are listed, not checked. An empty result means no
 *                 permission reaches the party within the bound, not that
 *                 the action is prohibited; check Conflicting rules for a
 *                 party for prohibitions on the same action. Too small a
 *                 bound hides routes through deep collections or long
 *                 inheritance chains.
 * @tags           permission, party, asset, route, inheritance, graph
 * @sample         Bundled sample data only: $partyId = 'PTY-0132' (Ines
 *                 Moreau), $assetId = 'AST-0271' (Customer churn features),
 *                 $action = 'read' returns 3 rows: through Customer 360
 *                 product policy (4 hops), Data stewardship terms (4 hops)
 *                 and Data Science access to customer data, inheriting from
 *                 Customer data domain terms (8 hops).
 */
CALL () {
  MATCH p = (:Party {partyId: $partyId})-[:MEMBER_OF*0..5]->(g:Party)<-[:ASSIGNEE]-(r:Rule {kind: 'permission', action: $action})
            -[:TARGETS]->(t:Asset)<-[:PART_OF*0..5]-(:Asset {assetId: $assetId})
  MATCH (ctx:Policy)-[:HAS_RULE]->(r)
  WHERE NOT ctx.kind IN ['offer', 'request', 'assertion']
  RETURN 'rule' AS assignedThrough, ctx, ctx AS holder, r, g, t, p
  UNION
  MATCH p = (:Party {partyId: $partyId})-[:MEMBER_OF*0..5]->(g:Party)<-[:ASSIGNEE]-(ctx:Policy)
            -[:INHERITS_FROM*0..5]->(holder:Policy)-[:HAS_RULE]->(r:Rule {kind: 'permission', action: $action})
            -[:TARGETS]->(t:Asset)<-[:PART_OF*0..5]-(:Asset {assetId: $assetId})
  WHERE NOT ctx.kind IN ['offer', 'request', 'assertion'] AND NOT EXISTS { (r)-[:ASSIGNEE]->(:Party) }
  RETURN 'policy' AS assignedThrough, ctx, holder, r, g, t, p
}
RETURN assignedThrough, ctx.name AS grantingPolicy, ctx.kind AS policyKind,
       holder.name AS definedIn, r.ruleId AS ruleId, g.name AS addressedTo,
       t.name AS targeted, length(p) AS hops,
       COLLECT { MATCH (r)-[:HAS_CONSTRAINT]->(c:Constraint)
                 RETURN trim(c.leftOperand + ' ' + c.operator + ' ' + c.rightOperand + ' ' + coalesce(c.unit, '')) AS condition
                 ORDER BY condition } AS conditions,
       COLLECT { MATCH (r)-[:HAS_DUTY]->(d:Rule) RETURN d.action AS duty ORDER BY duty } AS duties,
       p
ORDER BY hops, grantingPolicy, ruleId;

// ## Conditions, duties and remedies of a rule

/*
 * @name           Conditions, duties and remedies of a rule
 * @description    Returns a rule and every duty chained from it: the duties
 *                 a permission requires first (HAS_DUTY), the remedies due
 *                 when a prohibition is broken (HAS_REMEDY), and the
 *                 consequences due when a duty is not met (HAS_CONSEQUENCE),
 *                 each with its target, its conditions (HAS_CONSTRAINT) and
 *                 its refinements (HAS_REFINEMENT, with the part of the rule
 *                 each narrows).
 * @params         ruleId - The ruleId of the rule, taken from Policy
 *                     overview, Rules that apply to an asset, or the other
 *                     queries' output.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per rule in the chain: chain (the roles from the
 *                 starting rule, such as `rule > duty > consequence`), step,
 *                 ruleId, kind, action, target, conditions and refinements,
 *                 each condition and refinement written as left operand,
 *                 operator, right operand and unit. Ordered by step and
 *                 chain.
 * @usage          Use to explain what a permission costs, or what follows
 *                 when a prohibition is broken or a duty is missed. ODRL
 *                 allows at most two steps (a duty and its consequence), so
 *                 the two-step bound is complete. Conditions and refinements
 *                 are listed, not evaluated.
 * @tags           rule, duty, remedy, consequence, constraint, lookup
 * @sample         Bundled sample data only: $ruleId = 'RUL-0356' (the
 *                 distribute permission in Campaign audience sharing terms)
 *                 returns 4 rows: the permission with two conditions and two
 *                 refinements, duties to attribute and inform, and a
 *                 consequence to compensate.
 */
MATCH chain = (:Rule {ruleId: $ruleId})-[:HAS_DUTY|HAS_REMEDY|HAS_CONSEQUENCE*0..2]->(x:Rule)
OPTIONAL MATCH (x)-[:TARGETS]->(t:Asset)
RETURN reduce(s = 'rule', rel IN relationships(chain) |
         s + ' > ' + CASE type(rel) WHEN 'HAS_DUTY' THEN 'duty' WHEN 'HAS_REMEDY' THEN 'remedy' ELSE 'consequence' END) AS chain,
       length(chain) AS step, x.ruleId AS ruleId, x.kind AS kind, x.action AS action, t.name AS target,
       COLLECT { MATCH (x)-[:HAS_CONSTRAINT]->(c:Constraint)
                 RETURN trim(c.leftOperand + ' ' + c.operator + ' ' + c.rightOperand + ' ' + coalesce(c.unit, '')) AS v ORDER BY v } AS conditions,
       COLLECT { MATCH (x)-[f:HAS_REFINEMENT]->(c:Constraint)
                 RETURN f.appliesTo + ': ' + trim(c.leftOperand + ' ' + c.operator + ' ' + c.rightOperand + ' ' + coalesce(c.unit, '')) AS v ORDER BY v } AS refinements
ORDER BY step, chain, action, ruleId;

// ## Conflicting rules for a party

/*
 * @name           Conflicting rules for a party
 * @description    Finds the assets on which a party holds both a permission
 *                 and a prohibition for the same action, through any routes
 *                 (the same climbs as Why can this party do this?, for
 *                 permissions and prohibitions alike), and settles each
 *                 collision by ODRL's conflict strategy. The strategies in
 *                 force are the `conflict` values of the two granting
 *                 policies and every policy they inherit from, with a policy
 *                 chain that sets none counting as invalid. One strategy in
 *                 force decides: perm, the permission wins; prohibit, the
 *                 prohibition wins; invalid, the policy is void. More than
 *                 one means the policies disagree, and ODRL treats the
 *                 collision as voiding the policy.
 * @params         partyId - The partyId of the party. Look one up by name
 *                     first: MATCH (x:Party) WHERE toLower(x.name) CONTAINS
 *                     toLower($text) RETURN x.partyId, x.name, x.partyType.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per colliding pair of rules: action, permitRuleId,
 *                 permitPolicy, prohibitRuleId, prohibitPolicy, strategies
 *                 (the distinct values in force, in the order perm, prohibit,
 *                 invalid), outcome (`permission prevails`, `prohibition
 *                 prevails`, `void: no strategy agreed` or `void: invalid`),
 *                 assetCount, assets (up to five names, alphabetical), and p, the
 *                 permission's route and the prohibition's route to the
 *                 first of those assets, for display. Ordered by outcome,
 *                 action and assetCount, largest first.
 * @usage          A policy review's question: where do our own policies
 *                 contradict each other for this party, and which side wins?
 *                 A void outcome means neither rule can be relied on until
 *                 the policies are fixed. Conditions are not evaluated, so a
 *                 collision may be avoided in practice by a purpose or date;
 *                 check the two rules with Conditions, duties and remedies
 *                 of a rule. Every walk is bounded at five steps; too small
 *                 a bound misses collisions through deep collections.
 * @tags           conflict, permission, prohibition, party, dependency, graph
 * @sample         Bundled sample data only: $partyId = 'PTY-0238' (Tomas
 *                 Brandt) returns 4 rows: distribute, permission prevails (2
 *                 assets); reproduce, prohibition prevails (15 assets);
 *                 aggregate, void: invalid (3 assets); and distribute, void:
 *                 no strategy agreed (4 assets).
 */
MATCH (x:Party {partyId: $partyId})
CALL (x) {
  MATCH p = (x)-[:MEMBER_OF*0..5]->(:Party)<-[:ASSIGNEE]-(r:Rule)-[:TARGETS]->(:Asset)<-[:PART_OF*0..5]-(a:Asset)
  WHERE r.kind IN ['permission', 'prohibition']
  MATCH (ctx:Policy)-[:HAS_RULE]->(r)
  WHERE NOT ctx.kind IN ['offer', 'request', 'assertion']
  RETURN r, ctx, a, p
  UNION
  MATCH p = (x)-[:MEMBER_OF*0..5]->(:Party)<-[:ASSIGNEE]-(ctx:Policy)-[:INHERITS_FROM*0..5]->(:Policy)
            -[:HAS_RULE]->(r:Rule)-[:TARGETS]->(:Asset)<-[:PART_OF*0..5]-(a:Asset)
  WHERE r.kind IN ['permission', 'prohibition'] AND NOT ctx.kind IN ['offer', 'request', 'assertion']
    AND NOT EXISTS { (r)-[:ASSIGNEE]->(:Party) }
  RETURN r, ctx, a, p
}
WITH r, ctx, a, p ORDER BY length(p)
WITH r, ctx, a, collect(p)[0] AS p
WITH a, r.action AS action,
     collect(CASE WHEN r.kind = 'permission' THEN [r, ctx, p] END) AS permits,
     collect(CASE WHEN r.kind = 'prohibition' THEN [r, ctx, p] END) AS prohibits
WHERE size(permits) > 0 AND size(prohibits) > 0
UNWIND permits AS pm
UNWIND prohibits AS ph
WITH action, a, pm[0] AS permit, pm[1] AS permitPolicy, ph[0] AS prohibit, ph[1] AS prohibitPolicy,
     pm[2] AS permitRoute, ph[2] AS prohibitRoute
ORDER BY a.name
WITH action, permit, permitPolicy, prohibit, prohibitPolicy,
     collect(a.name) AS assetNames, collect([permitRoute, prohibitRoute])[0] AS p
WITH action, permit, permitPolicy, prohibit, prohibitPolicy, assetNames, p,
     COLLECT { MATCH (permitPolicy)-[:INHERITS_FROM*0..5]->(q:Policy) WHERE q.conflict IS NOT NULL
               RETURN DISTINCT q.conflict AS v } AS permitSide,
     COLLECT { MATCH (prohibitPolicy)-[:INHERITS_FROM*0..5]->(q:Policy) WHERE q.conflict IS NOT NULL
               RETURN DISTINCT q.conflict AS v } AS prohibitSide
WITH action, permit, permitPolicy, prohibit, prohibitPolicy, assetNames, p,
     CASE WHEN size(permitSide) = 0 THEN ['invalid'] ELSE permitSide END +
     CASE WHEN size(prohibitSide) = 0 THEN ['invalid'] ELSE prohibitSide END AS inForce
WITH action, permit, permitPolicy, prohibit, prohibitPolicy, assetNames, p,
     [v IN ['perm', 'prohibit', 'invalid'] WHERE v IN inForce] AS strategies
RETURN action, permit.ruleId AS permitRuleId, permitPolicy.name AS permitPolicy,
       prohibit.ruleId AS prohibitRuleId, prohibitPolicy.name AS prohibitPolicy, strategies,
       CASE WHEN size(strategies) > 1 THEN 'void: no strategy agreed'
            WHEN strategies[0] = 'perm' THEN 'permission prevails'
            WHEN strategies[0] = 'prohibit' THEN 'prohibition prevails'
            ELSE 'void: invalid' END AS outcome,
       size(assetNames) AS assetCount, assetNames[0..5] AS assets, p
ORDER BY outcome, action, assetCount DESC, permitRuleId, prohibitRuleId;

// ## Policies affected by a change to a policy

/*
 * @name           Policies affected by a change to a policy
 * @description    Returns every policy that inherits from a given policy,
 *                 directly or through other policies, walking INHERITS_FROM
 *                 downwards at most five levels, with the shortest
 *                 inheritance route, how many routes there are, and the
 *                 conflict strategies in force for each inheriting policy:
 *                 its own `conflict` and those of every policy it inherits
 *                 from, along any route.
 * @params         policyId - The policyId of the policy about to change. Look
 *                     one up by name first: MATCH (p:Policy) WHERE
 *                     toLower(p.name) CONTAINS toLower($text) RETURN
 *                     p.policyId, p.name, p.kind.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per inheriting policy: policyId, policy, kind,
 *                 levelsDown, routes, ownStrategy, strategies (the distinct
 *                 values in force; `invalid` when none is set anywhere),
 *                 onCollision (the single strategy in force, or `void` where
 *                 they disagree), assignee (the policy-level assignee, if
 *                 any), ownRules, and p, the shortest inheritance route, for
 *                 display. Ordered by levelsDown and policy.
 * @usage          Use before editing or retiring a policy that others build
 *                 on: every row's rules change with it, including agreements
 *                 already granted. A policy reached by two routes inherits
 *                 from two parents, and a parent's strategy can make a
 *                 collision void even where the policy states its own.
 *                 Bounded at five levels; too small a bound leaves deep
 *                 descendants out.
 * @tags           policy, inheritance, conflict strategy, dependency, graph
 * @sample         Bundled sample data only: $policyId = 'POL-0017' (Customer
 *                 data domain terms) returns 18 rows: eight policies one
 *                 level down (six product policies and two agreements), nine
 *                 two levels down and one three levels down.
 */
MATCH p = (d:Policy)-[:INHERITS_FROM*1..5]->(:Policy {policyId: $policyId})
WITH d, p ORDER BY length(p)
WITH d, count(p) AS routes, min(length(p)) AS levelsDown, collect(p)[0] AS p
WITH d, routes, levelsDown, p,
     COLLECT { MATCH (d)-[:INHERITS_FROM*0..5]->(q:Policy) WHERE q.conflict IS NOT NULL
               RETURN DISTINCT q.conflict AS v } AS inForce
WITH d, routes, levelsDown, p,
     CASE WHEN size(inForce) = 0 THEN ['invalid'] ELSE [v IN ['perm', 'prohibit', 'invalid'] WHERE v IN inForce] END AS strategies
OPTIONAL MATCH (d)-[:ASSIGNEE]->(who:Party)
RETURN d.policyId AS policyId, d.name AS policy, d.kind AS kind, levelsDown, routes,
       d.conflict AS ownStrategy, strategies,
       CASE WHEN size(strategies) = 1 THEN strategies[0] ELSE 'void' END AS onCollision,
       who.name AS assignee, COUNT { (d)-[:HAS_RULE]->(:Rule) } AS ownRules, p
ORDER BY levelsDown, policy;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT policyId_Policy_key IF NOT EXISTS FOR (n:Policy) REQUIRE (n.policyId) IS NODE KEY;
CREATE CONSTRAINT ruleId_Rule_key IF NOT EXISTS FOR (n:Rule) REQUIRE (n.ruleId) IS NODE KEY;
CREATE CONSTRAINT assetId_Asset_key IF NOT EXISTS FOR (n:Asset) REQUIRE (n.assetId) IS NODE KEY;
CREATE CONSTRAINT partyId_Party_key IF NOT EXISTS FOR (n:Party) REQUIRE (n.partyId) IS NODE KEY;
CREATE CONSTRAINT constraintId_Constraint_key IF NOT EXISTS FOR (n:Constraint) REQUIRE (n.constraintId) IS NODE KEY;
