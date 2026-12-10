# IT Service Graph — Tests

Expected results of every query in `QUERIES.cypher` on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it.

## How to run

1. Use a disposable Neo4j 5.21+ database (Aura or local). No APOC or GDS is needed.
2. Import the sample data through the Import flow from `ONTOLOGY.json`: all thirteen CSVs in `sample-data/`. Every node and relationship is mapped; nothing needs adding by hand.
3. No `SETUP.md` statements exist; run the queries straight after the import.
4. Run each query in `QUERIES.cypher` with the parameters below and compare against the section of the same name. Check the invariant first: it is the contract. The expected values are a convenience that holds for the CSVs as committed.
5. `SHOW CONSTRAINTS` should list the seven node keys at the end of `QUERIES.cypher`. The reference ontology also flags as required the `name` of every label, `BusinessService.tier`, `Component.type`, `Component.lifecycle`, `API.type`, `API.lifecycle`, `InfrastructureResource.type` and `DEPENDS_ON.mode`; note whether Import creates existence constraints for them.

The CSVs are written by a seeded, deterministic generator kept outside the package (`generate.py`, seed 20261210, standard library only), and every figure below was derived from the CSVs by an independent script (`expected.py`) and observed in a Relate test-mode run.

## Sample-data profile

### Counts

| Label | Nodes |
| ----- | ----- |
| `BusinessService` | 30 (tier 1: 7, tier 2: 12, tier 3: 11) |
| `System` | 60 |
| `Domain` | 8 |
| `Component` | 600 (service 529, website 45, library 15, data-pipeline 11; production 491, deprecated 65, experimental 44) |
| `API` | 300 (openapi 176, grpc 65, asyncapi 35, graphql 24) |
| `InfrastructureResource` | 250 (database 102, cache 48, s3-bucket 48, message-broker 24, search-index 23, kubernetes-cluster 4, cdn 1) |
| `Team` | 40 |

| Relationship | Count | Source |
| ------------ | ----- | ------ |
| `SUPPORTED_BY` (BusinessService → Component) | 38 | `business_service_support.csv` |
| `DEPENDS_ON` (Component → Component) | 308 | `component_dependencies.csv` (all primary) |
| `DEPENDS_ON` (Component → InfrastructureResource) | 719 | `component_resource_dependencies.csv` (709 primary, 10 failover) |
| `DEPENDS_ON` (InfrastructureResource → InfrastructureResource) | 131 | `resource_dependencies.csv` (all primary) |
| `PROVIDES_API` (Component → API) | 300 | `api_providers.csv` |
| `CONSUMES_API` (Component → API) | 248 | `api_consumers.csv` |
| `PART_OF` (Component → System) | 600 | `components.csv` |
| `PART_OF` (API → System) | 300 | `apis.csv` |
| `PART_OF` (InfrastructureResource → System) | 250 | `infrastructure_resources.csv` |
| `PART_OF` (System → Domain) | 60 | `systems.csv` |
| `OWNED_BY` (Component → Team) | 595 | `components.csv` (5 components have no owner) |
| `OWNED_BY` (InfrastructureResource → Team) | 250 | `infrastructure_resources.csv` |
| `OWNED_BY` (System → Team) | 60 | `systems.csv` |

Identifiers are Backstage entity references (`component:default/<name>`, `api:default/<name>`, `resource:default/<name>`, `system:default/<name>`, `domain:default/<name>`, `group:default/<name>`); business services are `BS-001` to `BS-030`. The entry's data scale asked for 300 users; the reference ontology has no person label (no query needs one, and the scope fence with the identity-and-access entry keeps `User` out), so none are generated.

### How the data was generated

A hand-built seeded core of 17 systems carries every pattern the queries look for; a procedural background of 43 systems fills the catalogue to scale.

**Seeded patterns.**

- **S1, shared cache with a failover near miss.** `session-cache` (a cache, running on `core-cluster-eu`) sits behind four business services through four different components: Online checkout (BS-001, tier 1) via storefront-web → checkout-api → checkout-service; Customer accounts (BS-002, tier 1) via account-portal → profile-api → profile-service; Product search (BS-003, tier 2) via search-web → search-query-api → search-query-service → recommendations-api → recommendation-service; Order tracking (BS-004, tier 2) via tracking-web directly. Near miss: Gift cards (BS-005, tier 3) reaches it through giftcard-service, which holds a primary DEPENDS_ON on `session-cache` and a failover DEPENDS_ON on `session-cache-dr` (also a cache, running on `core-cluster-us`).
- **S2, one broker on every card-payments route.** Card payments (BS-006, tier 1) has two entry components, payment-page and payments-mobile-bff. Four distinct routes lead from them to a message broker — two through payment-authoriser, one through fraud-scorer, one through payment-intent-service — and all four end at `payments-broker`; no other broker is reachable. Near miss: payment-authoriser is on two of the four routes, not all. payment-authoriser also holds a primary DEPENDS_ON on `payments-db` and a failover on `payments-db-replica`; payment-intent-service depends on `payments-db` with no failover.
- **S3, one dependency loop with a near loop.** Order fulfilment (BS-007, tier 2): inventory-service consumes reservations-api, provided by reservation-service, which depends on allocation-service, which consumes stock-api, provided by inventory-service — a loop of three components and two APIs, five steps. Near loop: picking → packing → dispatch, and dispatch consumes pick-events-api, which is provided by pick-event-publisher, not by picking, so the chain does not close.
- **S4, three chains from storefront to ledger.** From the storefront system to the ledger system there are exactly three dependency routes within the bound, of 5, 6 and 7 dependency steps: through checkout-service and payment-authoriser to ledger-postings-api; through order-service, order-events-relay and invoice-service to ledger-reconciliation-api; and through returns-service, refund-service, refund-queue-consumer and refund-worker to ledger-postings-api. Nothing in the ledger system depends back on the storefront system.
- **S5, unowned components.** Five components have no OWNED_BY: legacy-address-validator (on the Customer accounts tree, tier 1), order-events-relay and refund-queue-consumer (on the Online checkout tree, tier 1), search-synonyms-loader (on the Product search tree only, tier 2), and checkout-ab-test-ui (experimental, on no business service's tree).

**Background.** 43 systems over eight domains (commerce, customer, marketing, fulfilment, payments, finance, data, platform), 26 more teams, and 23 more business services (tiers shuffled from four tier 1, nine tier 2 and ten tier 3). Components are websites, services, workers and data pipelines named after their system, plus 15 shared libraries. Dependencies are layered so that the background contains no loop: within a system, front ends call services and services call workers; across systems, a layer-one service consumes APIs only from systems one level further from the customer (customer-facing → payments, finance and data → platform). Background components never depend on seeded components or seeded resources, so the seeded patterns keep their exact shape; seeded and background resources alike may run on the shared clusters (`core-cluster-eu`, `core-cluster-us`, `batch-cluster`). Eight background components hold a failover dependency on a second resource of the same type (ten failover dependencies in all, two of them seeded), so failover is not unique to the seeds.

**Background noise.** Business-service dependency trees reach 3 to 55 nodes within ten steps, at most 8 steps deep, so the ten-step bound is never reached. The shared clusters sit behind most business services (core-cluster-eu 20, batch-cluster 18, core-cluster-us 14), which keeps the infrastructure ranking from being a clean detector of the seeded cache: `session-cache` ranks fourth. Several background resources sit behind three or four business services.

## Business service overview

**Parameters:** `$businessServiceId = 'BS-006'`

**Invariant:** returns one row per entry component of the business service and nothing else: for Card payments, its two seeded entry components.

**Expected:** 2 rows — payment-page (website, production, critical) and payments-mobile-bff (service, production, critical); both in system card-payments, domain payments, owned by payments-core; business service Card payments, tier 1.

**Sensitivity:** `$businessServiceId = 'BS-001'` returns 1 row, storefront-web (system storefront, domain commerce, team web-platform). An unknown identifier returns no rows.

## Infrastructure behind the most business services

**Parameters:** `$limit = 10`

**Invariant:** the shared clusters rank above every other resource, and `session-cache` ranks above every non-cluster resource, with exactly the five S1 business services (two of them tier 1).

**Expected:** 10 rows, in order: core-cluster-eu (20 services, 7 tier 1), batch-cluster (18, 4), core-cluster-us (14, 2), session-cache (5, 2: Online checkout, Customer accounts, Product search, Order tracking, Gift cards), observability-db-3 (4, 2), api-gateway-db-2 (4, 1), api-gateway-index (4, 1), developer-portal-events (4, 1), observability-events (3, 3), ci-cd-index (3, 1).

**Sensitivity:** the tail is background noise and ties are broken by resource name: developer-portal-bucket and developer-portal-cache also have 3 services, 1 of them tier 1. With `$limit = 4` the result is the three clusters and `session-cache`.

## Outage impact on business services

**Parameters:** `$targetId = 'resource:default/session-cache'`

**Invariant:** returns exactly the five S1 business services; the four whose routes run only through primary dependencies are `outage`, and Gift cards, whose only route passes through giftcard-service's primary dependency on `session-cache` while it also holds a failover on `session-cache-dr`, is `covered by failover`.

**Expected:** 5 rows, outages first then by tier and name: Customer accounts (tier 1, outage, 4 hops: Customer accounts → account-portal → profile-api → profile-service → session-cache), Online checkout (tier 1, outage, 4 hops: → storefront-web → checkout-api → checkout-service → session-cache), Order tracking (tier 2, outage, 2 hops: → tracking-web → session-cache), Product search (tier 2, outage, 6 hops: → search-web → search-query-api → search-query-service → recommendations-api → recommendation-service → session-cache), Gift cards (tier 3, covered by failover, 4 hops: → giftcard-web → giftcards-api → giftcard-service → session-cache). Each of these routes is the only shortest one.

**Sensitivity:**

- `$targetId = 'resource:default/payments-broker'` returns 2 rows, both outages: Card payments (4 hops) and Online checkout (6 hops, via checkout-service → payment-authorisation-api → payment-authoriser). Card payments has four tied shortest routes to the broker (S2), so which one p shows is not fixed; the hop count is.
- `$targetId = 'resource:default/session-cache-dr'` returns 1 row, Gift cards, covered by failover (losing the standby leaves the primary).
- `$targetId = 'resource:default/payments-db'` returns 2 rows: Card payments as an outage (4 hops, through payment-intent-service, which has no failover) and Online checkout as covered by failover (6 hops, through payment-authoriser, which fails over to payments-db-replica).
- `$targetId = 'component:default/payment-authoriser'` returns 2 rows, both outages: Card payments (3 hops) and Online checkout (5 hops).
- `$targetId = 'resource:default/core-cluster-eu'` returns 20 rows: 19 outages and Gift cards covered by failover, because session-cache-dr runs on core-cluster-us and so does not itself depend on the failed cluster.

## Single points of failure for a business service

**Parameters:** `$businessServiceId = 'BS-006'`, `$resourceType = 'message-broker'`

**Invariant:** returns `payments-broker` and nothing else: every one of the four S2 routes from Card payments to a message broker ends there, while each intermediate component — payment-authoriser included, on two of the four routes — can be routed around, and neither entry component is on every route.

**Expected:** 1 row — payments-broker (InfrastructureResource, message-broker, owned by platform-sre), 4 steps from the service. p is a 4-step route from Card payments to payments-broker; four routes tie, so which one p shows is not fixed.

**Sensitivity:**

- `$resourceType = 's3-bucket'` returns 3 rows — payment-page (1 step), fraud-scorer (3) and fraud-model-store (4): only one route reaches a bucket, so every component and resource on it is a single point of failure.
- `$resourceType = 'database'` returns no rows: the nearest database is payments-db, reached through payment-page → payment-authorisation-api → payment-authoriser, and every node on that route can be routed around — payment-page through payments-mobile-bff, payment-authoriser through payment-intent-service, and payments-db itself through payment-authoriser's failover on payments-db-replica.
- `$businessServiceId = 'BS-005'`, `$resourceType = 'cache'` returns 2 rows, giftcard-web and giftcard-service, but neither cache: the failover pair means no single cache is on every route.
- `$businessServiceId = 'BS-001'`, `$resourceType = 'cache'` returns 3 rows — storefront-web, checkout-service and session-cache.

## Dependency cycles

**Parameters:** `$limit = 25`

**Invariant:** returns the S3 loop and no other: three components (allocation-service, inventory-service, reservation-service) and two APIs (stock-api, reservations-api), five steps. The near loop through picking, packing and dispatch is not returned, and the background contributes nothing.

**Expected:** 1 row — anchor `component:default/allocation-service`, loop stock-api → inventory-service → reservations-api → reservation-service → allocation-service, 3 components, 5 steps.

**Sensitivity:** `$limit` has no effect above 1 on this data. Each of the three loop members finds the same loop as its shortest; the rows collapse to one keyed by the member set.

## Dependency chain between two systems

**Parameters:** `$fromSystemId = 'system:default/storefront'`, `$toSystemId = 'system:default/ledger'`

**Invariant:** returns the three S4 chains, one each of 5, 6 and 7 dependency steps, every one starting at storefront-web and ending at a ledger API.

**Expected:** 3 rows:

1. 5 steps: storefront → storefront-web → checkout-api → checkout-service → payment-authorisation-api → payment-authoriser → ledger-postings-api → ledger (PART_OF, CONSUMES_API, PROVIDES_API, CONSUMES_API, PROVIDES_API, CONSUMES_API, PART_OF).
2. 6 steps: storefront → storefront-web → orders-api → order-service → order-events-relay → invoicing-api → invoice-service → ledger-reconciliation-api → ledger.
3. 7 steps: storefront → storefront-web → returns-api → returns-service → refunds-api → refund-service → refund-queue-consumer → refund-worker → ledger-postings-api → ledger.

These are the only three routes within the bound, so none of them depends on tie-breaking.

**Sensitivity:** swapping the parameters (`ledger` to `storefront`) returns no rows. `$fromSystemId = 'system:default/checkout'` with the same target returns the 5-step chain shortened to 3 steps (checkout-service → payment-authorisation-api → payment-authoriser → ledger-postings-api).

## Unowned components on critical dependency trees

**Parameters:** `$maxTier = 1`

**Invariant:** returns exactly the three S5 components on tier-1 trees — legacy-address-validator, order-events-relay and refund-queue-consumer — and neither search-synonyms-loader (tier-2 tree only) nor checkout-ab-test-ui (on no tree).

**Expected:** 3 rows, by fewest steps then name:

| Component | Criticality | Lifecycle | System (owning team) | Business services | Fewest steps |
| --------- | ----------- | --------- | -------------------- | ----------------- | ------------ |
| legacy-address-validator | medium | deprecated | customer-accounts (accounts-team) | Customer accounts (tier 1) | 4 |
| order-events-relay | high | production | orders (orders-team) | Online checkout (tier 1) | 4 |
| refund-queue-consumer | medium | production | refunds (payments-core) | Online checkout (tier 1) | 6 |

Each p is the only shortest route to its component: Customer accounts → account-portal → profile-api → profile-service → legacy-address-validator; Online checkout → storefront-web → orders-api → order-service → order-events-relay; Online checkout → storefront-web → returns-api → returns-service → refunds-api → refund-service → refund-queue-consumer.

**Sensitivity:** `$maxTier = 2` adds search-synonyms-loader (low, production, product-search, search-relevance; Product search (tier 2), 4 steps) for 4 rows; `$maxTier = 3` returns the same 4. checkout-ab-test-ui is never returned.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `BusinessService` and `SUPPORTED_BY` are added concepts, not Backstage kinds or relations; the description of a business service as reached through entry-point components is this package's reading of IT service-management practice.
- TODO(review): inferred description — `BusinessService.tier`: integer tiers with 1 the most critical, and the note that organisations commonly use three or four tiers, are a stipulation; confirm against the organisation's service-tier scheme.
- TODO(review): inferred description — `Component.criticality` `one_of` (`critical`, `high`, `medium`, `low`) is a stipulated scale, not a Backstage field.
- TODO(review): inferred description — `DEPENDS_ON.mode` `one_of` (`primary`, `failover`) and the rule that a primary dependency is covered when its dependant holds a failover on another node of the same label and type are this package's stipulation; Backstage's dependsOn carries no mode.
- TODO(review): inferred description — `InfrastructureResource.type` values (database, cache, message-broker, s3-bucket, search-index, cdn, kubernetes-cluster) and the reading that resources of one type are interchangeable for failover.
- TODO(review): inferred description — aliases drawn from IT service-management vocabulary rather than Backstage: `BusinessService` (Customer-facing service, Business service offering), `System` (Application service, Application), `InfrastructureResource` (Technical service, Infrastructure component), `Team` (Support group), `Component` (Software component, Application component), `API` (Interface, Service interface), `Domain` (Business domain), and `tier` (Service tier, Business criticality). The CSDM terms are used as names only and may not match a given ServiceNow instance's configuration.
- TODO(review): inferred description — relationship counts: at most one `PART_OF` per component, API, resource and system, and at most one `OWNED_BY` per component, resource and system, follow Backstage's single `spec.system`, `spec.domain` and `spec.owner` fields; at least one `SUPPORTED_BY` per business service is a stipulation.
- TODO(review): the ten-step bound on business-service walks and the eight-step bound on cycles and system routes are starting points with no strong prior; a deep estate may need more.
- TODO(review): "Dependency cycles" uses `SHORTEST 1` from a component back to itself. It runs on Relate 1.6.0; whether Neo4j/Aura accepts a shortest-path selector whose start and end are the same node is unconfirmed (only the legacy `shortestPath` function is known to reject it). Run it once on Aura; the invariant above does not change.
