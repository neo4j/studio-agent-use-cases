# IT Service Graph: Dependencies and Outage Impact

See which business services a failing database, cache or service takes down, which single dependencies a service cannot route around, and who owns the software on your most critical paths — built on the entity model of the Backstage software catalogue.

## Overview

### IT operations and service reliability

Every customer-facing service — ordering online, paying by card, tracking a delivery — runs on a stack of software that no single team sees whole. A web front end calls APIs provided by back-end services, those services call other services and depend on databases, caches and message brokers, and those in turn run on shared compute clusters. Site reliability engineers, platform teams, IT operations and service-management teams, and enterprise architects all need to reason about that stack, each from a different end.

The hard questions are about connections rather than individual items:

- When a shared resource fails, which business services go down, and which survive because a failover takes over?
- Which single component or resource would cut a service off from a whole kind of infrastructure?
- Where do services depend on each other in a loop, making start-up order and recovery fragile?
- When two systems are connected, through which chain of services and APIs?
- Which software on a critical service's dependency chain has no team accountable for it?

Software catalogues such as Backstage already record much of this: what each component is, which APIs it provides and consumes, what it depends on, which system it belongs to and which team owns it. The answers only appear when those records are followed as a network.

### What it helps with

The reference ontology connects business services to the software and infrastructure behind them, so questions that span many hops become single questions.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| An incident has started in one resource and nobody knows the business impact | Following dependencies upwards from the failed component or resource lists every business service that relies on it, with the chain in between, and separates services that go down from those a failover protects |
| Shared infrastructure concentrates risk in ways no one has measured | Counting the business services that depend on each resource, directly or through any chain, ranks the infrastructure whose failure would hurt most |
| A critical service may have a single point of failure | Comparing every dependency route from the service to a kind of infrastructure finds the components and resources that all of them pass through |
| Circular dependencies make recovery and change sequencing risky | Walking dependency chains back to their start finds loops among services and the APIs between them |
| Teams ask how one system can affect another | The shortest dependency chains between two systems show the services and APIs that connect them, and in which direction |
| Ownership gaps surface only during an outage | Components with no owning team on the dependency chains of the most critical services are listed with the system and team best placed to adopt them |

## Ontology

The reference ontology centres on software components. A business service is reached through its entry components; from there, components depend on other components and on infrastructure resources, and they connect through the APIs they provide and consume. Infrastructure resources can depend on other resources, such as a database running on a cluster. Every dependency says whether it is relied on in normal operation or held as a failover. Components, APIs and resources belong to systems, systems to business domains, and teams own components, resources and systems.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `BusinessService` | A service the organisation delivers to customers or staff, named in business terms and ranked by tier. Not a Backstage concept; added so that a technical failure can be stated as business impact. |
| `Component` | A piece of software built and run as a unit — a web site, a back-end service, a library or a data pipeline. Backstage's Component. |
| `API` | An interface a component exposes for others to call or subscribe to, such as a REST, gRPC or GraphQL interface or an event stream. Backstage's API. |
| `InfrastructureResource` | Infrastructure a component needs at runtime — a database, cache, message broker, storage bucket, search index, content delivery network or compute cluster. Backstage's Resource. |
| `System` | A set of components, APIs and resources that work together to perform one function and are changed together by one team. Backstage's System. |
| `Domain` | An area of the business whose systems share vocabulary and purpose, such as payments or fulfilment. Backstage's Domain. |
| `Team` | A team that owns systems, components and resources and is the point of contact when they fail. Backstage's Group, as a team. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `BusinessService` | `businessServiceId` | String | Unique identifier from the organisation's service catalogue |
| `BusinessService` | `name` | String | The service's business name, as its users know it |
| `BusinessService` | `tier` | Integer | Service tier set by the business; 1 is the most critical, larger numbers less critical |
| `Component` | `componentId` | String | Backstage entity reference of the component (kind, namespace and name, lower case) |
| `Component` | `name` | String | The component's catalogue name |
| `Component` | `type` | String | Kind of software, such as service, website, library or data pipeline; an open set |
| `Component` | `lifecycle` | String | Lifecycle stage: experimental, production or deprecated, or another stage the organisation defines |
| `Component` | `criticality` | String | How much harm the component's failure would do, as rated by its owning team: critical, high, medium or low. Added for this reference ontology. |
| `API` | `apiId` | String | Backstage entity reference of the API |
| `API` | `name` | String | The API's catalogue name |
| `API` | `type` | String | Format of the API's definition: openapi, asyncapi, graphql or grpc, or another the organisation defines |
| `API` | `lifecycle` | String | Lifecycle stage: experimental, production or deprecated, or another stage the organisation defines |
| `InfrastructureResource` | `resourceId` | String | Backstage entity reference of the resource |
| `InfrastructureResource` | `name` | String | The resource's catalogue name |
| `InfrastructureResource` | `type` | String | Kind of infrastructure, such as database, cache, message broker, storage bucket, search index, content delivery network or compute cluster; resources of one type can stand in for each other in a failover |
| `System` | `systemId` | String | Backstage entity reference of the system |
| `System` | `name` | String | The system's catalogue name |
| `Domain` | `domainId` | String | Backstage entity reference of the domain |
| `Domain` | `name` | String | The domain's catalogue name |
| `Team` | `teamId` | String | Backstage entity reference of the team |
| `Team` | `name` | String | The team's catalogue name |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `SUPPORTED_BY` | `BusinessService` → `Component` | The service reaches its users directly through this component, such as a web front end. Every business service has at least one; a component may support several or none. |
| `DEPENDS_ON` | `Component` → `Component` | The first component needs the second to function, at runtime or at build time for a library. Many to many. |
| `DEPENDS_ON` | `Component` → `InfrastructureResource` | The component needs the resource to run, such as its database or the broker it publishes to. Many to many. |
| `DEPENDS_ON` | `InfrastructureResource` → `InfrastructureResource` | The first resource needs the second to operate, such as a cache running on a cluster. Many to many. |
| `PROVIDES_API` | `Component` → `API` | The component implements the API and hosts its endpoints, so every consumer of the API depends on it. An API is normally provided by one component. |
| `CONSUMES_API` | `Component` → `API` | The component calls or subscribes to the API and needs it to function. Many to many. |
| `PART_OF` | `Component` → `System` | The system the component belongs to; at most one. |
| `PART_OF` | `API` → `System` | The system that exposes the API; at most one. |
| `PART_OF` | `InfrastructureResource` → `System` | The system the resource serves; at most one. |
| `PART_OF` | `System` → `Domain` | The business domain the system belongs to; at most one. |
| `OWNED_BY` | `Component` → `Team` | The team accountable for the component; at most one. A component with none has no accountable team. |
| `OWNED_BY` | `InfrastructureResource` → `Team` | The team accountable for the resource; at most one, and there should be one. |
| `OWNED_BY` | `System` → `Team` | The team accountable for the system as a whole; at most one, and there should be one. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `DEPENDS_ON` (every pair) | `mode` | String | Whether the dependency is relied on in normal operation (primary) or held as a standby for when the primary target of the same kind is unavailable (failover). A primary dependency is covered when its dependant also holds a failover on another node of the same kind. Added for this reference ontology. |
