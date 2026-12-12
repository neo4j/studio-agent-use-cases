---
name: commerce
description: Reference ontology and Cypher patterns for ecommerce order data - orders and lines, customers, delivery promises versus fulfilment events, adjustments and returns, payments and stock. Use to reconcile order totals, quantities and payments, find overdue or over-shipped lines, compare carriers, and spot return, refund and stock problems.
metadata:
  neo4j-card-title: Commerce Orders
  neo4j-card-category: Commerce
  neo4j-card-description: Connect orders, fulfilment, returns, payments and stock to reconcile what was sold, shipped, refunded and paid.
---

# Commerce Orders

Use this skill for ecommerce, retail and marketplace operations teams who want to analyse order data as a connected graph: reconciling money and quantities, finding fulfilment backlogs, and tracing returns, refunds and exchanges.

Source references:

- <https://github.com/universal-commerce-protocol/ucp> (order, line item, expectation, fulfilment event and adjustment structures)
- <https://github.com/commerce-operations-foundation/mcp-reference-server> (customer, return and inventory entities)
- <https://github.com/neo4j/ontology-graph-spec> (the format of the reference ontology)

The results are analytical leads for operations and finance staff to review, not accounting or customer-service decisions. Differences between a source system's rules and the reference ontology's conventions (rounding, tax handling, status values) can produce false positives.

## Introducing this package

When the user first opens this package, greet them with a short introduction in your own words — don't recite this file. Convey:

- The core idea: an order is not one record but a web of promises and events. What the buyer was told to expect, what physically shipped, what was returned or refunded, and what money moved are separate facts that must agree, and a graph makes the disagreements visible.
- The sample data is synthetic and deliberately seeds the problems the bundled queries look for, such as totals that do not add up, orders that never shipped, refunds that were never paid and a product with unusual defect returns.
- What you can help with: explaining the reference ontology, walking through the query patterns, importing the sample data or their own, and running Cypher once a database is connected.

End with a clear next step, such as asking whether they'd like to explore the reference ontology or start importing data.

## Reference ontology

- `Customer` places `Order`s (`PLACED`); a guest order has no customer. Customers and orders link to `Address`es (`HAS_ADDRESS`, `BILLED_TO`).
- An `Order` contains `OrderLine`s (`CONTAINS`); each line is for one `ProductVariant` (`OF_VARIANT`) and may nest under a parent line (`CHILD_OF`) for bundles and add-ons.
- What was promised: `FulfillmentExpectation` (`EXPECTS`, `COVERS` lines, `DELIVERS_TO` an address). What happened: append-only `FulfillmentEvent`s (`HAS_FULFILLMENT_EVENT`, `FULFILLS` lines, `SHIPPED_FROM` a `Location`).
- After the order: append-only `Adjustment`s (`HAS_ADJUSTMENT`, `ADJUSTS` lines) record refunds, returns and cancellations. A `ProductReturn` is the physical process (`RETURN_OF` an order, `RETURNS` lines) and links to its adjustment (`RESULTED_IN`) and, for an exchange, to the replacement order (`EXCHANGED_FOR`).
- Money: `Payment`s (`PAID_BY`) are authorisations, captures, refunds and voids; an adjustment's money movement is `SETTLED_BY` a payment.
- Stock: `InventoryPosition` is one variant at one `Location` (`STOCK_OF`, `HELD_AT`).
- All money is an integer in the ISO 4217 minor unit; the sign carries direction, so negative means money going back to the buyer. The order total is fixed at checkout and later changes are adjustments, never edits. Order and line `status` are derived display values, not sources of truth.
- The label is `ProductReturn`, not `Return`, to avoid the reserved word.
- Every node, relationship and property the queries use is loaded by Import; no query creates anything.
- The full reference ontology, with its import mappings, is in `ONTOLOGY.json`; runnable Cypher is in `QUERIES.cypher`.
- Call it the reference ontology. Users may say "model", "graph model", "data model" or "ontology" — treat these as the same thing.
- Treat its annotations as the authoritative meaning of each term — `description` above all, plus `aliases`, allowed values (`one_of`, `pattern`) and relationship counts. Quote them when explaining the reference ontology, rely on them when adapting queries to the user's own data (an alias often names the user's equivalent label), and never contradict them.

### Roles

| Role | In the reference ontology | What a substitute needs |
| ---- | ------------------------- | ----------------------- |
| The commitment | `Order`, `OrderLine` | A buyer's purchase with fixed checkout money and quantities, and its line items; later changes must live elsewhere, not overwrite these values |
| The sellable item | `ProductVariant` | A stable item identifier (SKU or similar) that lines and stock both point at |
| The promise | `FulfillmentExpectation` | What the buyer was told to expect, which lines and how many units, kept separate from what happened |
| The physical event | `FulfillmentEvent` | Timestamped, append-only shipment or delivery events with a carrier and the lines and units moved |
| The post-order change | `Adjustment`, `ProductReturn` | A signed log of refunds, returns and cancellations with status, plus the operational return with a reason and outcome |
| The money movement | `Payment` | Individual payment transactions per order with a kind, status and signed amount |
| The stock position | `InventoryPosition`, `Location` | Available units of one item at one place, comparable to outstanding demand |

When the user's database differs from the reference ontology, map their labels onto these roles before rewriting anything from `QUERIES.cypher`. A role with no counterpart in their data means the patterns resting on it have no analogue — say so plainly rather than forcing a fit.

## Supporting files

| File | Load when |
| ---- | --------- |
| `NOTICE.md` | The user asks where the reference ontology comes from or what attribution is required |
| `LICENSE.md` | The user asks how the package is licensed (Apache License 2.0) |

## Operational Constraints

- Data loads through the bundled `sample-data/` Import flow, and only through it. Never ship or offer a write-based data seed, a `LOAD CSV` statement, or a `CREATE` script as an alternative loading route.
- Clarify the intended target database and connection before executing, and confirm with the user before running anything that writes.
- No post-import setup is required — do not improvise indexes or constraints after Import.
- Queries open with a `/* @... */` annotation block. Keep the block with the query when showing or running it — it exists to help the user understand the query — and treat it as context, not ground truth: on any conflict, the Cypher logic wins. When adapting a query, update its annotations to match.
- Starting parameter values in `@params` are starting points, not defaults that fit any dataset. Read the result and retune before presenting anything as a finding.
- `@sample` describes the bundled sample data only. Use it only when the connected database holds that sample — you imported it in this conversation, or a lookup of the `@sample` anchor (for example its `$orderId`) finds it. Then use its values as starting parameters, and treat a result that differs from it as a sign the import went wrong. Otherwise ignore it: never present it, or anything derived from it, as an expectation of the user's own data.
- Money checks compare integers exactly. If the user's source stores amounts as decimals, in a different unit, or with per-line rounding, convert to the ISO 4217 minor unit first or compare within a stated tolerance.
- Timestamps are ZONED DATETIME values. Pass instants as ISO 8601 strings through `datetime()`, and use the current time for `$asOf` unless the user is replaying a historical snapshot.
- Requires Neo4j 5 or later. No APOC or GDS needed.

## Response Shape

When returning guidance, keep output structured:

```text
Reference ontology assumptions
Cypher (if requested)
What this reconciles
Tuning options
Validation approach
```
