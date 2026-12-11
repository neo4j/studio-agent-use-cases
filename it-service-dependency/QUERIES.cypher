// # IT Service Graph — Query Guidance

// Cypher for the `it-service-dependency` use case. Every query references only
// labels, relationship types and properties defined in the reference ontology
// (`ONTOLOGY.json`), and no query writes to the database. The queries start
// from a business service, then follow its dependencies down: what an outage
// of one component or resource takes down, which single components or
// resources a service cannot route around, where dependencies loop back on
// themselves, how two systems are connected, and which components on the most
// critical services have no owning team.

// ## Prerequisites

// - **Neo4j 5.21 or later (including Aura), Cypher 5.** The path queries use
//   quantified path patterns and the `SHORTEST k` path selector, and three
//   queries use `COLLECT {}` subqueries. No APOC and no GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the
//   bundled `sample-data/` CSVs, or the user's own catalogue mapped onto the
//   reference ontology. No `SETUP.md` statements are needed.
// - The node keys in `ONTOLOGY.json` make `BusinessService.businessServiceId`,
//   `System.systemId`, `Domain.domainId`, `Component.componentId`,
//   `API.apiId`, `InfrastructureResource.resourceId` and `Team.teamId` unique,
//   so every query anchored on one of them starts from an index seek.
// - **Direction of dependency.** A dependant needs what it points at:
//   `DEPENDS_ON` and `CONSUMES_API` are walked forwards, and `PROVIDES_API` is
//   walked backwards, from an API to the component that provides it. Every
//   dependency walk below uses the same predicate on the relationship's start
//   or end node to keep that direction.
// - **Variable-length bounds cannot be parameterised in Cypher.** Each walk
//   carries a literal bound: ten dependency steps below a business service's
//   entry components, eight in the cycle and route queries. A bound that is too
//   small makes a dependant look unaffected or a route look absent; raise the
//   literal if results stop at exactly the bound.
// - Anchors are parameters, never hardcoded identifiers. Ask the user which
//   business service, component, resource or system they mean, or take one
//   from an earlier query's output. Do not invent identifiers.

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

// ## Business service overview

/*
 * @name           Business service overview
 * @description    Returns the entry components of one business service — the
 *                 components it is SUPPORTED_BY, through which it reaches its
 *                 users directly — with each component's type, lifecycle and
 *                 criticality, the system and domain it is PART_OF, and the
 *                 team it is OWNED_BY.
 * @params         businessServiceId - The businessServiceId of the business
 *                     service. Look one up by name first if the user gives a
 *                     name: MATCH (b:BusinessService) RETURN b.businessServiceId,
 *                     b.name, b.tier.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per entry component: the business service's name and
 *                 tier, componentId, component name, type, lifecycle,
 *                 criticality, system, domain and owning team. System, domain
 *                 and team are null where the relationship is missing.
 * @usage          The starting point for the dependency queries below: it
 *                 names the components every walk starts from. A null owning
 *                 team on an entry component is an ownership gap in itself.
 * @tags           business service, component, ownership, lookup
 * @sample         Bundled sample data only: $businessServiceId = 'BS-006'
 *                 (Card payments, tier 1) returns 2 rows — payment-page
 *                 (website) and payments-mobile-bff (service), both in the
 *                 card-payments system of the payments domain, owned by
 *                 payments-core.
 */
MATCH (bs:BusinessService {businessServiceId: $businessServiceId})-[:SUPPORTED_BY]->(c:Component)
OPTIONAL MATCH (c)-[:PART_OF]->(s:System)
OPTIONAL MATCH (s)-[:PART_OF]->(d:Domain)
OPTIONAL MATCH (c)-[:OWNED_BY]->(t:Team)
RETURN bs.name AS businessService, bs.tier AS tier,
       c.componentId AS componentId, c.name AS component, c.type AS type,
       c.lifecycle AS lifecycle, c.criticality AS criticality,
       s.name AS system, d.name AS domain, t.name AS owningTeam
ORDER BY component;

// ## Infrastructure behind the most business services

/*
 * @name           Infrastructure behind the most business services
 * @description    Ranks infrastructure resources by how many business services
 *                 depend on them, directly or through any chain of components
 *                 and APIs: DEPENDS_ON and CONSUMES_API followed forwards,
 *                 PROVIDES_API backwards, at most ten steps below each
 *                 service's entry components. Failover dependencies count as
 *                 dependencies here.
 * @params         limit - Number of resources to return. Start at 10; the
 *                     ranking is only useful at the top.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per resource: resourceId, name, type, the number of
 *                 business services that depend on it, how many of those are
 *                 tier 1, and their names. Ordered by services, then tier-1
 *                 services.
 * @usage          Use to decide which resources to check first with Outage
 *                 impact on business services. Shared platform resources
 *                 (clusters, shared caches and brokers) rise to the top by
 *                 design. The walk is bounded at ten steps; too small a bound
 *                 undercounts deep estates. On a large estate, scope it to
 *                 tier-1 services by adding WHERE bs.tier = 1.
 * @tags           infrastructure, blast radius, ranking, business service
 * @sample         Bundled sample data only: $limit = 10 returns 10 rows,
 *                 headed by core-cluster-eu (20 business services, 7 tier 1),
 *                 batch-cluster (18) and core-cluster-us (14), with
 *                 session-cache fourth (5 services, 2 tier 1).
 */
MATCH (bs:BusinessService)
MATCH SHORTEST 1 (bs)-[:SUPPORTED_BY]->(:Component)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE (r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x)){0,10}
      (res:InfrastructureResource)
WITH res, collect(DISTINCT bs) AS services
RETURN res.resourceId AS resourceId, res.name AS resource, res.type AS type,
       size(services) AS businessServices,
       size([s IN services WHERE s.tier = 1]) AS tier1Services,
       [s IN services | s.name] AS serviceNames
ORDER BY businessServices DESC, tier1Services DESC, resource
LIMIT $limit;

// ## Outage impact on business services

/*
 * @name           Outage impact on business services
 * @description    Given one failed component or infrastructure resource,
 *                 returns every business service that depends on it, with the
 *                 dependency route from the service down to the failure. Walks
 *                 DEPENDS_ON and CONSUMES_API forwards and PROVIDES_API
 *                 backwards, at most ten steps below the entry components.
 *                 Classifies each service as an outage when some route uses
 *                 only primary dependencies that no failover covers, and as
 *                 covered by failover when every route passes through a
 *                 failover dependency, or through a primary dependency whose
 *                 dependant also holds a failover DEPENDS_ON on another node of
 *                 the same label and type that does not itself depend on the
 *                 failed node.
 * @params         targetId - The componentId or resourceId of the failed node.
 *                     Take one from Infrastructure behind the most business
 *                     services, or ask the user what failed.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per affected business service: businessServiceId,
 *                 name, tier, impact ('outage' or 'covered by failover'),
 *                 hops, the names along the route, and p, the route itself,
 *                 for display. For an outage p is the shortest route of
 *                 uncovered primary dependencies; otherwise the shortest route
 *                 of any kind. Outages first, then by tier.
 * @usage          Use for incident triage and change planning. Covered by
 *                 failover assumes the failover target is healthy and sized
 *                 to take the load; it is a lead to check, not a guarantee.
 *                 A DEPENDS_ON without a mode counts as primary. The walk is
 *                 bounded at ten steps: too small a bound reports affected
 *                 services as unaffected. Routes are by fewest steps, not by
 *                 traffic.
 * @tags           outage, impact, failover, dependency, business service, path
 * @sample         Bundled sample data only: $targetId =
 *                 'resource:default/session-cache' returns 5 rows — Online
 *                 checkout, Customer accounts, Product search and Order
 *                 tracking as outages, and Gift cards covered by failover.
 */
OPTIONAL MATCH (fr:InfrastructureResource {resourceId: $targetId})
OPTIONAL MATCH (fc:Component {componentId: $targetId})
WITH coalesce(fr, fc) AS failed
WHERE failed IS NOT NULL
WITH failed, COLLECT {
  MATCH (x)-[:DEPENDS_ON {mode: 'failover'}]->(alt), (x)-[cov:DEPENDS_ON {mode: 'primary'}]->(y)
  WHERE alt <> y AND alt.type = y.type AND labels(alt) = labels(y)
    AND NOT EXISTS {
      MATCH SHORTEST 1 (alt)
            ((a)-[q:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(b)
               WHERE (q:PROVIDES_API AND endNode(q) = a) OR (NOT q:PROVIDES_API AND startNode(q) = a)){0,10}
            (failed)
    }
  RETURN DISTINCT cov
} AS covered
MATCH anyRoute = SHORTEST 1 (bs:BusinessService)-[:SUPPORTED_BY]->(:Component)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE (r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x)){0,10}
      (failed)
OPTIONAL MATCH hard = SHORTEST 1 (bs)-[:SUPPORTED_BY]->(:Component)
      ((x2)-[r2:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y2)
         WHERE ((r2:PROVIDES_API AND endNode(r2) = x2) OR (NOT r2:PROVIDES_API AND startNode(r2) = x2))
           AND coalesce(r2.mode, 'primary') = 'primary' AND NOT r2 IN covered){0,10}
      (failed)
WITH bs, coalesce(hard, anyRoute) AS p, hard IS NOT NULL AS outage
RETURN bs.businessServiceId AS businessServiceId, bs.name AS businessService, bs.tier AS tier,
       CASE WHEN outage THEN 'outage' ELSE 'covered by failover' END AS impact,
       length(p) AS hops, [n IN nodes(p) | n.name] AS route, p
ORDER BY outage DESC, tier, businessService;

// ## Single points of failure for a business service

/*
 * @name           Single points of failure for a business service
 * @description    For one business service and one type of infrastructure
 *                 (for example message-broker), returns the components and
 *                 infrastructure resources that every dependency route from the
 *                 service to any resource of that type passes through: the
 *                 nodes whose failure alone would cut the service off from all
 *                 of that infrastructure. Finds the shortest route to the
 *                 nearest resource of the type, then keeps each node on it for
 *                 which no route avoiding that node reaches a resource of the
 *                 type. Walks DEPENDS_ON and CONSUMES_API forwards and
 *                 PROVIDES_API backwards, at most ten steps below the entry
 *                 components.
 * @params         businessServiceId - The businessServiceId of the business
 *                     service to check.
 *                 resourceType - An InfrastructureResource.type value, such as
 *                     database, cache or message-broker. List the values in
 *                     use with MATCH (r:InfrastructureResource) RETURN DISTINCT
 *                     r.type.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per single point of failure: its id, name, label and
 *                 type, the owning team, its position (steps from the
 *                 service), and p, the shortest route from the service to the
 *                 nearest resource of the type, for display; every single
 *                 point of failure lies on it. No rows when every node on that
 *                 route can be routed around, or when the service reaches no
 *                 resource of the type.
 * @usage          Use when reviewing a service's resilience one infrastructure
 *                 type at a time. Entry components are candidates too: a
 *                 service with one entry component has it as a single point of
 *                 failure for every type. Failover dependencies count as
 *                 routes, so a resource with a failover alternative of the
 *                 same type is not reported. The walk is bounded at ten steps:
 *                 too small a bound hides alternative routes and overstates
 *                 the result.
 * @tags           single point of failure, resilience, dependency, path
 * @sample         Bundled sample data only: $businessServiceId = 'BS-006'
 *                 (Card payments) and $resourceType = 'message-broker' return
 *                 1 row, payments-broker, 4 steps from the service.
 */
MATCH (bs:BusinessService {businessServiceId: $businessServiceId})
MATCH route = SHORTEST 1 (bs)-[:SUPPORTED_BY]->(:Component)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE (r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x)){0,10}
      (t:InfrastructureResource {type: $resourceType})
WITH bs, route, t ORDER BY length(route), t.resourceId LIMIT 1
UNWIND range(1, length(route)) AS i
WITH bs, route, i, nodes(route)[i] AS c
WHERE c:Component OR c:InfrastructureResource
WITH bs, route, i, c
WHERE NOT EXISTS {
  MATCH SHORTEST 1 (bs)-[:SUPPORTED_BY]->(e:Component WHERE e <> c)
        ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
           WHERE ((r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x))
             AND y <> c){0,10}
        (:InfrastructureResource {type: $resourceType})
}
OPTIONAL MATCH (c)-[:OWNED_BY]->(team:Team)
RETURN coalesce(c.componentId, c.resourceId) AS id, c.name AS name,
       CASE WHEN c:Component THEN 'Component' ELSE 'InfrastructureResource' END AS label,
       c.type AS type, team.name AS owningTeam, i AS stepsFromService, route AS p
ORDER BY stepsFromService;

// ## Dependency cycles

/*
 * @name           Dependency cycles
 * @description    Finds loops in which components depend on one another and
 *                 come back to where they started, following DEPENDS_ON and
 *                 CONSUMES_API forwards and PROVIDES_API backwards over
 *                 components and APIs only, two to eight steps long. Takes the
 *                 shortest loop through each component, drops loops that pass
 *                 through a node twice, and reports each distinct loop once,
 *                 keyed by its set of components.
 * @params         limit - Maximum loops to return. Start at 25; a healthy
 *                     catalogue has few, and many usually means a modelling
 *                     convention (such as mutual DEPENDS_ON for co-deployed
 *                     components) worth fixing first.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per loop: the smallest componentId in it as its
 *                 anchor, the names around the loop in dependency order, the
 *                 number of components in it, its length in steps, and p, the
 *                 loop itself, for display. Shortest loops first.
 * @usage          Use to find circular dependencies that make start-up order,
 *                 failure recovery and change sequencing fragile. A loop
 *                 through a failover dependency is still reported. Because
 *                 each component contributes only its shortest loop, a longer
 *                 loop through the same components can stay hidden until the
 *                 short one is broken; re-run after fixing. Loops longer than
 *                 eight steps are not found.
 * @tags           cycle, circular dependency, component, API, path
 * @sample         Bundled sample data only: $limit = 25 returns 1 row, the
 *                 five-step loop anchored on allocation-service through
 *                 stock-api, inventory-service, reservations-api and
 *                 reservation-service.
 */
MATCH (c:Component)
MATCH p = SHORTEST 1 (c)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE ((r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x))
           AND (y:Component OR y:API)){2,8}
      (c)
WITH c, p, nodes(p)[1..] AS loop
WHERE all(i IN range(0, size(loop) - 2) WHERE NOT loop[i] IN loop[i + 1..])
WITH c, p, COLLECT { UNWIND loop AS n WITH n WHERE n:Component RETURN n.componentId AS id ORDER BY id } AS members
ORDER BY c.componentId
WITH members, collect(p)[0] AS p
RETURN members[0] AS anchorComponentId, [n IN nodes(p)[1..] | n.name] AS loop,
       size(members) AS components, length(p) AS steps, p
ORDER BY steps, anchorComponentId
LIMIT $limit;

// ## Dependency chain between two systems

/*
 * @name           Dependency chain between two systems
 * @description    Shows how one system depends on another: up to three
 *                 shortest dependency routes from a component, API or resource
 *                 PART_OF the first system to one PART_OF the second, walking
 *                 DEPENDS_ON and CONSUMES_API forwards and PROVIDES_API
 *                 backwards, one to eight steps. A route never re-enters the
 *                 first system and never leaves the second once it reaches it;
 *                 routes that visit a node twice are dropped.
 * @params         fromSystemId - The systemId of the dependent system.
 *                 toSystemId - The systemId of the system it may depend on.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per route: the number of dependency steps (the two
 *                 PART_OF hops at the ends are not counted), the names along
 *                 it from system to system, the relationship types in order,
 *                 and p, the route itself, for display. Shortest first. No
 *                 rows when the first system does not depend on the second
 *                 within the bound; swap the parameters to test the reverse.
 * @usage          Use when someone asks how two systems are connected, or why
 *                 a change in one broke the other. Routes are by fewest steps,
 *                 not by traffic. Direction matters: the query answers whether
 *                 the first depends on the second. Too small a bound reports
 *                 connected systems as unconnected.
 * @tags           route, system, dependency, shortest path, path
 * @sample         Bundled sample data only: $fromSystemId =
 *                 'system:default/storefront' and $toSystemId =
 *                 'system:default/ledger' return 3 rows, of 5, 6 and 7
 *                 dependency steps; the reverse direction returns no rows.
 */
MATCH (a:System {systemId: $fromSystemId})
MATCH (b:System {systemId: $toSystemId})
WITH a, b,
     COLLECT { MATCH (m)-[:PART_OF]->(a) RETURN m } AS aMembers,
     COLLECT { MATCH (m)-[:PART_OF]->(b) RETURN m } AS bMembers
MATCH p = SHORTEST 3 (a)<-[:PART_OF]-(:Component|API|InfrastructureResource)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE ((r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x))
           AND NOT y IN aMembers AND NOT x IN bMembers){1,8}
      (:Component|API|InfrastructureResource)-[:PART_OF]->(b)
WITH p, nodes(p) AS ns
WHERE all(i IN range(0, size(ns) - 2) WHERE NOT ns[i] IN ns[i + 1..])
RETURN length(p) - 2 AS dependencySteps, [n IN ns | n.name] AS route,
       [rel IN relationships(p) | type(rel)] AS relationshipTypes, p
ORDER BY dependencySteps;

// ## Unowned components on critical dependency trees

/*
 * @name           Unowned components on critical dependency trees
 * @description    Finds components with no OWNED_BY relationship to a team
 *                 that a business service of the given tier or more critical
 *                 depends on: reachable from the service's entry components
 *                 through DEPENDS_ON and CONSUMES_API forwards and
 *                 PROVIDES_API backwards, at most ten steps down. Tier 1 is
 *                 the most critical.
 * @params         maxTier - Least critical tier to include. Start at 1 (the
 *                     most critical services) and raise to widen the review.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unowned component: componentId, name,
 *                 criticality, lifecycle, the system it is PART_OF and that
 *                 system's owning team (the natural candidate owner), the
 *                 business services that depend on it with their tiers, the
 *                 fewest steps from any of them, and p, the shortest route
 *                 from the most critical of them, for display.
 * @usage          Use to close ownership gaps before an incident does. An
 *                 unowned component that no business service at the chosen
 *                 tier reaches is not returned. The walk is bounded at ten
 *                 steps: too small a bound misses deep components.
 * @tags           ownership, governance, business service, dependency, path
 * @sample         Bundled sample data only: $maxTier = 1 returns 3 rows —
 *                 legacy-address-validator (Customer accounts),
 *                 order-events-relay and refund-queue-consumer (both Online
 *                 checkout).
 */
MATCH p = SHORTEST 1 (bs:BusinessService WHERE bs.tier <= $maxTier)-[:SUPPORTED_BY]->(:Component)
      ((x)-[r:DEPENDS_ON|CONSUMES_API|PROVIDES_API]-(y)
         WHERE (r:PROVIDES_API AND endNode(r) = x) OR (NOT r:PROVIDES_API AND startNode(r) = x)){0,10}
      (c:Component)
WHERE NOT EXISTS { (c)-[:OWNED_BY]->(:Team) }
WITH c, bs, p ORDER BY bs.tier, length(p), bs.name
WITH c, collect(bs.name + ' (tier ' + toString(bs.tier) + ')') AS businessServices,
     min(length(p)) AS fewestSteps, collect(p)[0] AS p
OPTIONAL MATCH (c)-[:PART_OF]->(s:System)
OPTIONAL MATCH (s)-[:OWNED_BY]->(owner:Team)
RETURN c.componentId AS componentId, c.name AS component, c.criticality AS criticality,
       c.lifecycle AS lifecycle, s.name AS system, owner.name AS systemOwningTeam,
       businessServices, fewestSteps, p
ORDER BY fewestSteps, component;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`.
// They are listed here to check the live database with `SHOW CONSTRAINTS`,
// not to be created by hand.

CREATE CONSTRAINT businessServiceId_BusinessService_key IF NOT EXISTS FOR (n:BusinessService) REQUIRE (n.businessServiceId) IS NODE KEY;
CREATE CONSTRAINT componentId_Component_key IF NOT EXISTS FOR (n:Component) REQUIRE (n.componentId) IS NODE KEY;
CREATE CONSTRAINT apiId_API_key IF NOT EXISTS FOR (n:API) REQUIRE (n.apiId) IS NODE KEY;
CREATE CONSTRAINT resourceId_InfrastructureResource_key IF NOT EXISTS FOR (n:InfrastructureResource) REQUIRE (n.resourceId) IS NODE KEY;
CREATE CONSTRAINT systemId_System_key IF NOT EXISTS FOR (n:System) REQUIRE (n.systemId) IS NODE KEY;
CREATE CONSTRAINT teamId_Team_key IF NOT EXISTS FOR (n:Team) REQUIRE (n.teamId) IS NODE KEY;
CREATE CONSTRAINT domainId_Domain_key IF NOT EXISTS FOR (n:Domain) REQUIRE (n.domainId) IS NODE KEY;
