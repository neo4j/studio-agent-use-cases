---
name: multi-tier-supplier-risk
description: Analyse supply chain risk across every tier — manufacturers' finished products, the multi-level bill of materials beneath them, the tier-1 to tier-n suppliers and facilities that make each item, where those facilities are, the shipments that move material between them, and the specifications and certificates suppliers are held to — as a connected graph built from the Industrial Ontology Foundry (IOF) Core, Supply Chain and Certification ontologies, release 202603. For supply chain risk and resilience teams, procurement and category managers, and operations planners. Provides a reference ontology, bundled sample data, and Cypher for item sourcing lookups, supplier tiers behind a product, geographic concentration of a product's supply, the disruption blast radius of a facility or supplier outage, hidden single points of failure below tier 1, supply routes of a component to a plant with sanctioned-area screening, and certification gaps along a product's supply chain.
metadata:
  neo4j-card-title: "Supply Chain: Multi-tier Supplier Risk"
  neo4j-card-category: Manufacturing & Supply Chain
  neo4j-card-description: Built on the Industrial Ontology Foundry's supply chain ontologies, connect products, suppliers at every tier, facilities, shipments and certificates to see what an outage cuts off and which deep-tier dependencies tier-1 sourcing hides.
---

# Supply Chain: Multi-tier Supplier Risk

Use this skill for supply chain risk and resilience teams, procurement and category managers, and operations planners, and developers building on their data, who need to see past tier 1: which finished products depend on which suppliers and sites several tiers down, what one outage cuts off, how material actually reaches a plant, and where certification has lapsed along the chain.

Source references:

- <https://spec.industrialontologies.org/portal/release/202603/supplychain.html> — IOF Supply Chain Reference Ontology, release 202603
- <https://spec.industrialontologies.org/portal/release/202603/core.html> — IOF Core Ontology, release 202603
- <https://spec.industrialontologies.org/portal/release/202603/certification.html> — IOF Certification Ontology, release 202603
- <https://neo4j.com/developer/industry-use-cases/manufacturing/supply-chain-management/> — Neo4j supply chain management use cases

Disclaimer: this is an illustrative reference ontology with synthetic data, for demonstration. It is not a sanctions-screening system, a supplier qualification decision or a business-continuity plan. Treat query results as leads for a supply chain or compliance analyst to review, and do not present design choices or thresholds as proven guidance.

## Source ontology and license

The reference ontology is adapted from the **Industrial Ontology Foundry (IOF)** Core, Supply Chain and Certification ontologies, release 202603, published by the Industrial Ontology Foundry under the MIT License (the files are copyright the Open Applications Group). Its concepts — organisation, facility (factory, storage facility, distribution center), geospatial site, material trade item, material product, assembly, material component, raw material, shipment with its ship-from and ship-to locations, design and requirement specification, certificate and certifying body, and the agent roles manufacturer, supplier, carrier, distributor and others — come from IOF, and `reference` fields in `ONTOLOGY.json` link to the IOF concepts they draw on.

Be precise about the relationship: this is a simplification of IOF for a graph demo, not IOF itself, and it is not endorsed by the Industrial Ontology Foundry. Credit IOF as the source when explaining the reference ontology. The attribution, the copyright notices of the IOF files used, the MIT License text, and exactly what was taken and changed are in `NOTICE.md`.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: supply risk hides below tier 1. A product can look dual-sourced while every source of one board traces to a single deeper-tier supplier, and one resin plant several tiers down can stop more than one product family at once — only following the connections from product to part to supplier to site shows it.
- The reference ontology is built from a real-world source: the Industrial Ontology Foundry's Core, Supply Chain and Certification ontologies. It keeps IOF's concepts but flattens IOF's process-based view of supply into a standing SUPPLIES relationship, with shipments as the record of what actually moved.
- The bundled sample data is a synthetic network of manufacturers, suppliers several tiers deep, facilities in a fictional geography, shipments and certificates, which deliberately seeds each pattern the queries look for, alongside ordinary sourcing and near misses.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- Product structure: `Item {itemId, name, kind, unitOfMeasure, productFamily}` -[:COMPONENT_OF {quantity}]-> `Item`, read from component up to parent. Finished products are items whose `kind` is `material product`; below them sit `assembly`, `material component` and `raw material` items. `(Item)-[:SPECIFIED_BY]->(Specification {specificationId, name, kind})`, a design specification, which -[:REQUIRES]-> the requirement specifications every supplier of the item must be certified against.
- Sources and sites: `Organization {organizationId, name, kind}` -[:SUPPLIES {tier, share}]-> `Item` is the standing, approved supply relationship, with the tier counted from the manufacturer; the organisation -[:OPERATES]-> `Facility {facilityId, name, kind, gln}`, which -[:PRODUCES]-> the items made there and -[:LOCATED_AT]-> a `Location {locationId, name, kind, isSanctioned}`. Locations nest by -[:PART_OF]-> (city, province, country, trade region); a facility is in a sanctioned area when any location on its chain has `isSanctioned` true.
- Movements: `Shipment {shipmentId, shippedDate, deliveredDate}` -[:SHIPPED_FROM]-> and -[:SHIPPED_TO]-> a `Facility`, -[:CARRIES {quantity}]-> `Item`, and -[:CARRIED_BY]-> the carrier `Organization`.
- Certification: `(Organization)-[:HAS_CERTIFICATE]->(Certificate {certificateId, validFrom, validUntil})`, which -[:CERTIFIES_AGAINST]-> a requirement `Specification` and is -[:ISSUED_BY]-> a certifying body `Organization`. Renewal is a new certificate; expired ones stay on record.
- Conventions: tiers are integers from 1 (delivers to the manufacturer) downwards; `share` is a fraction from 0 to 1 per item; dates are `ZONED DATETIME` at midnight UTC (Import does not accept `DATE` for local CSV files), so compare with `datetime(...)`, never `date(...)`, and wrap values in `date()` for display.
- How it departs from IOF: IOF expresses supply through planned and manufacturing processes with inputs, outputs and participants; here that is flattened to SUPPLIES (organisation to item) and PRODUCES (facility to item), with shipments kept as the event layer. Agent roles, facility types, item types and specification types are `kind` values, not separate labels. Tier, share, validity dates, the sanctioned flag and product family are added; IOF does not define them.
- Scope: configurable products — options, constraints and variant resolution — belong to the Configurable Bill of Materials package; here a product's bill of materials is fixed. Routing over a road network belongs to EV Route Planning; routes here are chains of shipping lanes between facilities. Lot genealogy and recall tracing (which physical lots went into which shipped units) is not covered by this package or by any other in the catalog: items here are part numbers, not lots.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias such as `Vendor`, `Plant` or `Part` often names the user's equivalent), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| Product structure | `Item` with `COMPONENT_OF` | Part numbers linked component to parent, acyclic, with the finished products identifiable at the top |
| Source | `Organization` via `SUPPLIES` | A standing link from each supplier to each item it is approved for, ideally with its tier; without tiers, depth in the product structure stands in |
| Production site | `Facility` via `OPERATES` and `PRODUCES` | The physical sites that make each item, each tied to one operator, so an outage can be modelled per site or per supplier |
| Area | `Location` via `LOCATED_AT` and `PART_OF` | A containment hierarchy the sites roll up through, and a flag or list marking restricted areas |
| Movement | `Shipment` | Dated movements from one site to another, each naming what it carried |
| Compliance requirement and proof | `Specification` via `REQUIRES`, `Certificate` | What each item requires its suppliers to hold, and dated certificates per supplier against each requirement |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks about the IOF source, licensing, copyright or attribution, or exactly which parts of IOF were used and how they were changed |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Neo4j 5.21 or later (Aura and 2025.x releases included), Cypher 5: the queries use quantified path patterns, the `SHORTEST` path selector and `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries. No APOC or GDS.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding. Date parameters (`$since`, `$asOf`) must come from the user's own calendar, normally today, not from the sample.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of an `@sample` anchor (for example the `$productId` given for Supplier tiers behind a product) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Four queries return `p`, the path itself: the blast radius, hidden single points of failure, supply routes and certification gaps. Show it as a graph where the client can draw one, alongside the table of names.
- Outages are modelled as predicates, never by deleting data. "Alternative remains" means another facility is qualified to make the item, not that it has the capacity to cover the lost volume; say so when presenting a blast radius.
- Walks over the bill of materials and the location hierarchy are unbounded and rely on both being acyclic. If the user's data has a cycle in either, fix the data before trusting these queries. Shipping-lane routes are bounded at 4 legs; a source reported with no route may sit further out.
- A supply route is a chain of lanes used since a date, not the trace of one consignment, and fewest legs is not shortest distance or time. The sanctioned flag is whatever the user's own screening marks; never present it as a legal determination.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this surfaces
Tuning options
Validation approach
```
