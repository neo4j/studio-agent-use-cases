// # Multi-tier Supplier Risk — Query Guidance

// Cypher for the `multi-tier-supplier-risk` use case: who supplies what at every tier
// beneath a finished product, what one site or supplier outage cuts off, where a product
// depends on a single deep-tier supplier, how a component reaches a plant, where a
// product's supply is concentrated, and where certification has lapsed along the chain.
// Every query references only labels, relationship types and properties defined in the
// reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.21 or later (including Aura and 2025.x releases), Cypher 5. The queries use
//   quantified path patterns, the `SHORTEST` path selector (5.21 or later), and
//   `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries. No APOC or GDS.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the bundled
//   `sample-data/` CSVs, or the user's own data mapped onto the reference ontology. No
//   post-import setup is required.
// - The bill of materials (`COMPONENT_OF`) and the location hierarchy (`PART_OF`) are
//   acyclic by construction, so walks over them are unbounded and use `SHORTEST 1` to
//   reach each item or area once. Walks over shipping lanes can loop and are bounded.
// - Dates (`Shipment.shippedDate`, `Certificate.validFrom`, `Certificate.validUntil`)
//   are ZONED DATETIME at midnight UTC; only the calendar date carries meaning. Date
//   parameters are ISO calendar-date strings, compared through `datetime(...)`, never
//   `date(...)`: a datetime compared with a date is null.
// - Tiers are read from `SUPPLIES.tier`, counted from the manufacturer of the finished
//   product. Finished products are the items whose `kind` is `material product`.
// - Anchors are parameters, never hardcoded IDs. Ask the user which product, item,
//   facility or organisation they mean, or look one up by name, rather than inventing one.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Sources of an item

/*
 * @name           Sources of an item
 * @description    Lists every organisation that supplies one item, with the
 *                 tier and the share of the item's supply volume allocated to
 *                 it, and the facilities of that organisation that produce the
 *                 item, each with its country.
 * @params         itemId - Identifier of the item. Matches Item.itemId.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per supplier of the item: item, itemName, supplier,
 *                 supplierName, tier, share, and producingFacilities, a list of
 *                 {facility, country} maps. Ordered by share, largest first.
 * @usage          The starting lookup for any sourcing question about one part
 *                 number. A supplier with an empty producingFacilities list is
 *                 an approved source with no production site recorded for the
 *                 item, which is a data gap worth raising. The walk up the
 *                 location hierarchy to the country is unbounded and relies on
 *                 PART_OF being acyclic.
 * @tags           lookup, sourcing, supplier, item
 * @sample         Bundled sample data only: $itemId = 'ITM-02456' (Brake caliper
 *                 casting) returns 4 rows: ORG-0144 (share 0.48, FAC-0199 in
 *                 Aldoria), ORG-0165 (0.21, FAC-0227 in Morvessa), ORG-0092
 *                 (0.19, FAC-0120 in Durmont) and ORG-0121 (0.12, FAC-0165 in
 *                 Galvenor), all at tier 2.
 */
MATCH (i:Item {itemId: $itemId})
MATCH (o:Organization)-[s:SUPPLIES]->(i)
OPTIONAL MATCH (o)-[:OPERATES]->(f:Facility)-[:PRODUCES]->(i)
OPTIONAL MATCH (f)-[:LOCATED_AT]->(:Location)-[:PART_OF]->*(country:Location {kind: 'country'})
WITH i, o, s, f, country
ORDER BY f.facilityId
WITH i, o, s, collect(CASE WHEN f IS NOT NULL THEN {facility: f.facilityId, country: country.name} END) AS producingFacilities
RETURN i.itemId AS item, i.name AS itemName, o.organizationId AS supplier, o.name AS supplierName,
       s.tier AS tier, s.share AS share, producingFacilities
ORDER BY share DESC, supplier;

// ## Supplier tiers behind a product

/*
 * @name           Supplier tiers behind a product
 * @description    Profiles the supply chain beneath one finished product, tier
 *                 by tier: how many distinct items are sourced at each tier,
 *                 how many distinct organisations supply them, and how many of
 *                 those items have exactly one supplier.
 * @params         productId - Identifier of the finished product. Matches
 *                     Item.itemId on an item whose kind is 'material product'.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per tier: product, productName, tier, items,
 *                 supplierCount and soleSourcedItems. Ordered by tier.
 * @usage          Use to show how deep a product's visible supply chain goes
 *                 and where single sourcing sits, before drilling in with
 *                 Hidden single points of failure below tier 1. The walk down
 *                 the bill of materials is unbounded and relies on
 *                 COMPONENT_OF being acyclic; SHORTEST 1 reaches each item
 *                 once however many assemblies share it. Items with no
 *                 SUPPLIES relationship are not counted, so a tier that stops
 *                 short of the raw materials marks where supplier data ends.
 * @tags           aggregate, tier, sourcing, product
 * @sample         Bundled sample data only: $productId = 'PRD-0203' (Heat pump
 *                 HP-230 Plus) returns 5 rows, tiers 1 to 5, with 5, 21, 60,
 *                 111 and 143 items and 0, 1, 2, 4 and 2 sole-sourced items.
 */
MATCH (prod:Item {itemId: $productId, kind: 'material product'})
MATCH SHORTEST 1 (prod)<-[:COMPONENT_OF]-+(i:Item)
MATCH (o:Organization)-[s:SUPPLIES]->(i)
WITH prod, i, s.tier AS tier, collect(o) AS suppliers
UNWIND suppliers AS o
WITH prod, tier, count(DISTINCT i) AS items, count(DISTINCT o) AS supplierCount,
     count(DISTINCT CASE WHEN size(suppliers) = 1 THEN i END) AS soleSourcedItems
RETURN prod.itemId AS product, prod.name AS productName, tier, items, supplierCount, soleSourcedItems
ORDER BY tier;

// ## Geographic concentration of a product's supply

/*
 * @name           Geographic concentration of a product's supply
 * @description    For one finished product, rolls every item in its bill of
 *                 materials up to the areas where the item is produced, at a
 *                 chosen level of the location hierarchy, and ranks the areas
 *                 by how many items can only be made there.
 * @params         productId - Identifier of the finished product. Matches
 *                     Item.itemId on an item whose kind is 'material product'.
 *                 level - Level of the location hierarchy to roll up to, a
 *                     Location.kind value: 'city', 'province', 'country' or
 *                     'trade region'. Start at 'country', the level at which
 *                     trade restrictions, tariffs and border closures apply.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        Up to 10 rows, one per area: product, area,
 *                 itemsMadeHere (items with a producing facility in the area),
 *                 itemsOnlyMadeHere (items whose every producing facility is
 *                 in the area), sourcedItems (items with any producing
 *                 facility), pctOfItems and shallowestTier (the closest tier to
 *                 the manufacturer among the area's items). Ordered by
 *                 itemsOnlyMadeHere, then itemsMadeHere.
 * @usage          itemsOnlyMadeHere is the exposure: a disruption in that area
 *                 halts those items however many suppliers they have. Counts
 *                 are of distinct items, not of volume or spend. An item whose
 *                 facilities carry no location at the chosen level is left out
 *                 of the counts. The walks down the bill of materials and up
 *                 the location hierarchy are unbounded and rely on both being
 *                 acyclic. Remove the LIMIT to see every area.
 * @tags           aggregate, geography, concentration, product
 * @sample         Bundled sample data only: $productId = 'PRD-0502' and
 *                 $level = 'country' return 10 rows; the first is Corvania,
 *                 with 77 of 199 sourced items made there and 24 made only
 *                 there, against at most 3 for any other country.
 */
MATCH (prod:Item {itemId: $productId, kind: 'material product'})
MATCH SHORTEST 1 (prod)<-[:COMPONENT_OF]-+(i:Item)
MATCH (:Organization)-[s:SUPPLIES]->(i)
WITH prod, i, min(s.tier) AS tier
MATCH (f:Facility)-[:PRODUCES]->(i)
MATCH (f)-[:LOCATED_AT]->(:Location)-[:PART_OF]->*(area:Location {kind: $level})
WITH prod, i, tier, collect(DISTINCT area) AS areas
WITH prod, collect({tier: tier, areas: areas}) AS sourced
UNWIND sourced AS row
UNWIND row.areas AS area
WITH prod, size(sourced) AS sourcedItems, area,
     count(*) AS itemsMadeHere,
     sum(CASE WHEN size(row.areas) = 1 THEN 1 ELSE 0 END) AS itemsOnlyMadeHere,
     min(row.tier) AS shallowestTier
RETURN prod.itemId AS product, area.name AS area, itemsMadeHere, itemsOnlyMadeHere, sourcedItems,
       round(100.0 * itemsMadeHere / sourcedItems, 1) AS pctOfItems, shallowestTier
ORDER BY itemsOnlyMadeHere DESC, itemsMadeHere DESC, area
LIMIT 10;

// ## Disruption blast radius of a facility or supplier

/*
 * @name           Disruption blast radius of a facility or supplier
 * @description    Takes one facility, or every facility of one organisation,
 *                 out of service and finds each finished product that any of
 *                 their items goes into. A product is cut when some item on
 *                 the way has no other facility producing it; otherwise an
 *                 alternative remains. Returns, per product, the path from the
 *                 failed facility to the product through its worst-hit item.
 * @params         failedId - Identifier of the facility (Facility.facilityId)
 *                     or of the organisation (Organization.organizationId)
 *                     taken out. An organisation fails all the facilities it
 *                     OPERATES.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per finished product reached: product, productName,
 *                 family, status ('cut' or 'alternative remains'), via and
 *                 viaName (the failed facility's item the status rests on),
 *                 otherProducers (facilities outside the failed set that also
 *                 produce it), affectedItems (how many of the failed
 *                 facilities' items go into the product), and p, the path from
 *                 the failed facility through the item and its parent
 *                 assemblies to the product, for display. Cut products first.
 * @usage          The outage is a predicate, never a change to the data: the
 *                 failed facilities are excluded when counting other
 *                 producers. Run it for a facility to model a site event and
 *                 for its organisation to model a supplier failure; the two can
 *                 differ when the organisation has a second site. 'Alternative
 *                 remains' means another facility is qualified to produce the
 *                 item, not that it has the capacity to cover the lost volume.
 *                 The walk up the bill of materials is unbounded and relies on
 *                 COMPONENT_OF being acyclic; SHORTEST 1 reaches each product
 *                 once.
 * @tags           failure, disruption, blast radius, path, product
 * @sample         Bundled sample data only: $failedId = 'FAC-0588' returns 15
 *                 rows: the 10 Cordless drill and Robot vacuum products are cut
 *                 via ITM-02450 (Glass-filled polyamide resin, no other
 *                 producer), and the 5 Heat pump products keep an alternative
 *                 via ITM-02453 (PBT resin, 1 other producer).
 */
OPTIONAL MATCH (site:Facility {facilityId: $failedId})
OPTIONAL MATCH (:Organization {organizationId: $failedId})-[:OPERATES]->(owned:Facility)
WITH collect(DISTINCT site) + collect(DISTINCT owned) AS failed
UNWIND failed AS f
MATCH (f)-[:PRODUCES]->(i:Item)
WITH f, i, COUNT { (g:Facility)-[:PRODUCES]->(i) WHERE NOT g IN failed } AS otherProducers
MATCH p = SHORTEST 1 (f)-[:PRODUCES]->(i)-[:COMPONENT_OF]->+(prod:Item {kind: 'material product'})
WITH prod, f, i, otherProducers, p
ORDER BY otherProducers, length(p), i.itemId, f.facilityId
WITH prod, collect({item: i, otherProducers: otherProducers, path: p}) AS hits, count(DISTINCT i) AS affectedItems
WITH prod, hits[0] AS worst, affectedItems
RETURN prod.itemId AS product, prod.name AS productName, prod.productFamily AS family,
       CASE WHEN worst.otherProducers = 0 THEN 'cut' ELSE 'alternative remains' END AS status,
       worst.item.itemId AS via, worst.item.name AS viaName, worst.otherProducers AS otherProducers,
       affectedItems, worst.path AS p
ORDER BY status DESC, product;

// ## Hidden single points of failure below tier 1

/*
 * @name           Hidden single points of failure below tier 1
 * @description    Finds the items deep in one finished product's bill of
 *                 materials that have exactly one supplier, beneath a tier-1
 *                 item that itself has two or more: single sourcing the tier-1
 *                 view hides. Returns the path from the sole supplier through
 *                 the item and the multi-sourced tier-1 item to the product.
 * @params         productId - Identifier of the finished product. Matches
 *                     Item.itemId on an item whose kind is 'material product'.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per sole-sourced item: product, soleSupplier,
 *                 soleSupplierName, item, itemName, tier, supplierSites (the
 *                 sole supplier's facilities that produce the item),
 *                 multiSourcedTier1Items (the tier-1 items it sits beneath),
 *                 productsExposed (every finished product the item goes into),
 *                 and p, the path from the sole supplier to the product, for
 *                 display. Ordered by tier, then item.
 * @usage          A sole supplier is one organisation, however many sites it
 *                 runs: supplierSites above 1 survives a site outage but not a
 *                 supplier failure, which Disruption blast radius of a
 *                 facility or supplier shows for the organisation. Several
 *                 products sharing one sole supplier in productsExposed is
 *                 the convergence to look for. The walks down the bill of
 *                 materials are unbounded and rely on COMPONENT_OF being
 *                 acyclic.
 * @tags           failure, single source, tier, path, product
 * @sample         Bundled sample data only: $productId = 'PRD-0203' returns 9
 *                 rows; the first is ORG-0400, sole supplier at tier 2 of
 *                 ITM-02455 (Inverter control board) beneath the dual-sourced
 *                 module ITM-00016, from 2 sites, exposing PRD-0203 and
 *                 PRD-0704.
 */
MATCH (prod:Item {itemId: $productId, kind: 'material product'})
MATCH (t1:Item)-[:COMPONENT_OF]->(prod)
WHERE COUNT { (:Organization)-[:SUPPLIES]->(t1) } >= 2
MATCH SHORTEST 1 (t1)<-[:COMPONENT_OF]-+(i:Item)
MATCH (o:Organization)-[s:SUPPLIES]->(i)
WITH prod, t1, i, collect(o) AS suppliers, min(s.tier) AS tier
WHERE size(suppliers) = 1
WITH prod, i, suppliers[0] AS sole, tier, t1
ORDER BY t1.itemId
WITH prod, i, sole, tier, collect(t1) AS hiddenUnder
WITH prod, i, sole, tier, hiddenUnder, hiddenUnder[0] AS t1
MATCH p = SHORTEST 1 (sole)-[:SUPPLIES]->(i)-[:COMPONENT_OF]->+(t1)-[:COMPONENT_OF]->(prod)
RETURN prod.itemId AS product, sole.organizationId AS soleSupplier, sole.name AS soleSupplierName,
       i.itemId AS item, i.name AS itemName, tier,
       COUNT { (sole)-[:OPERATES]->(:Facility)-[:PRODUCES]->(i) } AS supplierSites,
       [m IN hiddenUnder | m.itemId] AS multiSourcedTier1Items,
       COLLECT { MATCH SHORTEST 1 (i)-[:COMPONENT_OF]->+(x:Item {kind: 'material product'})
                 RETURN DISTINCT x.itemId AS productId ORDER BY productId } AS productsExposed,
       p
ORDER BY tier, item;

// ## Supply routes of a component to a plant

/*
 * @name           Supply routes of a component to a plant
 * @description    For each facility that produces a component, finds the
 *                 shortest chain of shipping lanes, active since a given date,
 *                 that brings the component to a plant, either on its own or
 *                 built into an assembly. Flags routes that pass through a
 *                 facility in a sanctioned area.
 * @params         itemId - Identifier of the component. Matches Item.itemId.
 *                 plantId - Identifier of the receiving facility, normally the
 *                     manufacturer's plant. Matches Facility.facilityId.
 *                 since - Earliest ship date counted, as an ISO date string
 *                     ('YYYY-MM-DD'). Start six to twelve months back, about one
 *                     replenishment cycle; a starting point, not a rule.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per producing facility of the component: source,
 *                 supplier, supplierName, routeStatus ('through a sanctioned
 *                 area', 'clear', or 'no route since' the date), stops (the
 *                 facilities along the route), sanctionedStops, legs (the
 *                 number of shipments), and p, the route itself through each
 *                 shipment, for display. Sanctioned routes first.
 * @usage          A leg is any shipment since $since carrying the component or
 *                 an item it is built into, so a route can switch from the
 *                 component to its assembly where the assembly is made. A
 *                 route is a chain of lanes in use, not the trace of one
 *                 consignment: the legs need not be in date order. Routes are
 *                 fewest legs, not shortest distance or time. The route walk
 *                 is bounded at 4 legs because shipping lanes can loop; a
 *                 source reported as 'no route' may be more than 4 legs out,
 *                 so raise the bound before concluding the lane is dormant. A
 *                 facility is in a sanctioned area when any location on its
 *                 PART_OF chain has isSanctioned true. The walks up the bill of
 *                 materials and the location hierarchy are unbounded and rely
 *                 on COMPONENT_OF and PART_OF being acyclic.
 * @tags           route, path, shipment, sanctions, logistics
 * @sample         Bundled sample data only: $itemId = 'ITM-02456', $plantId =
 *                 'FAC-0004' and $since = '2026-06-01' return 4 rows: FAC-0120
 *                 through a sanctioned area via FAC-0592 and FAC-0017; FAC-0165
 *                 clear via FAC-0101; FAC-0199 clear via FAC-0017; and FAC-0227
 *                 with no route since 2026-06-01.
 */
MATCH (c:Item {itemId: $itemId})
MATCH (plant:Facility {facilityId: $plantId})
MATCH SHORTEST 1 (c)-[:COMPONENT_OF]->*(carried:Item)
WITH c, plant, collect(carried) AS carriedItems
UNWIND carriedItems AS x
OPTIONAL MATCH (s:Shipment)-[:CARRIES]->(x)
WHERE s.shippedDate >= datetime($since)
WITH c, plant, collect(DISTINCT s) AS allowed
OPTIONAL MATCH (sf:Facility)-[:LOCATED_AT]->(:Location)-[:PART_OF]->*(:Location {isSanctioned: true})
WITH c, plant, allowed, collect(DISTINCT sf) AS sanctioned
MATCH (org:Organization)-[:OPERATES]->(src:Facility)-[:PRODUCES]->(c)
OPTIONAL MATCH p = SHORTEST 1 (src)((a:Facility)<-[:SHIPPED_FROM]-(s:Shipment)-[:SHIPPED_TO]->(b:Facility)
                                     WHERE s IN allowed){1,4}(plant)
WITH org, src, p, [n IN nodes(p) WHERE n:Facility AND n IN sanctioned | n.facilityId] AS sanctionedStops
RETURN src.facilityId AS source, org.organizationId AS supplier, org.name AS supplierName,
       CASE WHEN p IS NULL THEN 'no route since ' + $since
            WHEN size(sanctionedStops) > 0 THEN 'through a sanctioned area'
            ELSE 'clear' END AS routeStatus,
       [n IN nodes(p) WHERE n:Facility | n.facilityId] AS stops, sanctionedStops,
       size([n IN nodes(p) WHERE n:Shipment]) AS legs, p
ORDER BY CASE WHEN p IS NULL THEN 2 WHEN size(sanctionedStops) > 0 THEN 0 ELSE 1 END, source;

// ## Certification gaps along a product's supply chain

/*
 * @name           Certification gaps along a product's supply chain
 * @description    Walks one finished product's bill of materials, takes the
 *                 requirement specifications each item's design specification
 *                 REQUIRES, and returns every supplier of the item that holds
 *                 no certificate against the requirement valid on a given
 *                 date, with its last certificate if it ever had one. Returns
 *                 the path from the supplier to the product.
 * @params         productId - Identifier of the finished product. Matches
 *                     Item.itemId on an item whose kind is 'material product'.
 *                 asOf - Date the certificates are judged on, as an ISO date
 *                     string ('YYYY-MM-DD'). Use today's date on live data, or
 *                     a future date to see what lapses next.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per supplier, item and requirement left uncovered:
 *                 supplier, supplierName, tier, item, itemName, requirement,
 *                 requirementName, status ('expired', 'never certified' or
 *                 'not yet valid'), lastCertificate, lastValidUntil and
 *                 lastIssuedBy (the certifying body), otherSuppliers (other
 *                 organisations that supply the item), and p, the path from
 *                 the supplier through the item to the product, for display.
 *                 Ordered by tier.
 * @usage          A certificate counts on $asOf when validFrom (where present)
 *                 is on or before it and validUntil is on or after it. Renewal
 *                 is a new certificate, so an expired one is not a gap while a
 *                 later one covers the date. otherSuppliers of 0 means the gap
 *                 is also a single point of failure. The walks down the bill
 *                 of materials are unbounded and rely on COMPONENT_OF being
 *                 acyclic.
 * @tags           dependency, certification, compliance, path, product
 * @sample         Bundled sample data only: $productId = 'PRD-0502' and $asOf
 *                 = '2026-12-01' return 4 rows: ORG-0124 for ITM-02457 (Motor
 *                 driver board) and ITM-00255 against REQ-QMS, expired with
 *                 CERT-00305 on 2026-09-30; ORG-0139 and ORG-0305 against
 *                 REQ-ESD, never certified.
 */
MATCH (prod:Item {itemId: $productId, kind: 'material product'})
MATCH SHORTEST 1 (prod)<-[:COMPONENT_OF]-+(i:Item)
MATCH (i)-[:SPECIFIED_BY]->(:Specification)-[:REQUIRES]->(req:Specification)
MATCH (o:Organization)-[s:SUPPLIES]->(i)
WHERE NOT EXISTS {
  MATCH (o)-[:HAS_CERTIFICATE]->(cert:Certificate)-[:CERTIFIES_AGAINST]->(req)
  WHERE (cert.validFrom IS NULL OR cert.validFrom <= datetime($asOf))
    AND cert.validUntil >= datetime($asOf)
}
OPTIONAL MATCH (o)-[:HAS_CERTIFICATE]->(old:Certificate)-[:CERTIFIES_AGAINST]->(req)
WITH prod, i, req, o, s, old
ORDER BY old.validUntil DESC
WITH prod, i, req, o, s, collect(old)[0] AS last
OPTIONAL MATCH (last)-[:ISSUED_BY]->(body:Organization)
MATCH p = SHORTEST 1 (o)-[:SUPPLIES]->(i)-[:COMPONENT_OF]->+(prod)
RETURN o.organizationId AS supplier, o.name AS supplierName, s.tier AS tier, i.itemId AS item,
       i.name AS itemName, req.specificationId AS requirement, req.name AS requirementName,
       CASE WHEN last IS NULL THEN 'never certified'
            WHEN last.validUntil < datetime($asOf) THEN 'expired'
            ELSE 'not yet valid' END AS status,
       last.certificateId AS lastCertificate, date(last.validUntil) AS lastValidUntil,
       body.name AS lastIssuedBy,
       COUNT { (other:Organization)-[:SUPPLIES]->(i) WHERE other <> o } AS otherSuppliers, p
ORDER BY tier, supplier, item, requirement;

// ## Node-key constraints

// Import creates these node-key constraints from the key definitions in `ONTOLOGY.json`. They are listed as a reference for checking the live database (`SHOW CONSTRAINTS`), not as statements to run: recreating them, or adding `UNIQUE` variants, conflicts with the existing `KEY` constraints. `ONTOLOGY.json` also declares `kind` as required on `Organization`, `Facility`, `Location`, `Item` and `Specification`, `shippedDate` on `Shipment`, `validUntil` on `Certificate`, and `tier` on `SUPPLIES`, so expect those existence constraints alongside these.

CREATE CONSTRAINT organizationId_Organization_key IF NOT EXISTS
FOR (n:Organization) REQUIRE n.organizationId IS NODE KEY;

CREATE CONSTRAINT facilityId_Facility_key IF NOT EXISTS
FOR (n:Facility) REQUIRE n.facilityId IS NODE KEY;

CREATE CONSTRAINT locationId_Location_key IF NOT EXISTS
FOR (n:Location) REQUIRE n.locationId IS NODE KEY;

CREATE CONSTRAINT itemId_Item_key IF NOT EXISTS
FOR (n:Item) REQUIRE n.itemId IS NODE KEY;

CREATE CONSTRAINT shipmentId_Shipment_key IF NOT EXISTS
FOR (n:Shipment) REQUIRE n.shipmentId IS NODE KEY;

CREATE CONSTRAINT specificationId_Specification_key IF NOT EXISTS
FOR (n:Specification) REQUIRE n.specificationId IS NODE KEY;

CREATE CONSTRAINT certificateId_Certificate_key IF NOT EXISTS
FOR (n:Certificate) REQUIRE n.certificateId IS NODE KEY;
