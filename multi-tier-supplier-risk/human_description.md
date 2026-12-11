# Supply Chain: Multi-tier Supplier Risk

See past tier 1: connect finished products to every supplier, site, shipment and certificate beneath them, so you can tell what an outage cuts off, which deep-tier dependencies tier-1 sourcing hides, and where compliance has lapsed along the chain.

## Overview

### Supply chains beyond tier 1

Manufacturers of durable goods — machinery, vehicles, electronics, household appliances — buy most of what goes into their products. Their direct (tier-1) suppliers buy in turn from tier-2 suppliers, who buy from tier 3, down to the producers of raw materials. A single product can depend on hundreds of part numbers and a few hundred organisations spread over many countries.

Procurement, supply chain risk and operations planning teams are accountable for keeping that flow running. The hard part is that most of the chain is out of sight:

- Supplier records usually stop at tier 1, so two products that look dual-sourced can depend on the same single plant two tiers down.
- A disruption — a fire, a flood, a border closure, a supplier's insolvency — strikes a site, but its consequences are measured in finished products, several assembly steps away.
- Sanctions and trade restrictions apply to places, and material can pass through a restricted area on its way from an unrestricted supplier.
- Quality and compliance certificates expire, and a lapse at tier 2 is rarely visible to the manufacturer until an audit finds it.

### What it helps with

The reference ontology links products, parts, suppliers, sites, places, movements and certificates, so questions that cross several tiers become a matter of following connections.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| If this site or supplier goes down, which finished products are affected, and which still have another source? | Follows each part a site makes up through every assembly to the finished products, and counts the other sites qualified to make it |
| Where does a product depend on a single supplier that the tier-1 view hides? | Finds parts below tier 1 with one approved supplier, beneath tier-1 items that have several, and lists every product that shares the dependency |
| How does a component actually reach the plant, and does any route pass through a restricted area? | Chains recent shipments from each producing site to the plant, through intermediate sites and warehouses, and checks every site on the way against the location hierarchy |
| Which countries or regions does a product rely on, across all tiers? | Rolls every part's production sites up to the chosen geographic level, and separates parts that can be made elsewhere from parts that can only be made there |
| Which suppliers in a product's chain lack a certificate the part's specification requires? | Compares what each part's specification requires with each supplier's certificates on a given date, including expired and never-held ones |
| How deep does a product's supply chain go, and where is single sourcing concentrated? | Profiles the suppliers and parts behind a product tier by tier |

## Ontology

The reference ontology is built around the part number. Parts nest inside one another to form each finished product's bill of materials. Organisations are approved to supply parts, run the sites that make them, carry shipments between sites and certify one another; sites sit in a hierarchy of places; and specifications say what each part must be and what its suppliers must be certified against. It is adapted from the Industrial Ontology Foundry's Core, Supply Chain and Certification ontologies.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Organization` | A business in the supply network: a manufacturer of finished products, a supplier at any tier, or a party that serves the network, such as a carrier or a certifying body. One per organisation, whatever roles it plays |
| `Facility` | A fixed industrial site run by one organisation: a factory, or a warehouse or distribution center. Where disruptions strike and where shipments start and end |
| `Location` | A named geographic area at any level — city, province or state, country, trade region — nested inside larger ones |
| `Item` | A part number: a finished product, an assembly, a component or a raw material. One per kind of item, not per physical unit |
| `Shipment` | A consignment sent from one site to another under one dispatch; the evidence that a supply lane is in use |
| `Specification` | A specification document: either a design specification for one item, or a requirement specification — a standard organisations are certified against |
| `Certificate` | Proof, granted by a certifying body, that an organisation met a requirement specification, valid for a stated period |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Organization` | `organizationId` | String | Identifier of the organisation, stable across systems — often a supplier or vendor number, a DUNS number or an LEI. Unique |
| `Organization` | `name` | String | Trading name; not guaranteed unique |
| `Organization` | `kind` | String | The organisation's principal role in the network: manufacturer, supplier, service provider, carrier, freight forwarder, distributor, wholesaler, retailer or certifying body. Required |
| `Facility` | `facilityId` | String | Identifier of the facility, stable across systems. Unique |
| `Facility` | `name` | String | Name of the site as its operator uses it |
| `Facility` | `kind` | String | Factory (also called a plant), storage facility, or distribution center. Required |
| `Facility` | `gln` | String | GS1 Global Location Number: 13 digits ending in a check digit. Optional |
| `Location` | `locationId` | String | Identifier of the area, stable across systems. Unique |
| `Location` | `name` | String | Name of the area; not unique across levels or countries |
| `Location` | `kind` | String | Level of the area in the hierarchy, such as city, province, country or trade region. Required |
| `Location` | `isSanctioned` | Boolean | Whether trade restrictions tracked by the user's compliance screening apply to the area; the flag covers everything inside it |
| `Item` | `itemId` | String | Part or material number, stable across systems. Unique |
| `Item` | `name` | String | Descriptive name of the item |
| `Item` | `kind` | String | Role in the product structure: material product (a finished good), assembly (two or more components joined), material component, or raw material. Required |
| `Item` | `unitOfMeasure` | String | Unit in which the item is counted, consumed and shipped: each, kg or m |
| `Item` | `productFamily` | String | Product family of a finished product, grouping models built on a shared platform; empty on everything else |
| `Shipment` | `shipmentId` | String | Shipment identifier, such as a dispatch advice or bill of lading number. Unique |
| `Shipment` | `shippedDate` | Date and time | Date the shipment left its origin; only the calendar date carries meaning. Required |
| `Shipment` | `deliveredDate` | Date and time | Date the shipment was received; absent while it is in transit |
| `Specification` | `specificationId` | String | Identifier of the specification, such as a document number. Unique |
| `Specification` | `name` | String | Title of the specification, with its revision where it has one |
| `Specification` | `kind` | String | Design specification or requirement specification. Required |
| `Certificate` | `certificateId` | String | Identifier of the certificate. Unique |
| `Certificate` | `validFrom` | Date and time | First day the certificate is valid |
| `Certificate` | `validUntil` | Date and time | Last day the certificate is valid; after it the holder is uncertified unless a later certificate covers the date. Required |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `OPERATES` | `Organization` → `Facility` | The organisation runs the site, and what the site makes is the organisation's to supply. Each facility has exactly one operator |
| `LOCATED_AT` | `Facility` → `Location` | The site stands in this area, normally the most specific level known. Exactly one per facility |
| `PART_OF` | `Location` → `Location` | The area lies within a larger one. At most one parent per area; the hierarchy never loops |
| `SUPPLIES` | `Organization` → `Item` | The organisation is an approved source of the item — the standing relationship, not any one delivery. An item may have several suppliers, one, or none recorded |
| `PRODUCES` | `Facility` → `Item` | The site makes the item, so it is a physical source of it. An item may be made at several sites |
| `COMPONENT_OF` | `Item` → `Item` | The item is built into the parent item: one line of the bill of materials, read from component up to parent. No item is ever, directly or indirectly, a component of itself |
| `SPECIFIED_BY` | `Item` → `Specification` | The item's design specification. At most one current one per item |
| `REQUIRES` | `Specification` → `Specification` | The design specification requires every supplier of its item to hold a current certificate against this requirement specification |
| `HAS_CERTIFICATE` | `Organization` → `Certificate` | The organisation holds the certificate, current or expired. Each certificate has exactly one holder |
| `CERTIFIES_AGAINST` | `Certificate` → `Specification` | The requirement specification the certificate attests to. Exactly one per certificate |
| `ISSUED_BY` | `Certificate` → `Organization` | The certifying body that granted the certificate. Exactly one per certificate |
| `SHIPPED_FROM` | `Shipment` → `Facility` | The site the shipment left. Exactly one per shipment |
| `SHIPPED_TO` | `Shipment` → `Facility` | The site the shipment is delivered to. Exactly one per shipment |
| `CARRIES` | `Shipment` → `Item` | The shipment contains this item. At least one per shipment |
| `CARRIED_BY` | `Shipment` → `Organization` | The carrier that held the shipment in transit. At most one per shipment |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `SUPPLIES` | `tier` | Integer | Tier at which the organisation supplies the item, counted from the manufacturer: 1 for items delivered straight to the manufacturer, 2 for items delivered to a tier-1 supplier, and so on. Required |
| `SUPPLIES` | `share` | Decimal | Fraction of the item's supply volume allocated to this supplier, from 0 to 1; an item's shares sum to 1 |
| `COMPONENT_OF` | `quantity` | Decimal | Quantity of the component used per one unit of the parent, in the component's unit of measure |
| `CARRIES` | `quantity` | Decimal | Quantity of the item in the shipment, in the item's unit of measure |
