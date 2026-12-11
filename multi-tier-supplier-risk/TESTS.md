# Multi-tier Supplier Risk — Tests

What each query in `QUERIES.cypher` should return on the bundled sample data. This file is for the manual tester and the curating engineer; the runtime never loads it. The expectations below were derived from the seeded design and the CSVs in `sample-data/`, by re-computing each query's logic over the CSV rows offline.

## How to run

1. Use a disposable Neo4j database, 5.21 or later (the queries use the `SHORTEST` path selector, quantified path patterns and `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries). The import writes the whole sample.
2. Import the CSVs in `sample-data/` through the Import flow, using `ONTOLOGY.json` as the import definition. This also creates the node-key and existence constraints.
3. No `SETUP.md` statements are needed.
4. Run each query in `QUERIES.cypher` with the parameters given in its section below, and compare the result with the Invariant first and the Expected values second.
5. Every date column holds an ISO 8601 zoned datetime at midnight UTC (`2026-07-14T00:00:00Z`) and imports as `ZONED DATETIME`, because Import does not accept `DATE` for local CSV files. Date parameters are plain ISO dates (`'2026-12-01'`) and the queries compare them through `datetime()`.
6. Empty CSV cells (`deliveredDate` on shipments still in transit, `productFamily` on every item that is not a finished product, `specificationId` on finished products, `parentLocationId` on trade regions) are expected to import as absent properties, and an empty `specificationId` creates no `SPECIFIED_BY`, an empty `parentLocationId` no `PART_OF`.
7. Paths: where a query returns `p`, the Expected field names its endpoints and the item it runs through. Where two routes tie on length, which intermediate nodes `SHORTEST 1` picks is not fixed, except where stated.

## Sample-data profile

A synthetic multi-tier supply network for consumer durables. Five manufacturers build 40 finished products in eight product families (Cordless drill, Heat pump, Washing machine, Electric bicycle, Air purifier, Robot vacuum, Water heater, Lawn mower), five models each, one plant per family. Beneath each product is a five-level bill of materials: four platform modules shared by the family plus one variant module per model at tier 1, then sub-assemblies and components at tiers 2 and 3, materials at tier 4, and raw materials at tier 5. Every name and place is fictional: organisations and cities are pseudo-words, the twelve countries and four trade areas are invented, and facility GLNs use the GS1 restricted-circulation prefix `02`. The "today" the certificate queries are judged against is **2026-12-01**; shipments run from **2025-06-01 to 2026-11-25**.

**Nodes**

| Label | Count | Notes |
| ----- | ----- | ----- |
| `Organization` | 400 | 375 supplier, 12 carrier, 6 certifying body, 5 manufacturer, 2 distributor |
| `Facility` | 592 | 572 factory, 12 distribution center, 8 storage facility. 208 organisations operate one facility, 144 two, 28 three, the two distributors six each |
| `Location` | 133 | 4 trade region, 12 country, 37 province, 80 city. One province, LOC-0104 Varkesh Territory in Istrova, has `isSanctioned` true; every other location false |
| `Item` | 2498 | 40 material product (PRD-0101 to PRD-0805), 976 assembly, 544 material component, 938 raw material. Units: 936 `each`, 1494 `kg`, 68 `m` |
| `Shipment` | 2983 | Shipped 2025-06-01 to 2026-11-25; 56 still in transit (no `deliveredDate`); 983 shipped on or after 2026-06-01; 75 delivered to a distribution center |
| `Specification` | 2464 | 2458 design specification (one per non-product item, SPEC-xxxxx), 6 requirement specification (REQ-QMS, REQ-PPQ, REQ-ENV, REQ-RSD, REQ-ESD, REQ-RMS) |
| `Certificate` | 1392 | Three-year validity; 1189 valid on 2026-12-01, 203 expired before it. REQ-QMS 407, REQ-RSD 348, REQ-ESD 342, REQ-RMS 194, REQ-PPQ 64, REQ-ENV 37 |

**Relationships**

| Type | Count | Notes |
| ---- | ----- | ----- |
| `OPERATES` | 592 | Exactly one operator per facility |
| `LOCATED_AT` | 592 | Every facility in a city |
| `PART_OF` | 129 | City → province → country → trade region; trade regions have no parent |
| `SUPPLIES` | 5145 | By tier: 143 at 1, 555 at 2, 1299 at 3, 1704 at 4, 1444 at 5. Per supplied item: 80 items have one supplier, 2070 two, 307 three, 1 four. Shares of an item's suppliers sum to 1. Finished products have none |
| `PRODUCES` | 5493 | Every SUPPLIES is backed by a facility of the same organisation; each finished product is produced at its family's plant. Per item: 117 items at one facility, 1838 at two, 477 at three, 61 at four, 5 at five |
| `COMPONENT_OF` | 3217 | 548 items go into more than one parent (at most 5) |
| `SPECIFIED_BY` | 2458 | One per non-product item |
| `REQUIRES` | 3397 | Tier-1 modules require REQ-QMS and REQ-PPQ; electronic items REQ-QMS and REQ-ESD; polymer items REQ-QMS and REQ-RSD; other parts REQ-QMS; metal raw materials REQ-RMS, other raw materials REQ-RSD. REQ-ENV is never required |
| `HAS_CERTIFICATE` | 1392 | Every holder is a supplier |
| `CERTIFIES_AGAINST` | 1392 | One requirement specification per certificate |
| `ISSUED_BY` | 1392 | Every issuer is a certifying body |
| `SHIPPED_FROM` | 2983 | One per shipment |
| `SHIPPED_TO` | 2983 | One per shipment; never the ship-from facility |
| `CARRIES` | 2983 | One item per shipment |
| `CARRIED_BY` | 2983 | Every carrier is a carrier organisation |

**How the data was designed.** Generated by a seeded, deterministic, standard-library-only script kept outside the package (`generate.py`, seed 20261210), which also writes a working note of every seeded entity. Each supplier has a home country, weighted towards a few large manufacturing countries (Corvania, Aldoria and Hesperin most of all), and supplies items at roughly one tier. Background items are dual-sourced by default, with about 10% of tier-1 and 3% of deeper items single-sourced and 8–12% triple-sourced; most suppliers make an item at one facility, some at two. Apart from the background noise below, each supplier holds a certificate against every requirement its items need; about 15% of those have an expired predecessor, and about 10% of suppliers also hold a REQ-ENV certificate that no item requires. Shipments run along the lanes the bill of materials implies, from a producing facility of an item to a producing facility of a parent item, with about 5% of tier-2 and tier-3 lanes routed through a distribution center; tiers 3 to 5 are shipped progressively less often, so deep lanes are sparse.

**Seeded signals.**

- **A — disruption blast radius.** FAC-0588 (Draomar Oramar Plant, operated by ORG-0398, in Belvane) is the only producer of ITM-02450 Glass-filled polyamide resin, a tier-3 raw material. The resin goes into two Molded housing components, ITM-02451 and ITM-02452, under the first platform module of the Cordless drill (ITM-00001) and Robot vacuum (ITM-00046) families, so all 10 of those products are cut when FAC-0588 is out.
- **B — hidden single point of failure.** ITM-02455 Inverter control board (tier 2) has one supplier, ORG-0400 Haremar Electronics, which makes it at two facilities in Hesperin, FAC-0590 and FAC-0591. It goes into the variant modules of PRD-0203 (ITM-00016 Inverter drive module) and PRD-0704 (ITM-00062 Inverter heat pump module), both of which have two tier-1 suppliers.
- **C — supply routes.** ITM-02456 Brake caliper casting (tier 2) goes into ITM-00028 Brake assembly, which is built at FAC-0017 (Hesperin) and FAC-0101 (Corvania) and delivered to the Electric bicycle plant FAC-0004 (Aldoria). Four facilities make the casting: FAC-0199 (Aldoria) ships to FAC-0017 (SHP-000001 to 000003); FAC-0120 (Durmont) ships to FAC-0592, a distribution center in Ulidor, Varkesh Territory (SHP-000004), which forwards to FAC-0017 (SHP-000005); FAC-0165 (Galvenor) ships to FAC-0101 (SHP-000006, 000007); FAC-0227 (Morvessa) last shipped to FAC-0101 in 2025 (SHP-000008, 000009). FAC-0017 and FAC-0101 ship the Brake assembly to FAC-0004 (SHP-000010 to 000014). Every seeded shipment except SHP-000008 and SHP-000009 is on or after 2026-06-01.
- **D — geographic concentration.** The second platform module of the Air purifier family, ITM-00038 Filter assembly, has its whole tier-2 to tier-4 subtree (24 items) sourced only from Corvania suppliers at Corvania facilities, so Air purifier products show one country carrying several tiers on its own.
- **E — certification gap.** ITM-02457 Motor driver board (tier 2) in PRD-0502's variant module ITM-00042 is supplied by ORG-0124 Aliogard Components (share 0.63) and ORG-0137 Rosusen Electronics (0.37). Its design specification requires REQ-QMS. ORG-0124's only REQ-QMS certificate, CERT-00305, ran from 2023-10-01 to 2026-09-30 and was not renewed. ORG-0124 also supplies ITM-00255 Motor stator in the same product.

**Near misses.**

- **A:** FAC-0588 also makes ITM-02453 PBT resin, which goes into ITM-02454 Fan impeller under the Heat pump's Fan assembly (ITM-00011). PBT resin has a second qualified producer, FAC-0589 (ORG-0399, Kalmara), so the five Heat pump products keep an alternative.
- **B:** at site level ORG-0400 survives: taking out FAC-0590 alone leaves FAC-0591. PRD-0201 and the other Heat pump models do not use ITM-00016, so ORG-0400 does not appear for them.
- **C:** FAC-0227 is a qualified producer whose lane has had no shipment since 2025-11-03, so it has no route in a window starting 2026-06-01 but a clear one in a window starting 2025-06-01. Three background supplier factories (FAC-0585, FAC-0586, FAC-0587) also sit in the sanctioned territory, on lanes that do not carry the casting.
- **E:** ORG-0114 Galiolis Components, the main supplier of ITM-02458 Sensor board in the same variant module, let CERT-00274 (REQ-QMS) expire on 2026-03-31 but was granted CERT-00275 from 2026-04-01 to 2029-03-31, so it is covered on 2026-12-01. ORG-0137, the other supplier of the Motor driver board, holds a valid REQ-QMS certificate (CERT-00351). ORG-0124's REQ-ENV certificate CERT-00307 expired on 2025-12-05, but no item requires REQ-ENV.

**Background noise.** Two suppliers were never certified against one requirement their items need (ORG-0139 and ORG-0305, both REQ-ESD), and two let a certificate lapse without renewal (ORG-0245 and ORG-0357). Of these, ORG-0139 and ORG-0305 sit in PRD-0502's chain. Other sole-sourced items, at the background rate above, appear in every product's chain.

**Editing notes.**

- Every `@params` starting point was written from the domain before the data existed. `$level = 'country'` follows from trade restrictions and border closures applying at country level. The `$since` window of six to twelve months is a starting point with no strong prior; on this sample the seeded window is 2026-06-01.
- Dates were first typed `DATE` and were changed to `ZONED DATETIME` after the generator rejected them for Import; only the `T00:00:00Z` suffix was added. Keep the suffix if you regenerate.
- Certificates in the background start on random dates between 2024 and 2026 and most have no predecessor, so for an `$asOf` well before 2026-12-01 many suppliers show `not yet valid`: before their first certificate the sample holds no record of them. That is a property of the generator, not of the query.

## Sources of an item

- **Parameters:** `$itemId = 'ITM-02456'`.
- **Invariant:** one row per organisation with a SUPPLIES relationship to the item and no other; shares sum to 1; each supplier's producingFacilities lists only facilities that organisation OPERATES and that PRODUCE the item; ordered by share, largest first.
- **Expected:** 4 rows, all tier 2 — ORG-0144 Toraerix Components, share 0.48, [FAC-0199 Aldoria]; ORG-0165 Marosen Electronics, 0.21, [FAC-0227 Morvessa]; ORG-0092 Wenaemar Precision, 0.19, [FAC-0120 Durmont]; ORG-0121 Zeluric Electronics, 0.12, [FAC-0165 Galvenor].
- **Sensitivity:** `$itemId = 'ITM-02455'` returns 1 row: ORG-0400, tier 2, share 1.0, with two facilities, FAC-0590 and FAC-0591, both in Hesperin.

## Supplier tiers behind a product

- **Parameters:** `$productId = 'PRD-0203'`.
- **Invariant:** one row per tier from 1 to 5, ordered by tier; items per tier sum to the product's sourced items (340); soleSourcedItems never exceeds items; tier 2 has soleSourcedItems 1 (the seed-B board ITM-02455, which "Hidden single points of failure below tier 1" names).
- **Expected:** 5 rows —

  | tier | items | supplierCount | soleSourcedItems |
  | ---- | ----- | ------------- | ---------------- |
  | 1 | 5 | 10 | 0 |
  | 2 | 21 | 34 | 1 |
  | 3 | 60 | 88 | 2 |
  | 4 | 111 | 124 | 4 |
  | 5 | 143 | 93 | 2 |

- **Sensitivity:** `$productId = 'PRD-0502'` returns tiers 1 to 5 with items 5, 19, 54, 56, 65 (199 in all), supplierCount 8, 36, 77, 75, 68, and soleSourcedItems 1, 0, 2, 2, 0. An item that is not a finished product, such as `'ITM-00016'`, returns no rows, because the query requires `kind = 'material product'`.

## Geographic concentration of a product's supply

- **Parameters:** `$productId = 'PRD-0502'`, `$level = 'country'`.
- **Invariant:** Corvania is the first row, with the most items made only there by a clear margin (the 24 seed-D items at least); every row's sourcedItems equals the product's sourced items; at most 10 rows, ordered by itemsOnlyMadeHere then itemsMadeHere.
- **Expected:** 10 rows; sourcedItems 199 on every row —

  | area | itemsMadeHere | itemsOnlyMadeHere | pctOfItems | shallowestTier |
  | ---- | ------------- | ----------------- | ---------- | -------------- |
  | Corvania | 77 | 24 | 38.7 | 2 |
  | Aldoria | 30 | 3 | 15.1 | 2 |
  | Kalmara | 28 | 3 | 14.1 | 1 |
  | Jorvale | 21 | 3 | 10.6 | 2 |
  | Durmont | 20 | 3 | 10.1 | 1 |
  | Galvenor | 30 | 1 | 15.1 | 2 |
  | Istrova | 17 | 1 | 8.5 | 1 |
  | Hesperin | 40 | 0 | 20.1 | 2 |
  | Belvane | 38 | 0 | 19.1 | 2 |
  | Lunetta | 31 | 0 | 15.6 | 1 |

- **Sensitivity:** `$level = 'trade region'` returns 4 rows: Northern Trade Area (Corvania's area) 130 made there and 39 only there, Southern 81 / 13, Western 67 / 7, Eastern 66 / 6. `$level = 'province'` spreads the seed across Corvania's provinces (Corvania South 34 / 3, Corvania Valley 32 / 3 first). `$productId = 'PRD-0203'`, a product without seed D, still puts Corvania first, as the largest supplier country, but with 10 items only made there against 6 for the next country, not 24 against 3.

## Disruption blast radius of a facility or supplier

- **Parameters:** `$failedId = 'FAC-0588'`.
- **Invariant:** exactly the 10 Cordless drill and Robot vacuum products are `cut`, via ITM-02450 with otherProducers 0; exactly the 5 Heat pump products are `alternative remains`, via ITM-02453 with otherProducers 1; no other product; cut rows first. Each `p` starts at FAC-0588, runs through the `via` item and ends at the row's product.
- **Expected:** 15 rows — PRD-0101 to PRD-0105 and PRD-0601 to PRD-0605 `cut` via ITM-02450 Glass-filled polyamide resin, affectedItems 1, with `p` through ITM-02451 and ITM-00001 (Cordless drill) or ITM-02452 and ITM-00046 (Robot vacuum); PRD-0201 to PRD-0205 `alternative remains` via ITM-02453 PBT resin, otherProducers 1, affectedItems 1, with `p` through ITM-02454 and ITM-00011.
- **Sensitivity:** `$failedId = 'ORG-0398'` (the operator, which runs only FAC-0588) returns the same 15 rows. `$failedId = 'ORG-0400'` returns 2 rows, PRD-0203 and PRD-0704, both `cut` via ITM-02455 with otherProducers 0. `$failedId = 'FAC-0590'`, one of ORG-0400's two sites, returns the same 2 products as `alternative remains`, otherProducers 1. `$failedId = 'FAC-0589'` returns the 5 Heat pump products, `alternative remains` via ITM-02453 (FAC-0588 is the other producer). An identifier that matches nothing returns no rows.

## Hidden single points of failure below tier 1

- **Parameters:** `$productId = 'PRD-0203'`.
- **Invariant:** includes ORG-0400 as sole supplier of ITM-02455 at tier 2, beneath ITM-00016, with supplierSites 2 and productsExposed exactly [PRD-0203, PRD-0704]; every row's item has exactly one supplier and tier 2 or deeper; every multiSourcedTier1Items entry is a tier-1 item of the product with two or more suppliers; ordered by tier, then item. Each `p` starts at the sole supplier and ends at PRD-0203 through the row's item and the first of its multiSourcedTier1Items.
- **Expected:** 9 rows —

  | soleSupplier | item | tier | supplierSites | multiSourcedTier1Items | productsExposed |
  | ------------ | ---- | ---- | ------------- | ---------------------- | --------------- |
  | ORG-0400 | ITM-02455 Inverter control board | 2 | 2 | ITM-00016 | PRD-0203, PRD-0704 |
  | ORG-0233 | ITM-00538 | 3 | 1 | ITM-00011 | PRD-0201 to PRD-0205, PRD-0502 |
  | ORG-0164 | ITM-00838 | 3 | 1 | ITM-00016 | PRD-0203 |
  | ORG-0331 | ITM-01372 | 4 | 1 | ITM-00010 | PRD-0201 to PRD-0205 |
  | ORG-0330 | ITM-01455 | 4 | 1 | ITM-00016 | PRD-0203 |
  | ORG-0267 | ITM-01645 | 4 | 1 | ITM-00010 | PRD-0201 to PRD-0205 |
  | ORG-0267 | ITM-01761 | 4 | 1 | ITM-00016 | PRD-0203 |
  | ORG-0378 | ITM-02261 | 5 | 1 | ITM-00016 | PRD-0105, PRD-0203, PRD-0403, PRD-0704 |
  | ORG-0337 | ITM-02267 | 5 | 1 | ITM-00011, ITM-00016 | PRD-0201 to PRD-0205 |

  The first row's `p` is ORG-0400 → ITM-02455 → ITM-00016 → PRD-0203.
- **Sensitivity:** `$productId = 'PRD-0704'` returns 7 rows, ORG-0400 / ITM-02455 among them, beneath ITM-00062. `$productId = 'PRD-0201'`, a Heat pump model without the inverter module, returns 4 rows and no ORG-0400.

## Supply routes of a component to a plant

- **Parameters:** `$itemId = 'ITM-02456'`, `$plantId = 'FAC-0004'`, `$since = '2026-06-01'`.
- **Invariant:** one row per facility that produces the casting (four); FAC-0120's route passes through FAC-0592 and is the only one flagged `through a sanctioned area`; FAC-0199 and FAC-0165 are `clear`; FAC-0227 has no route; sanctioned rows first, rows without a route last. Every route ends at FAC-0004.
- **Expected:** 4 rows —
  - FAC-0120 (ORG-0092), `through a sanctioned area`, stops [FAC-0120, FAC-0592, FAC-0017, FAC-0004], sanctionedStops [FAC-0592], 3 legs;
  - FAC-0165 (ORG-0121), `clear`, stops [FAC-0165, FAC-0101, FAC-0004], 2 legs;
  - FAC-0199 (ORG-0144), `clear`, stops [FAC-0199, FAC-0017, FAC-0004], 2 legs;
  - FAC-0227 (ORG-0165), `no route since 2026-06-01`, stops, sanctionedStops, legs and `p` null.

  Which of the parallel shipments on a lane appears in `p` is not fixed.
- **Sensitivity:** `$since = '2025-06-01'` gives FAC-0227 a `clear` route [FAC-0227, FAC-0101, FAC-0004] and leaves the other three rows unchanged. `$since = '2026-08-25'`, after the only hub-to-FAC-0017 shipment (SHP-000005, 2026-08-24), leaves FAC-0120 with no route (and FAC-0227 still none); FAC-0165 and FAC-0199 stay `clear`.

## Certification gaps along a product's supply chain

- **Parameters:** `$productId = 'PRD-0502'`, `$asOf = '2026-12-01'`.
- **Invariant:** includes ORG-0124 for ITM-02457 against REQ-QMS, `expired`, lastCertificate CERT-00305, lastValidUntil 2026-09-30; never ORG-0114 (renewed) or ORG-0137 (valid); never REQ-ENV, which no item requires; ordered by tier. Each `p` starts at the row's supplier, runs through its item and ends at PRD-0502.
- **Expected:** 4 rows —

  | supplier | tier | item | requirement | status | lastCertificate | lastValidUntil | otherSuppliers |
  | -------- | ---- | ---- | ----------- | ------ | --------------- | -------------- | -------------- |
  | ORG-0124 | 2 | ITM-00255 Motor stator | REQ-QMS | expired | CERT-00305 | 2026-09-30 | 2 |
  | ORG-0124 | 2 | ITM-02457 Motor driver board | REQ-QMS | expired | CERT-00305 | 2026-09-30 | 1 |
  | ORG-0139 | 3 | ITM-00345 | REQ-ESD | never certified | null | null | 1 |
  | ORG-0305 | 3 | ITM-00621 | REQ-ESD | never certified | null | null | 1 |

  lastIssuedBy on the two ORG-0124 rows is Uledor Certification Services (ORG-0010).
- **Sensitivity:** `$asOf = '2026-09-15'`, before CERT-00305 lapsed, drops both ORG-0124 rows and returns 17 rows, mostly `not yet valid` (suppliers whose first certificate starts after that date; see Editing notes). `$asOf = '2027-06-01'` returns 90 rows, every one `expired` or `never certified`: certificates granted in the first half of 2024 lapse with no renewal yet recorded. `$productId = 'PRD-0203'` with `$asOf = '2026-12-01'` returns 1 row, ORG-0305 for ITM-01721 against REQ-ESD.

## Review items

Items the curating engineer should confirm with a domain owner. They are recorded here, not in the agent-facing files.

- TODO(review): inferred description — `nodes.Organization.properties.kind`: the `one_of` names IOF agent classes, but recording one principal role per organisation (rather than every role it plays) is this package's choice.
- TODO(review): inferred description — `nodes.Location.properties.kind`: the expected levels `city`, `province`, `country`, `trade region` are this package's choice; IOF has no level vocabulary, so no `one_of` is set.
- TODO(review): inferred description — `nodes.Location.properties.isSanctioned`: an added property, not from IOF; the rule that the flag covers everything the area contains is this package's stipulation.
- TODO(review): inferred description — `nodes.Item.properties.kind`: maps IOF Core's material classes onto bill-of-materials roles; "assembly" as an item with two or more components is this package's reading.
- TODO(review): inferred description — `nodes.Item.properties.unitOfMeasure`: the lower-case unit names `each`, `kg` and `m` are this package's convention, not a UN/ECE or IOF code list.
- TODO(review): inferred description — `nodes.Item.properties.productFamily`: an added property; the rule that it is empty on everything but finished products is this package's.
- TODO(review): inferred description — `nodes.Specification`: one label for IOF's design and requirement specifications, with `reference` set to RequirementSpecification only; confirm that the merge, and the reference, are acceptable.
- TODO(review): inferred description — `nodes.Certificate.properties.validFrom`: an added property; IOF Certification does not model a validity period.
- TODO(review): inferred description — `nodes.Certificate.properties.validUntil`: an added property; that both validity dates are inclusive is this package's stipulation.
- TODO(review): inferred description — `relationships.supplies.properties.tier`: counting tiers from the manufacturer of the finished product, and expecting an item to sit at one tier in every product, are this package's stipulations.
- TODO(review): inferred description — `relationships.supplies.properties.share`: a fraction from 0 to 1 whose values sum to 1 per item is this package's convention.
- TODO(review): inferred description — `relationships.requires`: the reading that a design specification requires every supplier of its item to hold a current certificate against the requirement specification is this package's.
- TODO(review): inferred description — `relationships.operates`: exactly one operating organisation per facility is this package's stipulation; joint ventures and toll manufacturing would break it.
- TODO(review): inferred description — `relationships.componentOf.properties.quantity`: quantity per one unit of the parent, in the component's unit of measure, is this package's convention.
- TODO(review): inferred description — `relationships.carries.properties.quantity`: quantity in the item's unit of measure is this package's convention.
- TODO(review): `relationships.shippedFrom.reference`, `relationships.shippedTo.reference` and `relationships.locatedAt.reference` point at IOF's ShipFromLocation, ShipToLocation and GeospatialLocation, which are classes (the location a facility serves as), not relationships; confirm that a class IRI is acceptable as a relationship reference here.
- TODO(review): `relationships.carriedBy.reference` points at IOF Supply Chain's `holds` (an agent has custody of a material entity), which runs from the carrier to the shipment, the reverse of `CARRIED_BY`; confirm the inverse reading is acceptable.
- TODO(review): `nodes.Location.reference` points at IOF GeospatialSite; confirm it fits an administrative area such as a country or trade region.
- TODO(review): the starting window of six to twelve months for `$since` in "Supply routes of a component to a plant" has no strong prior; confirm with a logistics owner.
