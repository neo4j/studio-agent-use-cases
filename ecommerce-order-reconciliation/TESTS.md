# Ecommerce Order Reconciliation tests

The test oracle for the bundled sample data. The runtime never loads this file.

## How to run

1. Use a disposable database.
2. Import the CSVs through the Import flow using `ONTOLOGY.json`. No `SETUP.md` statements are needed.
3. Run each query in `QUERIES.cypher` with the parameters given below and compare against the invariant first, then the expected figures.

## Sample-data profile

Synthetic, produced by a deterministic seeded generator (kept outside the package). The reference instant for "now" in the data is 2026-09-30T12:00:00Z; orders were placed between January and the end of September 2026, in CAD.

Nodes:

| Label | Rows |
| ----- | ---- |
| Customer | 160 |
| Address | 240 |
| Order | 341 (33 guest orders; 11 exchange orders, source `exchange`) |
| OrderLine | 631 (20 are child lines under 10 bundle parents) |
| ProductVariant | 40 |
| FulfillmentExpectation | 354 (13 orders are split into two) |
| FulfillmentEvent | 636 (325 shipped, 311 delivered) |
| Adjustment | 87 (75 completed returns, 10 completed cancellations, 2 pending returns) |
| ProductReturn | 77 (64 refund completed, 11 exchange completed, 1 refund requested, 1 refund received) |
| Payment | 730 (330 authorization, 327 completed capture, 3 failed capture, 70 completed refund) |
| Location | 3 |
| InventoryPosition | 100 |

Relationships: PLACED 308, HAS_ADDRESS 207, BILLED_TO 341, CONTAINS 631, CHILD_OF 20, OF_VARIANT 631, EXPECTS 354, COVERS 631, DELIVERS_TO 354, HAS_FULFILLMENT_EVENT 636, FULFILLS 1146, SHIPPED_FROM 325, HAS_ADJUSTMENT 87, ADJUSTS 97, RETURN_OF 77, RETURNS 77, RESULTED_IN 77, EXCHANGED_FOR 11, PAID_BY 730, SETTLED_BY 70, STOCK_OF 100, HELD_AT 100.

Money conventions in the data: all values are integer cents. Order totals reconcile exactly except for the seeded defects. Refunds and cancellations are negative. Exchange orders have a total of 0 (the subtotal is offset by an equal discount).

### Seeded signals

- **Total mismatches (6 orders):** ord-0038, ord-0054, ord-0150, ord-0191, ord-0304, ord-0310 have a recorded total 250 or 500 below the sum of their components. Their payments were captured for the recorded total, so they do not appear in the payment-position query.
- **Quantity drift (5 lines):** line-00006, line-00031, line-00273, line-00348, line-00367 have quantityTotal 1 lower than quantityOriginal plus completed adjustments. None has any adjustment.
- **Stuck orders (12):** ord-0031, ord-0078, ord-0085, ord-0088, ord-0121, ord-0123, ord-0135, ord-0194, ord-0217, ord-0220, ord-0257, ord-0294 are over 20 days old and never ship at least one expectation.
- **Over-shipment (3 lines):** line-00054 (ord-0026), line-00358 (ord-0191), line-00369 (ord-0201) shipped one unit above the quantity ordered. ord-0191 is also one of the total-mismatch orders.
- **Slow carrier:** SlowBox deliveries take more than twice as long as QuickShip's, with MapleFreight between.
- **Defective cluster:** SKU-013, SKU-014 and SKU-029 are returned as defective at a far higher rate than every other variant.
- **Serial returners:** cust-0042 and cust-0007 each return a large share of their orders, mostly for fit or change of mind.
- **Exchanges (11):** RMA-0002 (ord-0005 to ord-0331), RMA-0007 (ord-0027 to ord-0332), RMA-0011, RMA-0016, RMA-0021, RMA-0026, RMA-0034, RMA-0039, RMA-0044, RMA-0063, RMA-0070, each with replacement orders ord-0331 to ord-0341 in sequence.
- **Refund settlement defects (7 adjustments):** adj-00015, adj-00027, adj-00038, adj-00048 (orders ord-0010, ord-0076, ord-0136, ord-0162) are completed refunds with no settling payment; adj-00018, adj-00032, adj-00045 (orders ord-0033, ord-0094, ord-0157) are settled by a refund payment 300 smaller in magnitude than the adjustment.
- **Payment defects (8 orders besides the refund defects):** ord-0012, ord-0089, ord-0103, ord-0226, ord-0254 were captured for less than the total; ord-0174, ord-0185, ord-0221 have a failed capture and nothing collected.
- **Stock shortfalls (3 variants):** SKU-012, SKU-017, SKU-021 have available stock one unit below open demand.

### Background noise

- Two returns are not yet complete (one requested, one received); their adjustments are pending and have a negative amount. They are excluded by the completed filter in the refund and payment queries and are the near-miss for them.
- 10 cancelled orders are fully refunded and reconcile in every query; their lines have an active quantity of zero.
- Two further orders (ord-0318, ord-0320) are between 7 and 14 days old and still have units to ship; they are the near-miss for the overdue query's day threshold.
- Orders in the last twelve days are partly unshipped as normal background.
- Two customers (cust-0042, cust-0007) are seeded; five other customers have exactly 2 returns, the near-miss for the serial-returner threshold.
- SKU-001, SKU-002 and SKU-003 are ordinary variants with low return rates and no defective returns.
- Bundle children are priced at a quarter of the variant price and ship with their parent.

## Order detail with lines and variants

**Parameters:** `$orderId = 'ord-0007'`.

**Invariant:** returns exactly one row per line of the order, with each line's variant sku and the quantities stored on the line; an unknown id returns no rows.

**Expected:** 2 rows, line-00014 (SKU-024, 1 unit) and line-00015 (SKU-022, 1 unit), both status `fulfilled`, order total 15367.

## Bundle and add-on lines

**Parameters:** `$limit = 25`.

**Invariant:** returns one row per parent line that has at least one child; no row has a parent with an empty child list; lines with no children never appear.

**Expected:** 10 rows. The first by order number is the parent line-00009 on order number #1005 (ord-0005), with children line-00609 and line-00610.

## Orders whose totals do not reconcile

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the six seeded total-mismatch orders and no other order; every row's totalDifference is non-zero.

**Expected:** 6 rows. ord-0054, ord-0150 and ord-0310 have totalDifference -500; ord-0038, ord-0191 and ord-0304 have -250. subtotalDifference is 0 on every row.

**Sensitivity:** none. The check is exact. A source that rounds each tax line separately would add false rows.

## Lines whose active quantity has drifted

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the five seeded drift lines and no other line. Lines reduced by completed returns or cancellations do not appear because the adjustments explain the reduction. The two pending return adjustments do not change any line and do not appear.

**Expected:** 5 rows, each with unexplainedDifference -1 and adjustedQuantity 0; line-00006 is on ord-0003 with quantityOriginal 2 and quantityTotal 1.

## Overdue unshipped lines

**Parameters:** `$asOf = '2026-09-30T12:00:00Z'`, `$maxDays = 14`, `$limit = 50`.

**Invariant:** returns exactly the lines of the twelve stuck orders that have units still to ship and no line from any order placed within `$maxDays` of `$asOf`; cancelled and fully returned lines never appear.

**Expected:** 18 lines across the 12 stuck orders, including ord-0031. The order with the greatest ageDays is first.

**Sensitivity:** at `$maxDays = 7` the result grows to 21 lines across 14 orders, adding ord-0318 and ord-0320. The value 14 is a round starting value, not derived from a domain rule. The seeded stuck orders were made more than 20 days old so that they stay in the result for any threshold up to 20; above that, some may drop out.

## Lines shipped beyond the quantity ordered

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the three seeded over-shipped lines; each has excess 1. No line whose shipped units equal its quantity ordered appears, including lines later reduced by returns.

**Expected:** 3 rows: line-00054 (ord-0026), line-00358 (ord-0191), line-00369 (ord-0201).

## Delivery time by carrier

**Parameters:** none.

**Invariant:** returns one row per carrier with at least one delivered event, ordered by averageDays descending; SlowBox is first and QuickShip last.

**Expected:** 3 rows. SlowBox 42 deliveries, average 12.0 days, p90 14.0; MapleFreight 112 deliveries, average 7.5, p90 9.0; QuickShip 157 deliveries, average 5.0, p90 6.4. Days are whole days between placement and the delivered event.

## Return rate and defect rate by variant

**Parameters:** `$minShipped = 10`, `$limit = 10`.

**Invariant:** the three defect-cluster variants (SKU-013, SKU-014, SKU-029) are the three highest by defective percentage and the only variants with a defective percentage above 25; every ranked variant has at least `$minShipped` units shipped.

**Expected:** order by defectivePercent: SKU-013 (24 shipped, 14 returned, 58.3% returned, 50.0% defective), then SKU-029 (19, 9, 47.4, 31.6) ahead of SKU-014 (19, 8, 42.1, 31.6) because the two tie on defective percentage and the query breaks ties by return percentage, followed by ordinary variants with 0.0 defective percent. 39 of 40 variants have at least 10 units shipped, so one variant is excluded at 10.

**Sensitivity:** at `$minShipped = 20` the two 19-unit cluster variants (SKU-014 and SKU-029) drop out of the ranking, which is why a floor must be chosen with the catalogue's volumes in mind. The value 10 is a starting point with no strong prior; it was not derived from the seeded design.

## Customers who return unusually often

**Parameters:** `$minReturns = 3`, `$limit = 10`.

**Invariant:** returns exactly the two seeded customers, cust-0042 and cust-0007, with cust-0042 first; guest orders are never counted.

**Expected:** 2 rows: cust-0042 (29 orders, 16 returns, 0.55 per order) and cust-0007 (28 orders, 13 returns, 0.46 per order).

**Sensitivity:** at `$minReturns = 2` the result grows to 7 customers. The five ordinary customers have exactly 2 returns on far fewer orders, so ranking by returns per order places them at or above the seeded pair only when their order count is small. The value 3 is a starting point; it was not derived from any domain rule.

## Exchange chains

**Parameters:** `$limit = 25`.

**Invariant:** one row per returned line whose return has an exchange order; returns with outcome refund never appear, and every row has a replacement order.

**Expected:** 11 rows, RMA-0002 (original order number #1005, replaced by #1331) through RMA-0070 (#1280, replaced by #1341). Order numbers are `#` followed by 1000 plus the numeric part of the order id. Each replacement order has a single line.

## Order after-sales trail

**Parameters:** `$orderId = 'ord-0001'`.

**Invariant:** one row, whose five counts equal the number of paths of each kind in `trail`: a payment path for every payment on the order, an adjustment path for every adjustment, a return-to-adjustment path for every return, a settled-adjustment path for every adjustment with a settling payment, and a return-to-exchange path for every exchange. An order with no after-sales history returns one row with zero counts apart from its payments; an unknown id returns no row.

**Expected:** for `ord-0001` (#1001): 3 payments, 1 adjustment, 1 return, 1 settled adjustment, 0 exchanges, and the six paths #1001 → pay-00001, #1001 → pay-00002, #1001 → pay-00671, #1001 → adj-00011, #1001 ← RMA-0001 → adj-00011 and #1001 → adj-00011 → pay-00671.

Near miss, `ord-0010` (#1010): 2 payments, 1 adjustment, 1 return, 0 settled adjustments, 0 exchanges. The return reaches adj-00015, but no path continues from adj-00015 to a payment: this is the seeded refund with no settling payment that "Refunds owed but not settled" also reports.

Exchange, `ord-0005` (#1005): 2 payments, 1 adjustment, 1 return, 0 settled adjustments, 1 exchange. The path #1005 ← RMA-0002 → #1331 leads to the replacement order, and RMA-0002 also reaches adj-00012.

## Refunds owed but not settled

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the seven seeded refund defects: four completed refund adjustments with no settling payment and three whose settling payment amount differs; no pending adjustment and no zero-amount (exchange) adjustment appears.

**Expected:** 7 rows. Problem `no settling payment`: adj-00015 (ord-0010), adj-00027 (ord-0076), adj-00038 (ord-0136), adj-00048 (ord-0162). Problem `amount differs`: adj-00018 (ord-0033), adj-00032 (ord-0094), adj-00045 (ord-0157).

## Orders with an unexpected payment position

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the orders with a seeded payment or refund defect: the 5 short captures, the 3 failed captures and the 7 refund defects; no cancelled order, no exchange order (total 0) and no order whose only anomaly is a pending adjustment appears.

**Expected:** 15 rows, in this order with these gaps (collected minus expected): ord-0185 -26894, ord-0174 -12316, ord-0221 -8926, ord-0162 +8500, ord-0010 +7100, ord-0076 +3600, ord-0136 +3400, ord-0254 -2500, ord-0012 -1500, ord-0089 -1500, ord-0103 -800, ord-0226 -800, then ord-0033, ord-0094 and ord-0157 at +300 each. Failed captures have a gap equal to minus the order total (and 0 collected), short captures have negative gaps, refunds with no settling payment have a positive gap equal to the unsettled refund, and refund amount differences have gaps of +300.

## Variants short of open demand

**Parameters:** `$limit = 25`.

**Invariant:** returns exactly the three variants seeded with less available stock than open demand; each has shortfall 1.

**Expected:** 3 rows, each with shortfall 1, ordered by sku: SKU-012 (3 open, 2 available), SKU-017 (4 open, 3 available), SKU-021 (3 open, 2 available).

**Sensitivity:** open demand includes orders that are recent and not yet late. Every other variant has far more available stock than open demand, so none appears.
