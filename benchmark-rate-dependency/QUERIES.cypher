// # Benchmark Rates: Contract Dependency and Fallbacks — Query Guidance

// Cypher for the `benchmark-rate-dependency` use case. Every query references only labels, relationship types, and properties defined in the reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.23 or later and Cypher 5 (Aura is current): the queries use `SHORTEST` path selectors and the scoped `CALL () { … }` subquery. No APOC or Graph Data Science required.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the bundled `sample-data/` CSVs, or the user's own data mapped onto the reference ontology.
// - A **contract** here is a `Loan`, a `Security` or a floating `SwapLeg`: each references at most one `Rate` through `REFERENCES_RATE`. A `Trade` depends on rates only through its floating legs, so a query given a `tradeId` works on that trade's legs.
// - A rate is **working** only when its `status` is `active`. `ceased` and `non-representative` rates both need a fallback.
// - A contract follows only the `FALLS_BACK_TO` steps whose `fallbackProvision` equals the `fallbackProvision` on its own `REFERENCES_RATE` relationship; an empty value means the contract has no fallback language. Fallback walks are bounded at three steps, and so are `DERIVED_FROM` walks, which contain no cycles. A chain longer than three steps is cut short, and a contract whose working rate sits beyond the third step is reported as having none.
// - Amounts: `Loan.currentBalance` is in US dollars; `Security.faceAmountOutstanding` and `SwapLeg.notional` are in the contract's own `currency`. Queries sum amounts only within one currency and never convert between currencies.
// - Dates are ZONED DATETIME at midnight UTC; only the calendar date carries meaning. The queries wrap them in `date()` for display.
// - No `SETUP.md` statements are needed, and no query creates a label, relationship type, or property.
// - Queries run from single-rate lookups and an inventory, through dependency and fallback walks for one rate or one contract, to portfolio checks on fallbacks, hedges and administrator concentration.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Rate overview

/*
 * @name           Rate overview
 * @description    Gathers what the reference ontology holds about one rate
 *                 into a single row: its type, tenor, currency, status and
 *                 cessation date, its administrator, the rates it is
 *                 calculated from and the rates calculated from it, the
 *                 fallback steps that leave it, and how many contracts
 *                 reference it.
 * @params         rateId - Rate.rateId of the rate to describe.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: rate fields, administrator name, calculatedFrom
 *                 and feedsRates as lists of rateId, fallbackStepsOut as
 *                 text of the form `provision step n -> rateId`, counts of
 *                 loans, securities and swapLegs referencing the rate, and
 *                 withoutFallbackProvision, the contracts among them with
 *                 no fallback provision. No row when the rateId does not
 *                 exist.
 * @usage          The starting point for any question about one rate. To
 *                 find a rate by name, match on Rate.name instead.
 * @tags           rate, lookup, overview, administrator
 * @sample         Bundled sample data only: $rateId = 'RATE-010' returns 1
 *                 row: Brightwater Dollar Interbank Offered Rate 3M, ceased
 *                 2023-06-30, with 5 fallback steps out (FBP-02, FBP-04,
 *                 FBP-05, FBP-06, FBP-07) and 144 loans, 24 securities and
 *                 60 swap legs, 8 of them without a fallback provision.
 */
MATCH (r:Rate {rateId: $rateId})-[:ADMINISTERED_BY]->(a:LegalEntity)
OPTIONAL MATCH (r)-[:DERIVED_FROM]->(src:Rate)
WITH r, a, collect(src.rateId) AS calculatedFrom
OPTIONAL MATCH (dep:Rate)-[:DERIVED_FROM]->(r)
WITH r, a, calculatedFrom, collect(dep.rateId) AS feedsRates
OPTIONAL MATCH (r)-[f:FALLS_BACK_TO]->(fb:Rate)
WITH r, a, calculatedFrom, feedsRates,
     collect(f.fallbackProvision + ' step ' + toString(f.fallbackOrder) + ' -> ' + fb.rateId) AS fallbackStepsOut
OPTIONAL MATCH (c)-[ref:REFERENCES_RATE]->(r)
RETURN r.rateId AS rateId, r.name AS rateName, r.rateType AS rateType, r.tenor AS tenor, r.currency AS currency,
       r.status AS status, date(r.cessationDate) AS cessationDate, a.name AS administrator,
       calculatedFrom, feedsRates, fallbackStepsOut,
       sum(CASE WHEN c:Loan THEN 1 ELSE 0 END) AS loans,
       sum(CASE WHEN c:Security THEN 1 ELSE 0 END) AS securities,
       sum(CASE WHEN c:SwapLeg THEN 1 ELSE 0 END) AS swapLegs,
       sum(CASE WHEN c IS NOT NULL AND ref.fallbackProvision IS NULL THEN 1 ELSE 0 END) AS withoutFallbackProvision;

// ## Benchmark usage inventory

/*
 * @name           Benchmark usage inventory
 * @description    Lists every rate with its status, announced or actual
 *                 cessation date, administrator, and the number of loans,
 *                 securities and swap legs that reference it directly,
 *                 with how many of those have no fallback provision. Rates
 *                 that are no longer usable come first, then rates with an
 *                 announced cessation, then the rest by usage.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per rate: rateId, rateName, currency, tenor,
 *                 status, cessationDate, administrator, contracts, loans,
 *                 securities, swapLegs and withoutFallbackProvision. Rates
 *                 that no contract references appear with zero counts.
 * @usage          The register a benchmark-transition or benchmark-
 *                 regulation team keeps of the rates in use. Counts are
 *                 direct references only; Benchmark blast radius adds the
 *                 contracts that depend on a rate through rates derived
 *                 from it. An active rate with contracts lacking a
 *                 fallback provision is normal for overnight rates and a
 *                 finding for a rate with an announced cessation.
 * @tags           rate, inventory, benchmark, fallback, portfolio
 * @sample         Bundled sample data only: returns 25 rows; the first
 *                 six are the ceased or non-representative rates, led by
 *                 RATE-010 (228 contracts, 8 without a fallback
 *                 provision), then RATE-025, active with cessation
 *                 announced for 2027-12-31 (51 contracts, 13 without).
 */
MATCH (r:Rate)-[:ADMINISTERED_BY]->(a:LegalEntity)
OPTIONAL MATCH (c)-[ref:REFERENCES_RATE]->(r)
WITH r, a, c, ref
RETURN r.rateId AS rateId, r.name AS rateName, r.currency AS currency, r.tenor AS tenor, r.status AS status,
       date(r.cessationDate) AS cessationDate, a.name AS administrator,
       count(c) AS contracts,
       sum(CASE WHEN c:Loan THEN 1 ELSE 0 END) AS loans,
       sum(CASE WHEN c:Security THEN 1 ELSE 0 END) AS securities,
       sum(CASE WHEN c:SwapLeg THEN 1 ELSE 0 END) AS swapLegs,
       sum(CASE WHEN c IS NOT NULL AND ref.fallbackProvision IS NULL THEN 1 ELSE 0 END) AS withoutFallbackProvision
ORDER BY CASE WHEN status <> 'active' THEN 0 WHEN cessationDate IS NOT NULL THEN 1 ELSE 2 END, contracts DESC, rateId;

// ## Benchmark blast radius

/*
 * @name           Benchmark blast radius
 * @description    Finds every rate calculated from one rate, directly or
 *                 through other rates, and the contracts that reference
 *                 each: what a methodology change, a publication outage or
 *                 a cessation of that rate reaches. One row per dependent
 *                 rate, with the derivation route to the anchor.
 * @params         rateId - Rate.rateId of the rate whose dependants to
 *                     find, usually an overnight rate.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per dependent rate, the anchor itself first
 *                 (hops 0): rateId, rateName, status, administrator,
 *                 hops (DERIVED_FROM steps to the anchor), counts of
 *                 loans, securities and swapLegs referencing it,
 *                 loanBalanceUsd, securityFaceAmount and legNotional
 *                 (securities and legs in their own currency, normally
 *                 the rate's), and p, the derivation route itself, for
 *                 display.
 * @usage          Walks DERIVED_FROM up to three steps, choosing the
 *                 shortest route when a rate is derived through more than
 *                 one; a chain deeper than three steps drops its farthest
 *                 rates from the result. Counts DERIVED_FROM dependence
 *                 only: a contract that merely names one of these rates as
 *                 a fallback is not counted (Contracts stranded if a rate
 *                 ceased covers that).
 * @tags           rate, dependency, derived rate, impact, graph
 * @sample         Bundled sample data only: $rateId = 'RATE-001' (Castmoor
 *                 Dollar Overnight Rate) returns 8 rows: the anchor (338
 *                 contracts), RATE-002, RATE-003, RATE-005 and RATE-006 at
 *                 1 hop, and RATE-004, RATE-007 and RATE-008 at 2 hops.
 *                 RATE-012 and RATE-013, also USD, are not derived from it
 *                 and do not appear.
 */
MATCH (anchor:Rate {rateId: $rateId})
MATCH p = SHORTEST 1 (d:Rate)-[:DERIVED_FROM]->{0,3}(anchor)
MATCH (d)-[:ADMINISTERED_BY]->(a:LegalEntity)
OPTIONAL MATCH (c)-[:REFERENCES_RATE]->(d)
WITH d, a, p, c
RETURN d.rateId AS rateId, d.name AS rateName, d.status AS status, a.name AS administrator, length(p) AS hops,
       sum(CASE WHEN c:Loan THEN 1 ELSE 0 END) AS loans,
       sum(CASE WHEN c:Security THEN 1 ELSE 0 END) AS securities,
       sum(CASE WHEN c:SwapLeg THEN 1 ELSE 0 END) AS swapLegs,
       sum(CASE WHEN c:Loan THEN c.currentBalance ELSE 0 END) AS loanBalanceUsd,
       sum(CASE WHEN c:Security THEN c.faceAmountOutstanding ELSE 0 END) AS securityFaceAmount,
       sum(CASE WHEN c:SwapLeg THEN c.notional ELSE 0 END) AS legNotional,
       p
ORDER BY hops, rateId;

// ## Contract rate dependencies

/*
 * @name           Contract rate dependencies
 * @description    For one loan, security, swap leg or trade, follows the
 *                 rate each contract references up through the rates it is
 *                 calculated from, and names the administrator of every
 *                 rate on the way: everything the contract's floating
 *                 payments ultimately rest on.
 * @params         contractId - a Loan.loanId, Security.securityId,
 *                     SwapLeg.legId or Trade.tradeId; a tradeId covers
 *                     the trade's floating legs.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per (contract, upstream rate), the referenced
 *                 rate first (hops 0): contractId, referencedRateId,
 *                 rateId, rateName, status, hops, administrator, and p, the
 *                 route from the contract through REFERENCES_RATE and
 *                 DERIVED_FROM, for display. No row for a fixed leg or an
 *                 unknown identifier.
 * @usage          Walks DERIVED_FROM up to three steps and keeps the
 *                 shortest route to each upstream rate. Upstream rates
 *                 with a different administrator from the referenced rate
 *                 are the dependencies a contract-level view hides.
 * @tags           contract, dependency, administrator, derived rate, graph
 * @sample         Bundled sample data only: $contractId = 'T-00012' (a
 *                 basis swap) returns 5 rows: leg T-00012-1 on RATE-004,
 *                 calculated from RATE-002 and through it RATE-001; leg
 *                 T-00012-2 on RATE-006 (Ellery), calculated from RATE-001
 *                 (Castmoor).
 */
CALL () {
  MATCH (c:Loan {loanId: $contractId}) RETURN c
  UNION
  MATCH (c:Security {securityId: $contractId}) RETURN c
  UNION
  MATCH (c:SwapLeg {legId: $contractId}) RETURN c
  UNION
  MATCH (:Trade {tradeId: $contractId})-[:HAS_LEG]->(c:SwapLeg) RETURN c
}
MATCH p = SHORTEST 1 (c)-[:REFERENCES_RATE]->(:Rate)-[:DERIVED_FROM]->{0,3}(src:Rate)
MATCH (src)-[:ADMINISTERED_BY]->(a:LegalEntity)
RETURN coalesce(c.loanId, c.securityId, c.legId) AS contractId, nodes(p)[1].rateId AS referencedRateId,
       src.rateId AS rateId, src.name AS rateName, src.status AS status, length(p) - 1 AS hops,
       a.name AS administrator, p
ORDER BY contractId, hops, rateId;

// ## Fallback waterfall for a contract

/*
 * @name           Fallback waterfall for a contract
 * @description    For one loan, security, swap leg or trade, walks the
 *                 fallback provision each contract follows, step by step
 *                 from the rate it references, and marks the step whose
 *                 rate the contract pays on today: the first active rate
 *                 in the waterfall.
 * @params         contractId - a Loan.loanId, Security.securityId,
 *                     SwapLeg.legId or Trade.tradeId; a tradeId covers
 *                     the trade's floating legs.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per (contract, step), step 0 being the
 *                 referenced rate: contractId, fallbackProvision, step,
 *                 rateId, rateName, status, spreadAdjustmentBp (the step's
 *                 spread in basis points, null at step 0), appliesNow
 *                 (true on the first active rate), and p, the route from
 *                 the contract to that step, for display. A contract with
 *                 no fallback provision returns step 0 only.
 * @usage          Follows only the FALLS_BACK_TO steps whose
 *                 fallbackProvision matches the contract's, up to three
 *                 steps. No row with appliesNow true means the contract
 *                 has no working rate. The spread applies to the rate the
 *                 contract lands on.
 * @tags           contract, fallback, waterfall, spread adjustment, graph
 * @sample         Bundled sample data only: $contractId = 'SEC-00012'
 *                 returns 3 rows under FBP-07: RATE-010 (ceased), RATE-009
 *                 (ceased), then RATE-006 (active, appliesNow, 25.75 bp).
 */
CALL () {
  MATCH (c:Loan {loanId: $contractId}) RETURN c
  UNION
  MATCH (c:Security {securityId: $contractId}) RETURN c
  UNION
  MATCH (c:SwapLeg {legId: $contractId}) RETURN c
  UNION
  MATCH (:Trade {tradeId: $contractId})-[:HAS_LEG]->(c:SwapLeg) RETURN c
}
MATCH (c)-[ref:REFERENCES_RATE]->(r:Rate)
MATCH p = (c)-[ref]->(r)-[ss:FALLS_BACK_TO*0..3]->(x:Rate)
WHERE all(s IN ss WHERE s.fallbackProvision = ref.fallbackProvision)
WITH c, ref, p, x, ss, nodes(p)[1..] AS rates
RETURN coalesce(c.loanId, c.securityId, c.legId) AS contractId, ref.fallbackProvision AS fallbackProvision,
       length(p) - 1 AS step, x.rateId AS rateId, x.name AS rateName, x.status AS status,
       CASE WHEN size(ss) = 0 THEN null ELSE last(ss).spreadAdjustment END AS spreadAdjustmentBp,
       x.status = 'active' AND all(n IN rates[..-1] WHERE n.status <> 'active') AS appliesNow, p
ORDER BY contractId, step;

// ## Contracts with no working fallback

/*
 * @name           Contracts with no working fallback
 * @description    Finds every contract that references a ceased or
 *                 non-representative rate and has no working rate to fall
 *                 back to: either it has no fallback provision, or every
 *                 rate its provision leads to is itself ceased or
 *                 non-representative.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per contract: contractType, contractId, tradeId
 *                 (for a swap leg), rateId, rateStatus, cessationDate,
 *                 fallbackProvision, reason, rateChain (the rates walked,
 *                 referenced rate first), amount and amountCurrency, and
 *                 p, the longest fallback walk from the contract, for
 *                 display.
 * @usage          The fallback walk is bounded at three steps; a working
 *                 rate beyond the third step is missed and the contract is
 *                 reported here. A contract whose provision reaches an
 *                 active rate after passing through ceased ones is not
 *                 returned: Fallback waterfall for a contract shows which
 *                 rate it lands on. Contracts on rates with an announced
 *                 cessation are not returned until the status changes.
 * @tags           fallback, cessation, contract, portfolio, graph
 * @sample         Bundled sample data only: returns 28 rows: 23 with no
 *                 fallback provision (10 loans, 8 securities and 5 swap
 *                 legs, 3 of them on non-representative RATE-023) and 5
 *                 securities SEC-00007 to SEC-00011 whose FBP-06 chain runs
 *                 RATE-010, RATE-011, RATE-009, all ceased. SEC-00012 to
 *                 SEC-00014 (FBP-07, second fallback active) are not
 *                 returned.
 */
MATCH (r:Rate)
WHERE r.status IN ['ceased', 'non-representative']
MATCH (c)-[ref:REFERENCES_RATE]->(r)
MATCH p = (c)-[ref]->(r)-[ss:FALLS_BACK_TO*0..3]->(x:Rate)
WHERE all(s IN ss WHERE s.fallbackProvision = ref.fallbackProvision)
WITH c, ref, r, p ORDER BY length(p) DESC
WITH c, ref, r, collect(p) AS walks
WHERE none(w IN walks WHERE last(nodes(w)).status = 'active')
WITH c, ref, r, walks[0] AS p
OPTIONAL MATCH (t:Trade)-[:HAS_LEG]->(c)
RETURN CASE WHEN c:Loan THEN 'Loan' WHEN c:Security THEN 'Security' ELSE 'SwapLeg' END AS contractType,
       coalesce(c.loanId, c.securityId, c.legId) AS contractId, t.tradeId AS tradeId,
       r.rateId AS rateId, r.status AS rateStatus, date(r.cessationDate) AS cessationDate,
       ref.fallbackProvision AS fallbackProvision,
       CASE WHEN ref.fallbackProvision IS NULL THEN 'no fallback provision'
            ELSE 'every fallback rate is ceased or non-representative' END AS reason,
       [n IN nodes(p)[1..] | n.rateId] AS rateChain,
       CASE WHEN c:Loan THEN c.currentBalance WHEN c:Security THEN c.faceAmountOutstanding ELSE c.notional END AS amount,
       CASE WHEN c:Loan THEN 'USD' ELSE c.currency END AS amountCurrency,
       p
ORDER BY rateStatus, rateId, contractType, contractId;

// ## Contracts stranded if a rate ceased

/*
 * @name           Contracts stranded if a rate ceased
 * @description    What-if for a cessation: treats one rate, and every rate
 *                 calculated from it, as lost, and finds the contracts
 *                 that have a working rate today but would have none
 *                 afterwards, because their referenced rate and every rate
 *                 on their fallback walk is lost or already unusable.
 * @params         rateId - Rate.rateId of the rate assumed to cease.
 *                 limit - Maximum rows, largest amounts first. Start at
 *                     50 and raise it if the result is cut off.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per stranded contract: contractType, contractId,
 *                 tradeId (for a swap leg), referencedRateId,
 *                 fallbackProvision, rateChain (each rate on the walk with
 *                 its current status), amount and amountCurrency, and p,
 *                 the route from the contract to the first lost rate on
 *                 its walk, for display.
 * @usage          Read-only: the lost rate is a parameter, nothing is
 *                 changed. Rates calculated from the lost rate are taken
 *                 as lost with it, up to three DERIVED_FROM steps away;
 *                 fallback walks are bounded at three steps. A contract
 *                 whose provision reaches an active rate outside the lost
 *                 set is safe and not returned; contracts with no working
 *                 rate today are left to Contracts with no working
 *                 fallback.
 * @tags           what-if, cessation, fallback, single point of failure, graph
 * @sample         Bundled sample data only: $rateId = 'RATE-006', $limit =
 *                 50 returns 13 rows: SEC-00012 to SEC-00014 (FBP-07, via
 *                 ceased RATE-009), L-00011 to L-00016 (FBP-05, a single
 *                 step to RATE-006) and L-00023 to L-00026 (on RATE-006,
 *                 no provision). L-00017 to L-00022 (FBP-04, which goes on
 *                 to RATE-004) are not returned.
 */
MATCH (target:Rate {rateId: $rateId})
OPTIONAL MATCH (d:Rate)-[:DERIVED_FROM*1..3]->(target)
WITH target, collect(DISTINCT d) AS derived
WITH [target] + derived AS lost
UNWIND lost AS hit
MATCH p = (c)-[ref:REFERENCES_RATE]->(r:Rate)-[ss:FALLS_BACK_TO*0..3]->(hit)
WHERE all(s IN ss WHERE s.fallbackProvision = ref.fallbackProvision)
WITH lost, c, ref, r, p ORDER BY length(p)
WITH lost, c, ref, r, collect(p)[0] AS p
OPTIONAL MATCH (r)-[ts:FALLS_BACK_TO*1..3]->(fb:Rate)
WHERE all(t IN ts WHERE t.fallbackProvision = ref.fallbackProvision)
WITH lost, c, ref, r, p, [r] + collect(DISTINCT fb) AS walk
WHERE any(x IN walk WHERE x.status = 'active')
  AND none(x IN walk WHERE x.status = 'active' AND NOT x IN lost)
OPTIONAL MATCH (t:Trade)-[:HAS_LEG]->(c)
RETURN CASE WHEN c:Loan THEN 'Loan' WHEN c:Security THEN 'Security' ELSE 'SwapLeg' END AS contractType,
       coalesce(c.loanId, c.securityId, c.legId) AS contractId, t.tradeId AS tradeId,
       r.rateId AS referencedRateId, ref.fallbackProvision AS fallbackProvision,
       [x IN walk | x.rateId + ' (' + x.status + ')'] AS rateChain,
       CASE WHEN c:Loan THEN c.currentBalance WHEN c:Security THEN c.faceAmountOutstanding ELSE c.notional END AS amount,
       CASE WHEN c:Loan THEN 'USD' ELSE c.currency END AS amountCurrency,
       p
ORDER BY amount DESC, contractId
LIMIT $limit;

// ## Hedge basis mismatches

/*
 * @name           Hedge basis mismatches
 * @description    Finds hedges whose trade has no floating leg on the
 *                 rate the hedged loan or security references, and says
 *                 how far apart they are: a different rate only, or also a
 *                 different tenor or currency. Each is basis risk the
 *                 hedge leaves open.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per mismatched hedge: tradeId, productType,
 *                 hedgedItemType, hedgedItemId, itemRateId, itemTenor,
 *                 itemCurrency, hedgeRateIds, hedgeTenors and
 *                 hedgeCurrencies (one entry per rate on the trade's
 *                 floating legs), hedgeRatesNotActive, and mismatches, a
 *                 list from rate, tenor and currency. Most mismatches
 *                 first.
 * @usage          A hedge matches when any floating leg of the trade
 *                 references the same rate as the hedged item, so a basis
 *                 swap with one leg on the item's rate is not returned.
 *                 Tenor is compared as written, so a missing tenor matches
 *                 only another missing tenor. A trade with no floating leg
 *                 is returned with empty hedge lists.
 * @tags           hedge, basis risk, tenor, currency, portfolio
 * @sample         Bundled sample data only: returns 6 rows: T-00009
 *                 (rate and tenor, loan on 1M RATE-005 hedged with 3M
 *                 RATE-006), T-00010 (rate and tenor), T-00011 (rate and
 *                 currency), and T-00006, T-00007 and T-00008 (rate only;
 *                 T-00008's leg is on ceased RATE-010). The basis swap
 *                 T-00012 is not returned.
 */
MATCH (t:Trade)-[:HEDGES]->(item)
MATCH (item)-[:REFERENCES_RATE]->(ir:Rate)
OPTIONAL MATCH (t)-[:HAS_LEG]->(:SwapLeg)-[:REFERENCES_RATE]->(hr:Rate)
WITH t, item, ir, collect(DISTINCT hr) AS hedgeRates
WHERE NOT ir IN hedgeRates
RETURN t.tradeId AS tradeId, t.productType AS productType,
       CASE WHEN item:Loan THEN 'Loan' ELSE 'Security' END AS hedgedItemType,
       coalesce(item.loanId, item.securityId) AS hedgedItemId,
       ir.rateId AS itemRateId, ir.tenor AS itemTenor, ir.currency AS itemCurrency,
       [h IN hedgeRates | h.rateId] AS hedgeRateIds,
       [h IN hedgeRates | h.tenor] AS hedgeTenors,
       [h IN hedgeRates | h.currency] AS hedgeCurrencies,
       [h IN hedgeRates WHERE h.status <> 'active' | h.rateId] AS hedgeRatesNotActive,
       ['rate']
         + CASE WHEN none(h IN hedgeRates WHERE coalesce(h.tenor, '') = coalesce(ir.tenor, '')) THEN ['tenor'] ELSE [] END
         + CASE WHEN none(h IN hedgeRates WHERE h.currency = ir.currency) THEN ['currency'] ELSE [] END AS mismatches
ORDER BY size(mismatches) DESC, tradeId;

// ## Administrator dependency

/*
 * @name           Administrator dependency
 * @description    For each administrator and amount currency, totals the
 *                 contracts that depend on its rates, directly or through
 *                 rates calculated from them, and their share of all
 *                 floating-rate amounts in that currency: the
 *                 concentration a benchmark-regulation or operational
 *                 resilience review asks about.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per (administrator, amountCurrency):
 *                 administratorId, administrator, ratesAdministered,
 *                 derivedRatesElsewhere (dependent rates published by
 *                 other administrators), contracts, directContracts (on
 *                 its own rates), amount, directAmount, and
 *                 shareOfCurrencyPct, amount as a percentage of every
 *                 contract amount in that currency. Largest share first.
 * @usage          A contract counts under every administrator its rate
 *                 depends on within three DERIVED_FROM steps, so shares
 *                 in one currency add up to more than 100. Loan balances
 *                 count as USD; securities and legs in their own currency.
 *                 Fallback rates are not counted.
 * @tags           administrator, concentration, dependency, aggregation
 * @sample         Bundled sample data only: returns 11 rows. Castmoor Rate
 *                 Administration Inc. (LE-001) is behind 45.0% of USD
 *                 amounts (1,052 contracts), though only 471 contracts
 *                 reference its own rates; the rest reference four rates
 *                 other administrators derive from its overnight rate.
 */
MATCH (x)-[:REFERENCES_RATE]->(:Rate)
WITH CASE WHEN x:Loan THEN 'USD' ELSE x.currency END AS ccy,
     sum(CASE WHEN x:Loan THEN x.currentBalance WHEN x:Security THEN x.faceAmountOutstanding ELSE x.notional END) AS total
WITH collect([ccy, total]) AS totals
MATCH (a:LegalEntity)<-[:ADMINISTERED_BY]-(own:Rate)
MATCH (d:Rate)-[:DERIVED_FROM*0..3]->(own)
WITH totals, a, collect(DISTINCT own) AS ownRates, collect(DISTINCT d) AS dependentRates
UNWIND dependentRates AS d
MATCH (c)-[:REFERENCES_RATE]->(d)
WITH totals, a, ownRates, dependentRates, d, c,
     CASE WHEN c:Loan THEN 'USD' ELSE c.currency END AS ccy,
     CASE WHEN c:Loan THEN c.currentBalance WHEN c:Security THEN c.faceAmountOutstanding ELSE c.notional END AS amt
WITH totals, a, size(ownRates) AS ratesAdministered, size(dependentRates) - size(ownRates) AS derivedRatesElsewhere,
     ccy, count(c) AS contracts, sum(CASE WHEN d IN ownRates THEN 1 ELSE 0 END) AS directContracts,
     sum(amt) AS amount, sum(CASE WHEN d IN ownRates THEN amt ELSE 0 END) AS directAmount
WITH a, ratesAdministered, derivedRatesElsewhere, ccy, contracts, directContracts, amount, directAmount,
     [t IN totals WHERE t[0] = ccy][0][1] AS currencyTotal
RETURN a.entityId AS administratorId, a.name AS administrator, ccy AS amountCurrency, ratesAdministered,
       derivedRatesElsewhere, contracts, directContracts, round(amount, 2) AS amount,
       round(directAmount, 2) AS directAmount, round(100.0 * amount / currencyTotal, 1) AS shareOfCurrencyPct
ORDER BY shareOfCurrencyPct DESC, administratorId, amountCurrency;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database (`SHOW CONSTRAINTS`), not to be run: recreating them conflicts with the constraints Import already made.

CREATE CONSTRAINT rate_rateId_key IF NOT EXISTS FOR (n:Rate) REQUIRE n.rateId IS NODE KEY;
CREATE CONSTRAINT legal_entity_entityId_key IF NOT EXISTS FOR (n:LegalEntity) REQUIRE n.entityId IS NODE KEY;
CREATE CONSTRAINT loan_loanId_key IF NOT EXISTS FOR (n:Loan) REQUIRE n.loanId IS NODE KEY;
CREATE CONSTRAINT security_securityId_key IF NOT EXISTS FOR (n:Security) REQUIRE n.securityId IS NODE KEY;
CREATE CONSTRAINT trade_tradeId_key IF NOT EXISTS FOR (n:Trade) REQUIRE n.tradeId IS NODE KEY;
CREATE CONSTRAINT swap_leg_legId_key IF NOT EXISTS FOR (n:SwapLeg) REQUIRE n.legId IS NODE KEY;
