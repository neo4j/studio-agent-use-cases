// # Commerce Orders queries
//
// Prerequisites: Neo4j 5 or later (Cypher 5). No APOC or GDS procedures are used.
// Every node, relationship and property used below is loaded by Import from the
// reference ontology; no query creates anything, and no SETUP.md is needed.
// All money values are integers in the ISO 4217 minor unit (for example cents).
// Timestamps are ZONED DATETIME values, so parameters that carry an instant are
// passed as ISO 8601 strings and converted with datetime().

// ## Adapting these queries
//
// These queries assume the reference ontology in `ONTOLOGY.json`. When the
// user's database differs — their own ontology, a modified one, or a database
// that predates this package — the queries are patterns to rebuild, not
// Cypher to run.
//
// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`)
//    rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no
//    counterpart means the pattern below it has no analogue — say so
//    rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe
//    what the rewritten query actually does.

// ## Order detail with lines and variants

/*
 * @name           Order detail with lines and variants
 * @description    Returns one order with each of its lines and the product
 *                 variant each line is for, showing the quantities captured
 *                 at checkout, the current active quantity (quantityTotal)
 *                 and the units shipped so far (quantityFulfilled).
 * @params         orderId - The id of the order to inspect. String.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per order line: order number, placement time,
 *                 currency, order total, line id, variant sku and title,
 *                 unit price, original, current and shipped quantities, and
 *                 the line's derived status.
 * @usage          Use as the starting point when a buyer or agent asks "what
 *                 is in this order and where does it stand". Money values are
 *                 in the ISO 4217 minor unit of the order currency.
 * @tags           order, line, variant, status
 * @sample         Bundled sample data only: $orderId = 'ord-0007' returns 2
 *                 rows, lines line-00014 (SKU-024) and line-00015 (SKU-022),
 *                 both with status fulfilled.
 */
MATCH (o:Order {id: $orderId})-[:CONTAINS]->(l:OrderLine)-[:OF_VARIANT]->(v:ProductVariant)
RETURN o.orderNumber AS orderNumber, o.placedAt AS placedAt, o.currency AS currency, o.total AS orderTotal,
       l.id AS lineId, v.sku AS sku, v.title AS variantTitle, l.unitPrice AS unitPrice,
       l.quantityOriginal AS quantityOriginal, l.quantityTotal AS quantityTotal,
       l.quantityFulfilled AS quantityFulfilled, l.status AS lineStatus
ORDER BY l.id;

// ## Bundle and add-on lines

/*
 * @name           Bundle and add-on lines
 * @description    Finds order lines that have child lines nested under them
 *                 (bundles and add-ons) and lists each parent with its
 *                 children and their variants.
 * @params         limit - Maximum parent lines to return. Integer. Start at 25
 *                     and raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per parent line: order number, parent line id and
 *                 sku, and the child lines as a list of line id and sku pairs.
 * @usage          Use to review how bundles are priced and fulfilled. A child
 *                 line has at most one parent; the walk is a single hop, so
 *                 deeper nesting needs a bounded variable-length pattern.
 * @tags           bundle, line, hierarchy
 * @sample         Bundled sample data only: $limit = 25 returns a row for
 *                 parent line line-00009 (order number #1005) with child lines
 *                 line-00609 and line-00610.
 */
MATCH (o:Order)-[:CONTAINS]->(p:OrderLine)<-[:CHILD_OF]-(c:OrderLine)
MATCH (p)-[:OF_VARIANT]->(pv:ProductVariant)
MATCH (c)-[:OF_VARIANT]->(cv:ProductVariant)
WITH o, p, pv, collect({lineId: c.id, sku: cv.sku}) AS children
RETURN o.orderNumber AS orderNumber, p.id AS parentLineId, pv.sku AS parentSku, children
ORDER BY o.orderNumber, p.id
LIMIT $limit;

// ## Orders whose totals do not reconcile

/*
 * @name           Orders whose totals do not reconcile
 * @description    Flags orders where the checkout total differs from
 *                 subtotal + discountTotal + fulfillmentTotal + taxTotal +
 *                 feeTotal, or where the subtotal differs from the sum of the
 *                 order's line totals.
 * @params         limit - Maximum orders to return. Integer. Start at 25 and
 *                     raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unreconciled order: order id and number, the
 *                 recorded total, the recomputed total, the signed difference
 *                 between them, and the signed difference between subtotal and
 *                 the line total sum.
 * @usage          Use as a data-quality gate before any financial analysis.
 *                 The order total is fixed at checkout, so a difference means
 *                 a defect in the source or in the import, not a later change.
 *                 If the source stores money in different units or with
 *                 rounding, expect many false rows and compare within a
 *                 stated tolerance instead of exactly.
 * @tags           order, totals, reconciliation, data-quality
 * @sample         Bundled sample data only: $limit = 25 returns 6 rows;
 *                 order ord-0038 has recorded total 250 below the recomputed
 *                 total.
 */
MATCH (o:Order)-[:CONTAINS]->(l:OrderLine)
WITH o, sum(l.lineTotal) AS lineSum
WITH o, lineSum, o.subtotal + o.discountTotal + o.fulfillmentTotal + o.taxTotal + o.feeTotal AS recomputedTotal
WHERE o.total <> recomputedTotal OR o.subtotal <> lineSum
RETURN o.id AS orderId, o.orderNumber AS orderNumber, o.total AS recordedTotal, recomputedTotal,
       o.total - recomputedTotal AS totalDifference, o.subtotal - lineSum AS subtotalDifference
ORDER BY abs(o.total - recomputedTotal) DESC, o.id
LIMIT $limit;

// ## Lines whose active quantity has drifted

/*
 * @name           Lines whose active quantity has drifted
 * @description    Finds order lines whose current active quantity
 *                 (quantityTotal) differs from quantityOriginal plus the
 *                 signed quantities of the line's completed adjustments.
 * @params         limit - Maximum lines to return. Integer. Start at 25 and
 *                     raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per drifted line: line id, order id, original and
 *                 current quantities, the net quantity of completed
 *                 adjustments, and the unexplained difference.
 * @usage          Use to check that the append-only adjustment log explains
 *                 every change to a line's quantity. Pending and failed
 *                 adjustments are deliberately left out because they have not
 *                 changed the line yet.
 * @tags           line, adjustment, quantity, reconciliation
 * @sample         Bundled sample data only: $limit = 25 returns 5 rows; line
 *                 line-00006 (order ord-0003) has an unexplained difference
 *                 of -1.
 */
MATCH (o:Order)-[:CONTAINS]->(l:OrderLine)
OPTIONAL MATCH (a:Adjustment {status: 'completed'})-[adj:ADJUSTS]->(l)
WITH o, l, coalesce(sum(adj.quantity), 0) AS adjustedQuantity
WHERE l.quantityTotal <> l.quantityOriginal + adjustedQuantity
RETURN l.id AS lineId, o.id AS orderId, l.quantityOriginal AS quantityOriginal, l.quantityTotal AS quantityTotal,
       adjustedQuantity, l.quantityTotal - (l.quantityOriginal + adjustedQuantity) AS unexplainedDifference
ORDER BY abs(l.quantityTotal - (l.quantityOriginal + adjustedQuantity)) DESC, l.id
LIMIT $limit;

// ## Overdue unshipped lines

/*
 * @name           Overdue unshipped lines
 * @description    Finds lines that still have active units not yet shipped
 *                 (quantityTotal above quantityFulfilled) on orders placed
 *                 more than a given number of days before a reference instant.
 * @params         asOf - The reference instant as an ISO 8601 string, for
 *                     example the current time. Use a fixed instant only when
 *                     replaying a historical snapshot.
 *                 maxDays - Days after placement beyond which an unshipped
 *                     line counts as overdue. Integer. Start at the longest
 *                     delivery promise the seller makes plus a few days, or
 *                     with no stated promise at 14, and lower it until the
 *                     list is still reviewable.
 *                 limit - Maximum lines to return. Integer. Start at 50.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per overdue line: order id and number, placement
 *                 time, line id, the units still to ship, and the order's age
 *                 in whole days at the reference instant.
 * @usage          Use to find orders stuck before shipment. Cancelled and
 *                 fully returned lines are excluded because their active
 *                 quantity is already zero. A low maxDays also returns orders
 *                 that are simply recent.
 * @tags           fulfilment, backlog, overdue, order
 * @sample         Bundled sample data only: $asOf = '2026-09-30T12:00:00Z',
 *                 $maxDays = 14, $limit = 50 returns 18 lines across 12
 *                 orders, including order ord-0031.
 */
MATCH (o:Order)-[:CONTAINS]->(l:OrderLine)
WHERE l.quantityTotal > l.quantityFulfilled
  AND o.placedAt < datetime($asOf) - duration({days: $maxDays})
RETURN o.id AS orderId, o.orderNumber AS orderNumber, o.placedAt AS placedAt, l.id AS lineId,
       l.quantityTotal - l.quantityFulfilled AS unitsToShip,
       duration.inDays(o.placedAt, datetime($asOf)).days AS ageDays
ORDER BY ageDays DESC, o.id, l.id
LIMIT $limit;

// ## Lines shipped beyond the quantity ordered

/*
 * @name           Lines shipped beyond the quantity ordered
 * @description    Sums the units each line has on shipped fulfilment events
 *                 and returns lines where that sum exceeds the quantity
 *                 ordered at checkout (quantityOriginal).
 * @params         limit - Maximum lines to return. Integer. Start at 25 and
 *                     raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per over-shipped line: line id, order id, quantity
 *                 ordered, units shipped, and the excess.
 * @usage          Use to catch picking or data-entry errors. Only shipped
 *                 events are counted, because in-transit and delivered events
 *                 repeat units already shipped. The comparison is against
 *                 quantityOriginal, not quantityTotal, since returns lower
 *                 the active quantity after shipping.
 * @tags           fulfilment, shipment, quantity, data-quality
 * @sample         Bundled sample data only: $limit = 25 returns 3 rows, for
 *                 lines line-00054 (order ord-0026), line-00358 and
 *                 line-00369, each shipped 1 unit above the quantity ordered.
 */
MATCH (o:Order)-[:CONTAINS]->(l:OrderLine)<-[f:FULFILLS]-(e:FulfillmentEvent {type: 'shipped'})
WITH o, l, sum(f.quantity) AS unitsShipped
WHERE unitsShipped > l.quantityOriginal
RETURN l.id AS lineId, o.id AS orderId, l.quantityOriginal AS quantityOrdered, unitsShipped,
       unitsShipped - l.quantityOriginal AS excess
ORDER BY excess DESC, l.id
LIMIT $limit;

// ## Delivery time by carrier

/*
 * @name           Delivery time by carrier
 * @description    Measures, for each carrier, the whole days between an order
 *                 being placed and each of its delivered events, and
 *                 summarises them as a count, an average and a 90th
 *                 percentile.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per carrier: delivered events counted, average days
 *                 from placement to delivery, and the 90th percentile.
 * @usage          Use to compare carriers on end-to-end time, which includes
 *                 the seller's own handling before shipment. An order split
 *                 into several shipments contributes one delivered event per
 *                 shipment. Check the delivery count before drawing a
 *                 conclusion from a small carrier.
 * @tags           carrier, delivery, lead-time, fulfilment
 * @sample         Bundled sample data only: returns 3 carriers; SlowBox has
 *                 the longest average, 12 days, ahead of MapleFreight and
 *                 QuickShip.
 */
MATCH (o:Order)-[:HAS_FULFILLMENT_EVENT]->(d:FulfillmentEvent {type: 'delivered'})
WITH d.carrier AS carrier, duration.inDays(o.placedAt, d.occurredAt).days AS elapsedDays
RETURN carrier, count(*) AS deliveries, round(avg(elapsedDays), 1) AS averageDays,
       percentileCont(elapsedDays, 0.9) AS p90Days
ORDER BY averageDays DESC;

// ## Return rate and defect rate by variant

/*
 * @name           Return rate and defect rate by variant
 * @description    For each product variant, compares units returned with
 *                 units shipped and reports the share of shipped units
 *                 returned for any reason and returned as defective.
 * @params         minShipped - Minimum units shipped for a variant to be
 *                     ranked. Integer. A starting point with no strong prior:
 *                     start at 10 and raise it until rates computed from a
 *                     handful of units stop dominating the top of the list.
 *                 limit - Maximum variants to return. Integer. Start at 10.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per variant: sku, title, units shipped, units
 *                 returned, return percentage and defective-return
 *                 percentage, ranked by defective-return percentage.
 * @usage          Use to spot a quality problem concentrated in a few
 *                 variants. Units shipped come from quantityFulfilled and
 *                 units returned from the quantity on RETURNS relationships,
 *                 whatever the return's status. Compare the two percentages:
 *                 a high return rate with a low defective rate points at fit
 *                 or description, not quality.
 * @tags           return, defect, variant, quality
 * @sample         Bundled sample data only: $minShipped = 10, $limit = 10
 *                 ranks SKU-013 first, with 24 units shipped and 14 returned,
 *                 ahead of SKU-029 and SKU-014.
 */
MATCH (l:OrderLine)-[:OF_VARIANT]->(v:ProductVariant)
WHERE l.quantityFulfilled > 0
WITH v, sum(l.quantityFulfilled) AS unitsShipped
WHERE unitsShipped >= $minShipped
OPTIONAL MATCH (v)<-[:OF_VARIANT]-(:OrderLine)<-[r:RETURNS]-(:ProductReturn)
WITH v, unitsShipped, sum(coalesce(r.quantity, 0)) AS unitsReturned,
     sum(CASE WHEN r.reason = 'defective' THEN r.quantity ELSE 0 END) AS unitsDefective
RETURN v.sku AS sku, v.title AS title, unitsShipped, unitsReturned,
       round(100.0 * unitsReturned / unitsShipped, 1) AS returnPercent,
       round(100.0 * unitsDefective / unitsShipped, 1) AS defectivePercent
ORDER BY defectivePercent DESC, returnPercent DESC, sku
LIMIT $limit;

// ## Customers who return unusually often

/*
 * @name           Customers who return unusually often
 * @description    Counts each customer's orders and returns and ranks
 *                 customers by returns per order, keeping those with at least
 *                 a minimum number of returns.
 * @params         minReturns - Minimum returns a customer must have. Integer.
 *                     Start at 3 so a single unlucky purchase does not
 *                     qualify, then raise it until the list is reviewable by
 *                     hand.
 *                 limit - Maximum customers to return. Integer. Start at 10.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per customer: id, name, orders placed, returns
 *                 made, and returns per order.
 * @usage          Use to find customers for a policy review, not as a verdict:
 *                 genuine buyers of apparel or footwear return often for fit.
 *                 Guest orders have no customer and are not counted. Exchange
 *                 orders are included in the order count.
 * @tags           customer, return, abuse, risk
 * @sample         Bundled sample data only: $minReturns = 3, $limit = 10
 *                 returns 2 customers, cust-0042 (29 orders, 16 returns) and
 *                 cust-0007 (28 orders, 13 returns).
 */
MATCH (c:Customer)-[:PLACED]->(o:Order)
WITH c, count(o) AS ordersPlaced
MATCH (c)-[:PLACED]->(:Order)<-[:RETURN_OF]-(r:ProductReturn)
WITH c, ordersPlaced, count(DISTINCT r) AS returnCount
WHERE returnCount >= $minReturns
RETURN c.id AS customerId, c.firstName + ' ' + c.lastName AS name, ordersPlaced, returnCount,
       round(1.0 * returnCount / ordersPlaced, 2) AS returnsPerOrder
ORDER BY returnsPerOrder DESC, returnCount DESC, customerId
LIMIT $limit;

// ## Exchange chains

/*
 * @name           Exchange chains
 * @description    Follows each return that ended in an exchange from the
 *                 original order, through the returned line and its reason,
 *                 to the replacement order and the variant sent instead.
 * @params         limit - Maximum exchanges to return. Integer. Start at 25.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per exchanged line: return number, original order
 *                 number, returned sku, return reason, replacement order
 *                 number and replacement sku.
 * @usage          Use to see which variants customers swap away from and what
 *                 they swap to. A return whose outcome is an exchange but
 *                 which has no replacement order yet is not returned by this
 *                 query.
 * @tags           return, exchange, order, chain
 * @sample         Bundled sample data only: $limit = 25 returns 11 rows,
 *                 including return RMA-0002 from order number #1005, replaced by
 *                 order number #1331.
 */
MATCH (o:Order)<-[:RETURN_OF]-(r:ProductReturn {outcome: 'exchange'})-[:EXCHANGED_FOR]->(x:Order)
MATCH (r)-[rl:RETURNS]->(:OrderLine)-[:OF_VARIANT]->(v:ProductVariant)
MATCH (x)-[:CONTAINS]->(:OrderLine)-[:OF_VARIANT]->(xv:ProductVariant)
RETURN r.returnNumber AS returnNumber, o.orderNumber AS originalOrder, v.sku AS returnedSku, rl.reason AS reason,
       x.orderNumber AS replacementOrder, xv.sku AS replacementSku
ORDER BY r.returnNumber
LIMIT $limit;

// ## Order after-sales trail

/*
 * @name           Order after-sales trail
 * @description    Returns the subgraph of everything that happened to one
 *                 order after checkout: its payments, its adjustments, the
 *                 returns that produced those adjustments, the payment that
 *                 settled each adjustment, and any exchange order a return
 *                 led to.
 * @params         orderId - The id of the order to inspect. String.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: order number, then counts of payments,
 *                 adjustments, returns, settled adjustments and exchange
 *                 orders, and trail, the list of paths themselves (order to
 *                 payment, order to adjustment, order to return to
 *                 adjustment, order to adjustment to settling payment, order
 *                 to return to exchange order). Draw trail to see the shape.
 * @usage          Use to explain one order's money and goods after it was
 *                 placed, typically after a reconciliation query flags it. An
 *                 adjustment with no path through to a payment was never
 *                 settled, and a return with no path to an adjustment has no
 *                 money effect recorded. Only these relationships are
 *                 followed, so each path is at most two hops and the result
 *                 stays small for any order; an unknown id returns no row.
 * @tags           order, return, refund, exchange, subgraph, explain
 * @sample         Bundled sample data only: $orderId = 'ord-0001' returns one
 *                 row with 3 payments, 1 adjustment, 1 return and 1 settled
 *                 adjustment.
 */
MATCH (o:Order {id: $orderId})
OPTIONAL MATCH payments = (o)-[:PAID_BY]->(:Payment)
WITH o, collect(payments) AS paymentPaths
OPTIONAL MATCH adjustments = (o)-[:HAS_ADJUSTMENT]->(:Adjustment)
WITH o, paymentPaths, collect(adjustments) AS adjustmentPaths
OPTIONAL MATCH returns = (o)<-[:RETURN_OF]-(:ProductReturn)-[:RESULTED_IN]->(:Adjustment)
WITH o, paymentPaths, adjustmentPaths, collect(returns) AS returnPaths
OPTIONAL MATCH refunds = (o)-[:HAS_ADJUSTMENT]->(:Adjustment)-[:SETTLED_BY]->(:Payment)
WITH o, paymentPaths, adjustmentPaths, returnPaths, collect(refunds) AS refundPaths
OPTIONAL MATCH exchanges = (o)<-[:RETURN_OF]-(:ProductReturn)-[:EXCHANGED_FOR]->(:Order)
WITH o, paymentPaths, adjustmentPaths, returnPaths, refundPaths, collect(exchanges) AS exchangePaths
RETURN o.orderNumber AS orderNumber,
       size(paymentPaths) AS payments, size(adjustmentPaths) AS adjustments,
       size(returnPaths) AS returns, size(refundPaths) AS settledAdjustments,
       size(exchangePaths) AS exchanges,
       paymentPaths + adjustmentPaths + returnPaths + refundPaths + exchangePaths AS trail;

// ## Refunds owed but not settled

/*
 * @name           Refunds owed but not settled
 * @description    Finds completed adjustments that return money to the buyer
 *                 (negative amount) and checks each against the payment that
 *                 settled it: missing, not completed, or for a different
 *                 amount.
 * @params         limit - Maximum adjustments to return. Integer. Start at 25
 *                     and raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per problem adjustment: order id, adjustment id and
 *                 type, adjustment amount, settling payment id, status and
 *                 amount where there is one, and the problem found.
 * @usage          Use to find customers owed money or refunded the wrong
 *                 amount. Pending and failed adjustments are excluded because
 *                 no money movement is due yet. Adjustments with an amount of
 *                 zero, such as exchanges, are excluded.
 * @tags           refund, adjustment, payment, reconciliation
 * @sample         Bundled sample data only: $limit = 25 returns 7 rows: 4
 *                 with no settling payment (including adjustment adj-00015 on
 *                 order ord-0010) and 3 where the amount differs.
 */
MATCH (o:Order)-[:HAS_ADJUSTMENT]->(a:Adjustment {status: 'completed'})
WHERE a.amount < 0
OPTIONAL MATCH (a)-[:SETTLED_BY]->(p:Payment)
WITH o, a, p
WHERE p IS NULL OR p.status <> 'completed' OR p.amount <> a.amount
RETURN o.id AS orderId, a.id AS adjustmentId, a.type AS adjustmentType, a.amount AS adjustmentAmount,
       p.id AS paymentId, p.status AS paymentStatus, p.amount AS paymentAmount,
       CASE WHEN p IS NULL THEN 'no settling payment'
            WHEN p.status <> 'completed' THEN 'payment not completed'
            ELSE 'amount differs' END AS problem
ORDER BY o.id, a.id
LIMIT $limit;

// ## Orders with an unexpected payment position

/*
 * @name           Orders with an unexpected payment position
 * @description    Compares the net money actually collected on each order
 *                 (completed captures plus completed refunds, the latter
 *                 negative) with the net money expected (the order total plus
 *                 the amounts of its completed adjustments).
 * @params         limit - Maximum orders to return. Integer. Start at 25 and
 *                     raise it if the list is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per order where the two differ: order id and
 *                 number, net collected, net expected, and the signed gap
 *                 (collected minus expected).
 * @usage          Use for payment reconciliation. A negative gap means the
 *                 seller is owed money (failed or partial capture, or an
 *                 over-refund); a positive gap means the buyer is owed money.
 *                 Authorisations and voids are ignored because they do not
 *                 move money. Orders that are recent enough for capture to be
 *                 genuinely pending will appear until the capture completes.
 * @tags           payment, reconciliation, order, finance
 * @sample         Bundled sample data only: $limit = 25 returns 15 rows,
 *                 including order ord-0012 (collected 42430, expected 43930,
 *                 gap -1500) and order ord-0174 (nothing collected).
 */
MATCH (o:Order)
OPTIONAL MATCH (o)-[:PAID_BY]->(p:Payment {status: 'completed'})
WHERE p.kind IN ['capture', 'refund']
WITH o, coalesce(sum(p.amount), 0) AS netCollected
OPTIONAL MATCH (o)-[:HAS_ADJUSTMENT]->(a:Adjustment {status: 'completed'})
WITH o, netCollected, o.total + coalesce(sum(a.amount), 0) AS netExpected
WHERE netCollected <> netExpected
RETURN o.id AS orderId, o.orderNumber AS orderNumber, netCollected, netExpected, netCollected - netExpected AS gap
ORDER BY abs(netCollected - netExpected) DESC, o.id
LIMIT $limit;

// ## Variants short of open demand

/*
 * @name           Variants short of open demand
 * @description    Compares, for each variant, the units still to ship across
 *                 all orders (quantityTotal minus quantityFulfilled on lines
 *                 with active units outstanding) with the units available
 *                 across all inventory positions.
 * @params         limit - Maximum variants to return. Integer. Start at 25.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per short variant: sku, title, open units, available
 *                 units, and the shortfall.
 * @usage          Use to prioritise replenishment. Open demand counts every
 *                 line with units outstanding, including recent orders that
 *                 are not yet late, and available stock is summed over every
 *                 location, so a variant can be short at the location that
 *                 needs it even when it is not short overall.
 * @tags           inventory, demand, stock, replenishment
 * @sample         Bundled sample data only: $limit = 25 returns 3 rows, for
 *                 SKU-012 (3 open, 2 available), SKU-017 (4 open, 3
 *                 available) and SKU-021 (3 open, 2 available).
 */
MATCH (l:OrderLine)-[:OF_VARIANT]->(v:ProductVariant)
WHERE l.quantityTotal > l.quantityFulfilled
WITH v, sum(l.quantityTotal - l.quantityFulfilled) AS openUnits
MATCH (i:InventoryPosition)-[:STOCK_OF]->(v)
WITH v, openUnits, sum(i.available) AS availableUnits
WHERE availableUnits < openUnits
RETURN v.sku AS sku, v.title AS title, openUnits, availableUnits, openUnits - availableUnits AS shortfall
ORDER BY shortfall DESC, sku
LIMIT $limit;

// ## Node-key constraints
//
// Import creates these node keys from `ONTOLOGY.json`; the statements are listed
// so the live database can be checked against them (`SHOW CONSTRAINTS`). Do not
// run them after an import.

CREATE CONSTRAINT customer_id_key IF NOT EXISTS FOR (n:Customer) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT address_id_key IF NOT EXISTS FOR (n:Address) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT order_id_key IF NOT EXISTS FOR (n:Order) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT order_line_id_key IF NOT EXISTS FOR (n:OrderLine) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT product_variant_sku_key IF NOT EXISTS FOR (n:ProductVariant) REQUIRE n.sku IS NODE KEY;
CREATE CONSTRAINT fulfillment_expectation_id_key IF NOT EXISTS FOR (n:FulfillmentExpectation) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT fulfillment_event_id_key IF NOT EXISTS FOR (n:FulfillmentEvent) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT adjustment_id_key IF NOT EXISTS FOR (n:Adjustment) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT product_return_id_key IF NOT EXISTS FOR (n:ProductReturn) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT payment_id_key IF NOT EXISTS FOR (n:Payment) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT location_id_key IF NOT EXISTS FOR (n:Location) REQUIRE n.id IS NODE KEY;
CREATE CONSTRAINT inventory_position_id_key IF NOT EXISTS FOR (n:InventoryPosition) REQUIRE n.id IS NODE KEY;
