// # Identity and Access — Query Guidance

// Cypher for the `iam-effective-access` use case. Every query references only
// labels, relationship types and properties defined in the reference ontology
// (`ONTOLOGY.json`), and no query writes to the database. The queries resolve
// direct and nested group membership and role assignment into the access a
// user effectively holds: what a user can do, every route that grants one
// permission, which disabled or departed users still hold sensitive access,
// who a change to a role reaches, which users break a separation-of-duties
// rule, and where group nesting loops back on itself.

// ## Prerequisites

// - **Neo4j 5.21 or later (including Aura), Cypher 5.** The walks use
//   quantified path patterns and the `SHORTEST 1` path selector, and two
//   queries use `COLLECT {}` or `COUNT {}` subqueries. No APOC and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own identity data mapped onto
//   the reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `User.userId`, `Group.groupId`,
//   `Role.roleId`, `Permission.permissionId`, `Resource.resourceId`,
//   `Application.applicationId` and `SoDRule.ruleId` unique, so every query
//   anchored on one of them starts from an index seek.
// - **How access is resolved.** A user holds a permission when some role
//   grants it and that role is `ASSIGNED` either to the user directly or to a
//   group the user reaches by following `MEMBER_OF` from user to group and on
//   from group to containing group. Every walk below follows `MEMBER_OF`
//   forwards, from member to container, and `ASSIGNED`, `GRANTS` and `ON`
//   forwards. Membership hops count the `MEMBER_OF` relationships on a route:
//   0 for a direct assignment, 1 for a group the user belongs to directly.
// - **Variable-length bounds cannot be parameterised in Cypher.** Each walk
//   carries a literal bound of six `MEMBER_OF` hops. A bound that is too
//   small makes access held through deep nesting look absent; raise the
//   literal if any result reaches exactly six hops.
// - **Nesting can loop.** A loop of groups makes a walk able to revisit a
//   group, so the route queries keep only routes that visit each node once.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   user, permission or role they mean, or take one from an earlier query's
//   output. Do not invent identifiers.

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

// ## Effective access of a user

/*
 * @name           Effective access of a user
 * @description    Resolves every permission one user effectively holds: through
 *                 roles ASSIGNED to the user directly, and through roles
 *                 ASSIGNED to any group the user reaches over up to six
 *                 MEMBER_OF hops. Returns one row per permission with the
 *                 resource it is ON, that resource's sensitivity and
 *                 application, the roles that grant it, how many distinct
 *                 routes reach it, and the fewest membership hops among them.
 * @params         userId - The userId of the user. Look one up by sign-in name
 *                     first if the user gives one: MATCH (u:User) WHERE
 *                     u.userName = $userName RETURN u.userId, u.displayName,
 *                     u.status.
 *                 limit - Maximum rows. Integer. Start at 100; if the result has
 *                     exactly that many rows, raise it or narrow the question
 *                     to one sensitivity or application.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per permission: permissionId, permission name,
 *                 action, resource, sensitivity, application, viaRoles (the
 *                 granting role names), routes (distinct routes that visit
 *                 each node once) and fewestMembershipHops (0 means held
 *                 through a direct assignment). Ordered from restricted to
 *                 public, then by resource and action.
 * @usage          The starting point for an access review of one person. A
 *                 permission with several routes keeps its access when any
 *                 one route is removed; pass it to "Why does this user have
 *                 this access?" to see the routes. A permission reached only
 *                 at many membership hops is typical of access nobody meant
 *                 to grant.
 * @tags           user, effective access, entitlement review, nested groups
 * @sample         Bundled sample data only: $userId =
 *                 '5718f895-d655-438e-ba13-54276978de50' (Ana Becker),
 *                 $limit = 100 returns 53 rows; Payroll database: admin is
 *                 held through 3 routes and 2 roles.
 */
MATCH (u:User {userId: $userId})
MATCH p = (u)-[:MEMBER_OF]->{0,6}()-[:ASSIGNED]->(r:Role)-[:GRANTS]->(perm:Permission)
WITH perm, r, p, nodes(p) AS ns
WHERE all(i IN range(0, size(ns) - 2) WHERE NOT ns[i] IN ns[i + 1..])
WITH perm, collect(DISTINCT r.name) AS viaRoles, count(p) AS routes,
     min(length(p)) - 2 AS fewestMembershipHops
MATCH (perm)-[:ON]->(res:Resource)-[:BELONGS_TO]->(app:Application)
RETURN perm.permissionId AS permissionId, perm.name AS permission, perm.action AS action,
       res.name AS resource, res.sensitivity AS sensitivity, app.name AS application,
       viaRoles, routes, fewestMembershipHops
ORDER BY CASE sensitivity WHEN 'restricted' THEN 0 WHEN 'confidential' THEN 1
              WHEN 'internal' THEN 2 ELSE 3 END, resource, action
LIMIT $limit;

// ## Why does this user have this access?

/*
 * @name           Why does this user have this access?
 * @description    Returns every route by which one user holds one permission:
 *                 a direct role assignment, or a chain of up to six MEMBER_OF
 *                 hops through nested groups to a group the granting role is
 *                 ASSIGNED to, then GRANTS to the permission and ON to its
 *                 resource. Each route visits each node once.
 * @params         userId - The userId of the user.
 *                 permissionId - The permissionId of the permission. Take it
 *                     from "Effective access of a user".
 *                 limit - Maximum routes. Integer. Start at 25; routes between
 *                     one user and one permission are usually few, and a
 *                     result that reaches the limit is itself a finding about
 *                     how tangled the nesting is.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per route: user, status, permission, application,
 *                 sensitivity, membershipHops, viaGroups (group names in
 *                 order from the user outwards), assignedTo ('direct', or the
 *                 group the role is assigned to), role, and p, the route
 *                 itself, for display. Ordered by membershipHops.
 * @usage          Use to explain an access, or to plan its removal: the access
 *                 survives until every route is cut, so removing the user from
 *                 one group, or one assignment, may change nothing. A route
 *                 through many groups, or through a group whose name suggests
 *                 a finished project, is the usual sign of access granted by
 *                 accident. Membership hops measure nesting depth, not how
 *                 legitimate a route is.
 * @tags           user, permission, route, nested groups, path
 * @sample         Bundled sample data only: $userId =
 *                 '5718f895-d655-438e-ba13-54276978de50' (Ana Becker),
 *                 $permissionId = 'PERM-1636' (Payroll database: admin),
 *                 $limit = 25 returns 3 rows: direct, via Payroll DBAs, and
 *                 via Infrastructure Operations EU, Payroll migration 2019
 *                 and Payroll platform admins.
 */
MATCH (u:User {userId: $userId}), (perm:Permission {permissionId: $permissionId})
MATCH p = (u)-[:MEMBER_OF]->{0,6}(holder)-[:ASSIGNED]->(r:Role)-[:GRANTS]->(perm)-[:ON]->(res:Resource)
WITH u, perm, res, r, holder, p, nodes(p) AS ns
WHERE all(i IN range(0, size(ns) - 2) WHERE NOT ns[i] IN ns[i + 1..])
OPTIONAL MATCH (res)-[:BELONGS_TO]->(app:Application)
RETURN u.displayName AS user, u.status AS status, perm.name AS permission,
       app.name AS application, res.sensitivity AS sensitivity,
       length(p) - 3 AS membershipHops,
       [n IN nodes(p) WHERE n:Group | n.displayName] AS viaGroups,
       CASE WHEN holder = u THEN 'direct' ELSE holder.displayName END AS assignedTo,
       r.name AS role, p
ORDER BY membershipHops, viaGroups
LIMIT $limit;

// ## Orphaned access

/*
 * @name           Orphaned access
 * @description    Finds users whose status marks them as no longer entitled to
 *                 access — disabled or departed — who still effectively hold a
 *                 permission ON a resource of the chosen sensitivities,
 *                 through a direct role assignment or up to six MEMBER_OF hops
 *                 of group membership. One row per user.
 * @params         statuses - User status values to treat as no longer
 *                     entitled. List of strings from active, disabled,
 *                     departed. Start with ['disabled', 'departed'].
 *                 sensitivities - Resource sensitivity values to report. List
 *                     of strings from public, internal, confidential,
 *                     restricted. Start with ['restricted', 'confidential'],
 *                     the levels an access review concentrates on.
 *                 limit - Maximum rows. Integer. Start at 100 and work through
 *                     the result from the top.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per user: userId, user, status, userType,
 *                 department, sensitiveResources (distinct resources
 *                 reached), restrictedResources, viaRoles and resources
 *                 (resource names with their sensitivity, restricted first).
 *                 Ordered by restrictedResources, then sensitiveResources,
 *                 descending.
 * @usage          Use for leaver and mover clean-up. Each row is access to
 *                 revoke or to justify; pass the user and a permission to
 *                 "Why does this user have this access?" to find what to
 *                 remove. A user with only internal or public access drops
 *                 out under the starting sensitivities; widen them to see it.
 * @tags           orphaned access, leavers, account lifecycle, lookup
 * @sample         Bundled sample data only: $statuses = ['disabled',
 *                 'departed'], $sensitivities = ['restricted',
 *                 'confidential'], $limit = 100 returns 5 rows: Julia Keller,
 *                 Yusuf Lambert, Dan Lopez, Ana Lefevre and Dina Vogel.
 */
MATCH (u:User)
WHERE u.status IN $statuses
MATCH (u)-[:MEMBER_OF]->{0,6}()-[:ASSIGNED]->(r:Role)-[:GRANTS]->(:Permission)-[:ON]->(res:Resource)
WHERE res.sensitivity IN $sensitivities
WITH u, res, collect(DISTINCT r.name) AS roles
ORDER BY CASE res.sensitivity WHEN 'restricted' THEN 0 WHEN 'confidential' THEN 1
              WHEN 'internal' THEN 2 ELSE 3 END, res.name
WITH u, collect(res.name + ' (' + res.sensitivity + ')') AS resources,
     count(res) AS sensitiveResources,
     sum(CASE WHEN res.sensitivity = 'restricted' THEN 1 ELSE 0 END) AS restrictedResources,
     reduce(acc = [], rs IN collect(roles) | acc + [x IN rs WHERE NOT x IN acc]) AS viaRoles
RETURN u.userId AS userId, u.displayName AS user, u.status AS status, u.userType AS userType,
       u.department AS department, sensitiveResources, restrictedResources, viaRoles, resources
ORDER BY restrictedResources DESC, sensitiveResources DESC, user
LIMIT $limit;

// ## Blast radius of a role change

/*
 * @name           Blast radius of a role change
 * @description    Walks backwards from one role to every user who holds it:
 *                 users it is ASSIGNED to directly, and users who reach a
 *                 group it is ASSIGNED to over up to six MEMBER_OF hops. For
 *                 each user it returns the route with the fewest membership
 *                 hops. These are the users who gain any permission the role
 *                 is about to grant, and lose any it stops granting.
 * @params         roleId - The roleId of the role. Look one up by name first:
 *                     MATCH (r:Role) WHERE r.name CONTAINS $text RETURN
 *                     r.roleId, r.name.
 *                 limit - Maximum rows. Integer. Start at 200; if the result
 *                     has exactly that many rows, the role reaches more users
 *                     than a change ticket should, and the count matters more
 *                     than the list.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per user: userId, user, status, department,
 *                 membershipHops (0 for a direct assignment), viaGroups (group
 *                 names from the user outwards), assignedTo ('direct', or the
 *                 group the role is assigned to), and p, the route itself, for
 *                 display. Ordered by membershipHops, then user.
 * @usage          Use before adding a permission to a role, or before
 *                 assigning the role to another group: users at several
 *                 membership hops are the ones the change owner rarely
 *                 expects. A user may hold the role through other routes as
 *                 well; only the one with fewest hops is shown, and which of
 *                 several equally short routes appears is not fixed. A bound
 *                 that is too small leaves deeply nested users out.
 * @tags           role, blast radius, change impact, nested groups, path
 * @sample         Bundled sample data only: $roleId = 'ROLE-1024' (Bank
 *                 payment file release), $limit = 200 returns 12 rows: 1
 *                 direct, 3 at 1 hop via Treasury Payments, 6 at 2 hops and
 *                 2 contractors at 3 hops via Cash Management Contractors.
 */
MATCH (r:Role {roleId: $roleId})
MATCH p = SHORTEST 1 (u:User)-[:MEMBER_OF]->{0,6}(holder)-[:ASSIGNED]->(r)
RETURN u.userId AS userId, u.displayName AS user, u.status AS status, u.department AS department,
       length(p) - 1 AS membershipHops,
       [n IN nodes(p) WHERE n:Group | n.displayName] AS viaGroups,
       CASE WHEN holder = u THEN 'direct' ELSE holder.displayName END AS assignedTo,
       p
ORDER BY membershipHops, user
LIMIT $limit;

// ## Toxic combinations

/*
 * @name           Toxic combinations
 * @description    Finds users who effectively hold both permissions of a pair
 *                 that a separation-of-duties rule forbids together: two
 *                 permissions the same SoDRule COVERS and that are linked by
 *                 CONFLICTS_WITH. Each side may be held through a direct role
 *                 assignment or up to six MEMBER_OF hops, and each is shown by
 *                 its route with the fewest membership hops.
 * @params         limit - Maximum rows. Integer. Start at 100; every row is a
 *                     breach to remediate or to record as an accepted risk, so
 *                     a result at the limit means the rule set needs triage by
 *                     severity first.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per rule, conflicting pair and user: ruleId, rule,
 *                 severity, userId, user, status, permissionA and
 *                 permissionB (the CONFLICTS_WITH pair, read from its start
 *                 to its end), hopsA and hopsB (fewest membership hops to
 *                 each), throughNestedGroup (true when either side is reached
 *                 only through a group nested in another group), and pa and
 *                 pb, the two routes themselves, for display. Ordered by
 *                 severity, critical first.
 * @usage          The conflict is in the pair, not in either permission:
 *                 holding one side is normal. Rows with throughNestedGroup
 *                 true are the ones a review of direct memberships misses.
 *                 CONFLICTS_WITH is stored once per pair and walked here from
 *                 its start; if the user's data records each conflict in both
 *                 directions, every breach appears twice. Where a rule
 *                 applies within one legal entity, only pairs inside one
 *                 entity are linked, so the same two actions in different
 *                 entities are rightly not reported.
 * @tags           separation of duties, SoD, toxic combination, path
 * @sample         Bundled sample data only: $limit = 100 returns 4 rows:
 *                 Daria Tanaka and Jana Varga (SOD-001), Priya Mori (SOD-002)
 *                 and Nina Ziegler (SOD-003); Jana Varga and Nina Ziegler
 *                 only through nested groups.
 */
MATCH (rule:SoDRule)-[:COVERS]->(a:Permission)-[:CONFLICTS_WITH]->(b:Permission)<-[:COVERS]-(rule)
MATCH pa = SHORTEST 1 (u:User)-[:MEMBER_OF]->{0,6}()-[:ASSIGNED]->(:Role)-[:GRANTS]->(a)
MATCH pb = SHORTEST 1 (u)-[:MEMBER_OF]->{0,6}()-[:ASSIGNED]->(:Role)-[:GRANTS]->(b)
WITH rule, a, b, u, pa, pb, length(pa) - 2 AS hopsA, length(pb) - 2 AS hopsB
RETURN rule.ruleId AS ruleId, rule.name AS rule, rule.severity AS severity,
       u.userId AS userId, u.displayName AS user, u.status AS status,
       a.name AS permissionA, b.name AS permissionB, hopsA, hopsB,
       (hopsA >= 2 OR hopsB >= 2) AS throughNestedGroup, pa, pb
ORDER BY CASE severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
         ruleId, user
LIMIT $limit;

// ## Group nesting cycles

/*
 * @name           Group nesting cycles
 * @description    Finds loops in group nesting: a group that, by following
 *                 MEMBER_OF from group to containing group, comes back to
 *                 itself within six hops. Every member of any group in a loop
 *                 is a member of all of them, so each receives every role
 *                 ASSIGNED to any group in the loop. Each loop is reported
 *                 once, anchored on its group with the smallest groupId.
 * @params         limit - Maximum loops. Integer. Start at 50; nesting should
 *                     contain no loops at all, so any row is a fault to fix.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per loop: anchorGroupId, anchorGroup, cycle (group
 *                 names around the loop, ending where it started), groups
 *                 (the number of groups in the loop), rolesInLoop (roles
 *                 ASSIGNED to any group in it), directUserMembers (distinct
 *                 users who are direct members of a group in it, each
 *                 counted once however many of its groups they belong to),
 *                 and p, the loop itself, for display. Ordered by loop size.
 * @usage          A loop usually comes from two teams each adding the other's
 *                 group for convenience. Break it at the MEMBER_OF link nobody
 *                 can justify, then re-run "Blast radius of a role change" for
 *                 the roles it carried. A loop longer than six groups is not
 *                 found; raise the literal bound if the directory nests
 *                 deeper than that.
 * @tags           groups, nesting, cycle, directory hygiene, path
 * @sample         Bundled sample data only: $limit = 50 returns 2 rows:
 *                 Finance Systems Admins and ERP Support contain each other,
 *                 and Sales EMEA Distribution, CRM Power Users, CRM Reporting
 *                 and Sales Global Distribution form a loop of four.
 */
MATCH p = (g:Group)-[:MEMBER_OF]->{1,6}(g)
WITH g, p, nodes(p) AS ns
WHERE all(n IN ns[1..-1] WHERE n.groupId > g.groupId)
  AND all(i IN range(1, size(ns) - 3) WHERE NOT ns[i] IN ns[i + 1..-1])
RETURN g.groupId AS anchorGroupId, g.displayName AS anchorGroup,
       [n IN ns | n.displayName] AS cycle, length(p) AS groups,
       COLLECT { MATCH (m:Group)-[:ASSIGNED]->(r:Role) WHERE m IN ns RETURN DISTINCT r.name } AS rolesInLoop,
       COUNT { MATCH (u:User)-[:MEMBER_OF]->(m:Group) WHERE m IN ns RETURN DISTINCT u } AS directUserMembers,
       p
ORDER BY groups, anchorGroupId
LIMIT $limit;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT userId_User_key IF NOT EXISTS FOR (n:User) REQUIRE (n.userId) IS NODE KEY;
CREATE CONSTRAINT groupId_Group_key IF NOT EXISTS FOR (n:Group) REQUIRE (n.groupId) IS NODE KEY;
CREATE CONSTRAINT roleId_Role_key IF NOT EXISTS FOR (n:Role) REQUIRE (n.roleId) IS NODE KEY;
CREATE CONSTRAINT permissionId_Permission_key IF NOT EXISTS FOR (n:Permission) REQUIRE (n.permissionId) IS NODE KEY;
CREATE CONSTRAINT resourceId_Resource_key IF NOT EXISTS FOR (n:Resource) REQUIRE (n.resourceId) IS NODE KEY;
CREATE CONSTRAINT applicationId_Application_key IF NOT EXISTS FOR (n:Application) REQUIRE (n.applicationId) IS NODE KEY;
CREATE CONSTRAINT ruleId_SoDRule_key IF NOT EXISTS FOR (n:SoDRule) REQUIRE (n.ruleId) IS NODE KEY;
