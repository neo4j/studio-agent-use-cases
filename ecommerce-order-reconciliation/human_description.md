# Ecommerce Order Reconciliation

Connect orders, fulfilment, returns, payments and stock so that what was sold, shipped, refunded and paid can be checked against each other.

## Overview

### Commerce operations

Online and omnichannel sellers run on a chain of records that are created by different systems and teams. A checkout creates an order. A warehouse or carrier creates shipments. A support desk creates returns and refunds. A payment processor creates authorisations, captures and refunds. A stock system counts units on shelves.

Each of those records is correct on its own, and the hard part of the work is that they must also agree with each other:

- The order total should equal the sum of its parts, and the money collected should equal the order total plus any refunds.
- Units promised to a buyer should be units that actually ship, from stock that actually exists.
- A refund owed should be a refund paid, for the right amount.
- A return should explain every reduction in a line's quantity.

Finance, fulfilment and customer-service teams spend much of their time chasing the places where these records disagree.

### What it helps with

The reference ontology keeps what was promised apart from what happened, and records every post-order change as an append-only entry. That makes each kind of disagreement a short, explicit pattern rather than a spreadsheet exercise.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| Which orders have totals that do not add up? | Order money is fixed at checkout and held as whole minor units, so the parts can be summed and compared exactly with the total. |
| Which lines no longer match their adjustment history? | Every quantity change is an adjustment linked to its line, so the current quantity can be explained or flagged. |
| Which orders are stuck before shipment? | Each line carries units ordered, active and shipped, and each order carries its placement time. |
| Were any lines shipped in excess of what was ordered? | Shipment events link to the lines and units they moved. |
| Which carrier is slowest? | Delivery events carry a carrier and a time, and link back to the order's placement. |
| Which products are returned or reported defective most? | Returns link to the lines, variants and reasons they cover. |
| Which customers return unusually often? | Customers, their orders and the returns on those orders are connected. |
| What happened to an exchange? | A return links to the order it came from and the replacement order it created. |
| Which refunds were owed but not paid, or paid wrongly? | Each money-returning adjustment links to the payment that settled it. |
| Which orders have been paid too little or too much? | Payments and adjustments both hang off the order, so net money collected can be compared with net money expected. |
| Where is demand outrunning stock? | Outstanding line quantities and inventory positions meet at the product variant. |

## Ontology

The reference ontology centres on the `Order` and its `OrderLine`s. Around the lines sit the things that were promised (`FulfillmentExpectation`), the things that happened (`FulfillmentEvent`), the later changes (`Adjustment` and `ProductReturn`), the money (`Payment`) and the stock (`InventoryPosition`). Customers, addresses, product variants and locations are the shared reference points.

All money is an integer in the ISO 4217 minor unit of the order currency, and the sign carries direction: negative means money or goods going back to the buyer.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Customer` | The party who places orders. A guest order has no Customer. A customer may place many orders, or none. |
| `Address` | A postal address used for billing, delivery or returns. |
| `Order` | A buyer's commitment to purchase, created from one checkout. The order is the stable root; its state is derived from its lines, fulfilment events and adjustments, never edited in place. |
| `OrderLine` | One purchased item on an order. Lines are never deleted; a removed line stays with a current quantity of zero. Each line belongs to exactly one order and is for exactly one product variant. |
| `ProductVariant` | The sellable unit a line refers to. |
| `FulfillmentExpectation` | What the buyer has been told to expect: which lines arrive, how and where. Can be split, merged or changed after the order is placed. |
| `FulfillmentEvent` | Something that actually happened to physical goods. Append-only: a correction is a new event, never an edit. |
| `Adjustment` | A post-order change to money or quantity, independent of fulfilment: refund, return, credit, price adjustment, dispute or cancellation. Append-only. |
| `ProductReturn` | The operational process of goods coming back: request, receipt, inspection and outcome. Its money effect is recorded as an Adjustment. Labelled ProductReturn to avoid a clash with the reserved word Return in the query language. Every return belongs to exactly one order; an order may have many returns, or none. |
| `Payment` | A movement of money against an order: authorisation, capture, refund or void. Neither onX nor UCP defines this entity, so it is original to this reference ontology. Every payment belongs to exactly one order; an order may have many payments, or none. |
| `Location` | A place that holds stock or ships orders, such as a warehouse, store or 3PL site. |
| `InventoryPosition` | Stock of one variant at one location. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Customer` | `id` | STRING | Unique identifier of the customer. |
| `Customer` | `externalId` | STRING | Id of the customer in the source system. |
| `Customer` | `type` | STRING |  Allowed values: individual, company. |
| `Customer` | `email` | STRING |  |
| `Customer` | `firstName` | STRING |  |
| `Customer` | `lastName` | STRING |  |
| `Customer` | `phone` | STRING | Contact phone number in E.164 format. |
| `Customer` | `status` | STRING | Account status, for example active or suspended. |
| `Address` | `id` | STRING | Unique identifier of the address. |
| `Address` | `line1` | STRING |  |
| `Address` | `line2` | STRING |  |
| `Address` | `city` | STRING |  |
| `Address` | `region` | STRING |  |
| `Address` | `postalCode` | STRING |  |
| `Address` | `country` | STRING | Country as an ISO 3166-1 alpha-2 code. |
| `Order` | `id` | STRING | Unique identifier of the order. |
| `Order` | `externalId` | STRING | Id of the order in the source system. |
| `Order` | `orderNumber` | STRING | Human-readable order number shown to the buyer. |
| `Order` | `checkoutId` | STRING | The checkout that created the order. |
| `Order` | `source` | STRING | Channel the order came from, for example web, marketplace, agent or exchange (an order created to replace returned goods). |
| `Order` | `placedAt` | ZONED DATETIME |  |
| `Order` | `currency` | STRING | ISO 4217. |
| `Order` | `subtotal` | INTEGER | Sum of the line totals at checkout, in the order currency's ISO 4217 minor unit (for example cents). |
| `Order` | `discountTotal` | INTEGER | Total discount at checkout, in the ISO 4217 minor unit of the order currency. Zero or negative. |
| `Order` | `fulfillmentTotal` | INTEGER | Shipping or delivery charge at checkout, in the ISO 4217 minor unit of the order currency. |
| `Order` | `taxTotal` | INTEGER | Total tax at checkout, in the ISO 4217 minor unit of the order currency. |
| `Order` | `feeTotal` | INTEGER | Total fees at checkout, in the ISO 4217 minor unit of the order currency. |
| `Order` | `total` | INTEGER | Amount the buyer was asked to pay at checkout, in the ISO 4217 minor unit of the order currency. Expected to equal subtotal + discountTotal + fulfillmentTotal + taxTotal + feeTotal. Later changes are recorded as adjustments and never rewrite this value. |
| `Order` | `status` | STRING | Derived summary for display, computed from the order's lines. Not a source of truth. |
| `OrderLine` | `id` | STRING | Unique identifier of the order line. |
| `OrderLine` | `title` | STRING | Product title captured at checkout. |
| `OrderLine` | `unitPrice` | INTEGER | Price per unit captured at checkout, in the ISO 4217 minor unit of the order currency. |
| `OrderLine` | `quantityOriginal` | INTEGER | Units ordered at checkout. |
| `OrderLine` | `quantityTotal` | INTEGER | Current active units after returns, cancellations and edits. Expected to equal quantityOriginal plus the signed quantities of the line's completed adjustments. |
| `OrderLine` | `quantityFulfilled` | INTEGER | Units shipped so far, counted from the line's shipped fulfilment events only. Delivered and in-transit events repeat units already counted and are not added. |
| `OrderLine` | `lineTotal` | INTEGER | unitPrice multiplied by quantityOriginal, in the ISO 4217 minor unit of the order currency. |
| `OrderLine` | `status` | STRING | Derived from the quantities: removed when quantityTotal is 0, fulfilled when quantityFulfilled reaches quantityTotal, partial when some but not all units shipped, otherwise processing. Allowed values: processing, partial, fulfilled, removed. |
| `ProductVariant` | `sku` | STRING | Stock keeping unit: the seller's identifier for the variant. |
| `ProductVariant` | `gtin` | STRING | Global Trade Item Number (barcode) of the variant, 8 to 14 digits. |
| `ProductVariant` | `title` | STRING | Display name of the variant. |
| `FulfillmentExpectation` | `id` | STRING | Unique identifier of the fulfilment expectation. |
| `FulfillmentExpectation` | `methodType` | STRING | Well-known values: shipping, pickup, digital. |
| `FulfillmentExpectation` | `description` | STRING | Buyer-facing text, for example 'Arrives in 5-8 business days'. |
| `FulfillmentExpectation` | `fulfillableOn` | STRING | 'now' or an ISO 8601 timestamp for backorder and pre-order. |
| `FulfillmentEvent` | `id` | STRING | Unique identifier of the fulfilment event. |
| `FulfillmentEvent` | `occurredAt` | ZONED DATETIME |  |
| `FulfillmentEvent` | `type` | STRING | Kind of event. Open list. Common values: shipped, in_transit, delivered. Only shipped events count towards OrderLine.quantityFulfilled. |
| `FulfillmentEvent` | `carrier` | STRING |  |
| `FulfillmentEvent` | `trackingNumber` | STRING |  |
| `FulfillmentEvent` | `trackingUrl` | STRING |  |
| `Adjustment` | `id` | STRING | Unique identifier of the adjustment. |
| `Adjustment` | `type` | STRING | Open list. Common values: refund, return, credit, price_adjustment, dispute, cancellation. |
| `Adjustment` | `occurredAt` | ZONED DATETIME |  |
| `Adjustment` | `status` | STRING |  Allowed values: pending, completed, failed. |
| `Adjustment` | `amount` | INTEGER | Net money effect in the ISO 4217 minor unit of the order currency. Negative when money goes back to the buyer. Zero for a quantity-only change such as an exchange. |
| `Adjustment` | `description` | STRING | Human-readable reason. |
| `ProductReturn` | `id` | STRING | Unique identifier of the return. |
| `ProductReturn` | `returnNumber` | STRING |  |
| `ProductReturn` | `status` | STRING | Allowed values: requested, received, completed. |
| `ProductReturn` | `outcome` | STRING | What the customer receives, for example refund or exchange. |
| `ProductReturn` | `requestedAt` | ZONED DATETIME |  |
| `ProductReturn` | `receivedAt` | ZONED DATETIME |  |
| `ProductReturn` | `completedAt` | ZONED DATETIME |  |
| `Payment` | `id` | STRING | Unique identifier of the payment. |
| `Payment` | `kind` | STRING |  Allowed values: authorization, capture, refund, void. |
| `Payment` | `amount` | INTEGER | Amount in the ISO 4217 minor unit of the payment currency. Negative for refunds. |
| `Payment` | `currency` | STRING |  |
| `Payment` | `status` | STRING |  Allowed values: pending, completed, failed. |
| `Payment` | `occurredAt` | ZONED DATETIME |  |
| `Payment` | `method` | STRING | For example card, wallet or bank transfer. Never a card number. |
| `Payment` | `processorReference` | STRING | The payment processor's id for this transaction. |
| `Location` | `id` | STRING | Unique identifier of the location. |
| `Location` | `name` | STRING | Display name of the location. |
| `InventoryPosition` | `id` | STRING | Unique identifier of the inventory position (one variant at one location). |
| `InventoryPosition` | `onHand` | INTEGER | Units physically present at the location. |
| `InventoryPosition` | `unavailable` | INTEGER | Units that cannot be sold: damaged, committed or missing. |
| `InventoryPosition` | `available` | INTEGER | Units that can be sold: onHand minus unavailable. |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `PLACED` | `Customer` → `Order` | The customer placed the order. A customer may place many orders, or none; an order has at most one customer, and a guest order has none. |
| `HAS_ADDRESS` | `Customer` → `Address` | An address saved on the customer's account. A customer may save many addresses, or none; an address may be saved by many customers. |
| `BILLED_TO` | `Order` → `Address` | The address the order is billed to. An order has at most one billing address; an address may be the billing address of many orders. |
| `CONTAINS` | `Order` → `OrderLine` | The order contains the line. Every order has at least one line, and every line belongs to exactly one order. |
| `CHILD_OF` | `OrderLine` → `OrderLine` | Nests a line under a parent line, for bundles and add-ons. A line has at most one parent; a parent may have many children, or none. |
| `OF_VARIANT` | `OrderLine` → `ProductVariant` | The product variant a line is for. Every line is for exactly one variant; a variant may appear on many lines, or none. |
| `EXPECTS` | `Order` → `FulfillmentExpectation` | The order's current delivery promises. An order may have several expectations when it is split; every expectation belongs to exactly one order. |
| `COVERS` | `FulfillmentExpectation` → `OrderLine` | The lines, and how many units of each, a delivery promise covers. Every expectation covers at least one line; a line may be covered by several expectations, or none. |
| `DELIVERS_TO` | `FulfillmentExpectation` → `Address` | The address a delivery promise ships to. Every expectation has exactly one delivery address; an address may be the destination of many expectations. |
| `HAS_FULFILLMENT_EVENT` | `Order` → `FulfillmentEvent` | The order's fulfilment history. An order may have many events, or none; every event belongs to exactly one order. |
| `FULFILLS` | `FulfillmentEvent` → `OrderLine` | The lines, and how many units of each, a fulfilment event moved. Every event moves at least one line; a line may appear in many events, or none. |
| `SHIPPED_FROM` | `FulfillmentEvent` → `Location` | The location a shipment left from. An event has at most one origin location; a location may be the origin of many events. |
| `HAS_ADJUSTMENT` | `Order` → `Adjustment` | The order's append-only log of post-order changes. An order may have many adjustments, or none; every adjustment belongs to exactly one order. |
| `ADJUSTS` | `Adjustment` → `OrderLine` | The lines an adjustment changes. Omitted for order-level adjustments such as a shipping refund. An adjustment may change many lines; a line may be changed by many adjustments, or none. |
| `RETURN_OF` | `ProductReturn` → `Order` | The order the goods came from. Every return is of exactly one order; an order may have many returns, or none. |
| `RETURNS` | `ProductReturn` → `OrderLine` | The lines, and how many units of each, that came back. Every return covers at least one line; a line may be part of many returns, or none. |
| `RESULTED_IN` | `ProductReturn` → `Adjustment` | Links the operational return to its entry in the order's adjustment log. A return results in at most one adjustment; an adjustment comes from at most one return. |
| `EXCHANGED_FOR` | `ProductReturn` → `Order` | The new order created when a return ends in an exchange. A return leads to at most one exchange order; an order is the exchange for at most one return. |
| `PAID_BY` | `Order` → `Payment` | A payment movement against the order. An order may have many payments (authorisation, capture, refunds), or none; every payment belongs to exactly one order. |
| `SETTLED_BY` | `Adjustment` → `Payment` | The payment that carried out an adjustment's money movement, such as the refund transaction. An adjustment is settled by at most one payment; a payment settles at most one adjustment. |
| `STOCK_OF` | `InventoryPosition` → `ProductVariant` | The variant a position counts. Every position is for exactly one variant; a variant may have positions at many locations. |
| `HELD_AT` | `InventoryPosition` → `Location` | The location where the stock is held. Every position is at exactly one location; a location may hold many positions. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `HAS_ADDRESS` | `name` | STRING | What the customer calls the address, for example home or work. |
| `COVERS` | `quantity` | INTEGER | Units of the line the promise covers. |
| `FULFILLS` | `quantity` | INTEGER | Units of the line the event moved. |
| `ADJUSTS` | `quantity` | INTEGER | Signed units changed on the line. Negative for returns and cancellations, positive for exchanges. |
| `RETURNS` | `quantity` | INTEGER | Units of the line that came back. |
| `RETURNS` | `reason` | STRING | Why the goods came back, for example defective, wrong_item, size_issue, not_as_described or changed_mind. Open list. |
