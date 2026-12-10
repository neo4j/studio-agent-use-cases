// # Structured Finance: Pool and Tranche Look-through — Queries

// Runnable Cypher for the reference ontology in `ONTOLOGY.json`, simplest first.

// ## Prerequisites

// - Neo4j 5.23 or later (including Aura and 2025.x releases), Cypher 5. The queries use quantified path patterns, `COLLECT {}` and `COUNT {}` subqueries and the `CALL (x) { … }` variable-scope clause. No APOC or GDS.
// - The reference ontology imported through the Import flow, either from the bundled sample CSVs or from the user's own data mapped onto it. No post-import setup is needed, and no query writes to the database.
// - Live collateral is a `CONTAINS` relationship with no `removalDate`. Every query ignores removed constituents (paid off, repurchased, substituted or sold), and keeps them out of every walk through a CDO's pool.
// - Look-through walks run tranche → deal → pool, then down through tranches held in a CDO's pool, at most four CDO layers deep. Real CDO chains are one to three layers; raise the bound only if the user's data is deeper.
// - Attachment and detachment points are percentages of the deal's collateral balance at closing; `HOLDS.weightPct` is a percentage of the fund's total net assets.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit. A database that records only current pool membership (no removal dates) still supports every query, but cannot tell a double pledge from a repurchase it has not recorded.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Capital structure of a deal

/*
 * @name           Capital structure of a deal
 * @description    Lists a deal's tranches in order of payment priority, with
 *                 each tranche's attachment and detachment points, thickness,
 *                 face amount outstanding and coupon, the deal's trustee and
 *                 collateral manager, and whether each tranche's detachment
 *                 point meets the attachment point of the tranche above it.
 *                 Also counts the CDO pools that hold each tranche today and
 *                 the funds that hold it.
 * @params         dealId - Identifier of the deal, as in Deal.dealId.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per tranche, most senior first: deal, dealType,
 *                 trustee, manager (null for a static deal), priority,
 *                 tranche, securityType, attachmentPct, detachmentPct,
 *                 thicknessPct, meetsTrancheAbove (false marks a gap or an
 *                 overlap in the stack; the top tranche must detach at 100),
 *                 faceOutstanding, couponPct (null for a residual or equity
 *                 tranche), liveInCdoPools, fundsHolding.
 * @usage          The starting point for any question about one deal: who
 *                 absorbs losses first, how thick each slice is, and which
 *                 tranches have been resold into CDOs. Tranches that rank
 *                 equally share a priority and are each compared with the
 *                 lowest tranche of the priority above. Cash-flow waterfall
 *                 and prepayment modelling are out of scope.
 * @tags           capital structure, tranche, attachment, detachment,
 *                 subordination, credit enhancement, lookup
 * @sample         Bundled sample data only: $dealId = 'DL-07' returns 5 rows
 *                 for Silverpine Mortgage Trust 2020-1 (RMBS, trustee
 *                 Greystair Trust Company, no manager): Class A 12-100,
 *                 M-1 7-12, M-2 3.5-7, B 1-3.5, CE 0-1, all meeting the
 *                 tranche above. M-1 and M-2 are each live in one CDO pool;
 *                 M-2's earlier holding in a second CDO pool was sold and is
 *                 not counted.
 */
MATCH (d:Deal {dealId: $dealId})<-[t:TRANCHE_OF]-(s:Security)
OPTIONAL MATCH (d)-[:MANAGED_BY]->(m:LegalEntity)
OPTIONAL MATCH (tr:LegalEntity)-[:TRUSTEE_OF]->(d)
WITH d, m, tr, t, s,
     COLLECT { MATCH (d)<-[a:TRANCHE_OF]-(above:Security) WHERE a.priority < t.priority
               RETURN above.attachmentPoint ORDER BY a.priority DESC, above.attachmentPoint LIMIT 1 } AS aboveAttach
RETURN d.name AS deal, d.dealType AS dealType, tr.name AS trustee, m.name AS manager,
       t.priority AS priority, s.name AS tranche, s.securityType AS securityType,
       s.attachmentPoint AS attachmentPct, s.detachmentPoint AS detachmentPct,
       round(s.detachmentPoint - s.attachmentPoint, 2) AS thicknessPct,
       s.detachmentPoint = coalesce(aboveAttach[0], 100.0) AS meetsTrancheAbove,
       s.faceAmountOutstanding AS faceOutstanding, s.couponRate AS couponPct,
       COUNT { (s)<-[c:CONTAINS]-(:Pool) WHERE c.removalDate IS NULL } AS liveInCdoPools,
       COUNT { (s)<-[:HOLDS]-(:Fund) } AS fundsHolding
ORDER BY priority, tranche;

// ## Double-pledged collateral

/*
 * @name           Double-pledged collateral
 * @description    Finds loans that are live collateral in more than one pool
 *                 at the same time: pledged to two deals, or twice within one.
 *                 A loan can back only one pool; a second live pledge is a
 *                 data or sale error that overstates the collateral of both
 *                 deals. A loan removed from one pool (repurchased or
 *                 substituted) and placed in another is not double pledged.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per double-pledged loan, largest balance first:
 *                 loanId, originator, servicer, currentBalance, status,
 *                 livePools (how many), liveDeals (how many distinct deals),
 *                 pledges (each live pool with its inclusion date, earliest
 *                 first).
 * @usage          For trustees and securitisation reporting teams checking a
 *                 new deal's loan tape against existing deals, and for
 *                 investors checking that the collateral behind two deals is
 *                 really distinct. The earliest pledge usually has the better
 *                 claim; the later deal's sale is the one to investigate.
 * @tags           double pledging, collateral integrity, loan tape, trustee,
 *                 data quality
 * @sample         Bundled sample data only: returns 3 rows, LN-02933,
 *                 LN-02932 and LN-02934 by balance, each originated by Bexmoor
 *                 Residential Funding LLC and live in both Bexmoor
 *                 Residential Trust 2022-1 Group 1 (since 2022-05-19) and
 *                 Bexmoor Residential Trust 2023-2 Group 1 (since
 *                 2023-09-14). LN-02935, removed from a 2022-1 pool on
 *                 2023-05-11 and then placed in a 2023-2 pool, is not
 *                 returned.
 */
MATCH (l:Loan)<-[c:CONTAINS]-(p:Pool)<-[:BACKED_BY]-(d:Deal)
WHERE c.removalDate IS NULL
WITH l, count(p) AS livePools, count(DISTINCT d) AS liveDeals
WHERE livePools >= 2
OPTIONAL MATCH (l)-[:ORIGINATED_BY]->(o:LegalEntity)
OPTIONAL MATCH (l)-[:SERVICED_BY]->(sv:LegalEntity)
RETURN l.loanId AS loanId, o.name AS originator, sv.name AS servicer,
       l.currentBalance AS currentBalance, l.status AS status, livePools, liveDeals,
       COLLECT { MATCH (l)<-[c2:CONTAINS]-(p2:Pool) WHERE c2.removalDate IS NULL
                 RETURN p2.name + ' since ' + toString(date(c2.inclusionDate))
                 ORDER BY c2.inclusionDate, p2.name } AS pledges
ORDER BY currentBalance DESC, loanId;

// ## Tranche look-through to collateral

/*
 * @name           Tranche look-through to collateral
 * @description    Follows a tranche down to the loan pools that ultimately
 *                 back it: through its own deal's pools and, for a CDO or CDO
 *                 squared, through every tranche its pool holds today, layer
 *                 by layer, until it reaches pools of loans. Returns each
 *                 route with the tranches along it and the state of the pool
 *                 at its end.
 * @params         securityId - Identifier of the tranche, as in
 *                     Security.securityId.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per route from the tranche to a pool holding loans:
 *                 tranche, cdoLayers (0 for a tranche backed directly by
 *                 loans), trancheChain (the tranches along the route,
 *                 starting with the one asked about), dealTypes (the deal
 *                 type at each step), collateralPool, poolType, liveLoans,
 *                 liveBalance, poolFactor (live balance over the original
 *                 principal of every loan ever in the pool), states (where
 *                 the pool's live mortgage loans are secured, empty for
 *                 loans with no property), and route, the path itself, for
 *                 display.
 * @usage          Answers what a CDO or CDO-squared tranche is really made
 *                 of. Two routes can end at the same pool through different
 *                 intermediate tranches; each is a separate exposure, so do
 *                 not deduplicate them before weighing the result. Tranches
 *                 sold out of a CDO's pool (removalDate set) are not
 *                 followed. The walk stops at four CDO layers: a tranche
 *                 whose rows all stop at cdoLayers 4 may go deeper. The route
 *                 shows where the collateral is, not how much of its losses
 *                 reach the tranche; that needs the waterfall.
 * @tags           look-through, CDO, CDO squared, collateral, pool factor,
 *                 path, graph
 * @sample         Bundled sample data only: $securityId = 'SEC-0057'
 *                 (Corvane CDO Squared 2022-1 Class A) returns 4 rows, all
 *                 at cdoLayers 2 and all ending at Silverpine Mortgage Trust
 *                 2020-1 Group 1 (158 live loans, all in NV), through
 *                 Tamsworth Mezzanine CDO 2021-2 Class B or C and Silverpine
 *                 Class M-1 or M-2. $securityId = 'SEC-0049' (Tamsworth ABS
 *                 CDO 2022-1 Class A) returns 14 rows at cdoLayers 1, and no
 *                 Silverpine route, because that CDO sold its Silverpine M-2
 *                 on 2024-02-22.
 */
MATCH route = (t:Security {securityId: $securityId})-[:TRANCHE_OF]->(:Deal)-[:BACKED_BY]->(:Pool)
      ((:Pool)-[c:CONTAINS]->(:Security)-[:TRANCHE_OF]->(:Deal)-[:BACKED_BY]->(:Pool)
        WHERE c.removalDate IS NULL){0,4}
      (pool:Pool)
WHERE EXISTS { (pool)-[:CONTAINS]->(:Loan) }
CALL (pool) {
  MATCH (pool)-[ci:CONTAINS]->(l:Loan)
  OPTIONAL MATCH (l)-[:SECURED_BY]->(pr:Property)
  WITH l, pr, ci.removalDate IS NULL AS live
  RETURN sum(CASE WHEN live THEN 1 ELSE 0 END) AS liveLoans,
         sum(CASE WHEN live THEN l.currentBalance ELSE 0.0 END) AS liveBalance,
         sum(l.principalAmount) AS originalPrincipal,
         collect(DISTINCT CASE WHEN live THEN pr.state END) AS states
}
RETURN t.name AS tranche, size(c) AS cdoLayers,
       [n IN nodes(route) WHERE n:Security | n.name] AS trancheChain,
       [n IN nodes(route) WHERE n:Deal | n.dealType] AS dealTypes,
       pool.name AS collateralPool, pool.poolType AS poolType,
       liveLoans, round(liveBalance, 2) AS liveBalance,
       round(liveBalance / originalPrincipal, 4) AS poolFactor,
       COLLECT { UNWIND states AS s WITH s ORDER BY s RETURN s } AS states,
       route
ORDER BY cdoLayers DESC, collateralPool, trancheChain;

// ## Hidden regional delinquency exposure

/*
 * @name           Hidden regional delinquency exposure
 * @description    Starts from troubled mortgage loans in one state and walks
 *                 up to every fund holding a tranche exposed to them: through
 *                 the pool and deal that hold the loans, and on up through
 *                 every CDO whose pool holds one of that deal's tranches
 *                 today. Shows funds whose exposure to a regional problem is
 *                 hidden behind deals they do not hold directly.
 * @params         state - Two-letter US state code of the properties, as in
 *                     Property.state, e.g. 'FL'.
 *                 statuses - Loan statuses that count as troubled, as in
 *                     Loan.status, e.g. ['delinquent', 'in default'].
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per fund, held tranche and route to a pool with
 *                 troubled loans: fund, fundType, heldTranche,
 *                 heldAttachmentPct, weightPct (of the fund's net assets),
 *                 cdoLayers (0 when the fund holds the deal's own tranche),
 *                 dealChain (from the held tranche's deal down to the deal
 *                 holding the loans), trancheChain (the tranches along the
 *                 same route, from the held one down), collateralPool,
 *                 troubledLoans, troubledBalance, and route, the path
 *                 itself, for display.
 * @usage          For risk and reporting teams asking which portfolios a
 *                 regional downturn reaches. A fund appears once per route,
 *                 so a CDO holding two tranches of the same deal gives two
 *                 rows. Only live loans in live pools count: a troubled loan
 *                 already removed from its pool, or a tranche a CDO has sold,
 *                 does not expose anyone. heldAttachmentPct says how much
 *                 subordination sits under the held tranche, not whether
 *                 these losses reach it. The upward walk stops at four CDO
 *                 layers.
 * @tags           look-through, regional exposure, delinquency, CDO, fund,
 *                 contagion, path, graph
 * @sample         Bundled sample data only: $state = 'AZ', $statuses =
 *                 ['delinquent', 'in default'] returns 6 rows: Caldermoor
 *                 Senior ABS ETF (Harrowmere Mortgage Trust 2021-2 Class A,
 *                 8 troubled loans) and Brisemont Mortgage Opportunities Fund
 *                 (Quillfield Residential Mortgage Trust 2023-1 Class M-1,
 *                 6) directly; Gorsefield Structured Credit Fund and
 *                 Hollinmere Total Return Fund through Tamsworth ABS CDO
 *                 2022-1, two routes each. Penwarden Home Loan Trust 2022-1
 *                 (18 AZ loans, all current) and Bexmoor Residential Trust
 *                 2022-1 (one delinquent AZ loan, removed) expose no one.
 */
MATCH (:Property {state: $state})<-[:SECURED_BY]-(l:Loan)<-[c:CONTAINS]-(pool:Pool)
WHERE c.removalDate IS NULL AND l.status IN $statuses
WITH pool, count(l) AS troubledLoans, sum(l.currentBalance) AS troubledBalance
MATCH route = (pool)<-[:BACKED_BY]-(:Deal)<-[:TRANCHE_OF]-(:Security)
      ((:Security)<-[cs:CONTAINS]-(:Pool)<-[:BACKED_BY]-(:Deal)<-[:TRANCHE_OF]-(:Security)
        WHERE cs.removalDate IS NULL){0,4}
      (held:Security)<-[h:HOLDS]-(f:Fund)
RETURN f.name AS fund, f.fundType AS fundType, held.name AS heldTranche,
       held.attachmentPoint AS heldAttachmentPct, h.weightPct AS weightPct, size(cs) AS cdoLayers,
       reverse([n IN nodes(route) WHERE n:Deal | n.name]) AS dealChain,
       reverse([n IN nodes(route) WHERE n:Security | n.name]) AS trancheChain,
       pool.name AS collateralPool, troubledLoans, round(troubledBalance, 2) AS troubledBalance,
       route
ORDER BY fund, heldTranche, collateralPool, trancheChain;

// ## Servicer concentration beneath a fund

/*
 * @name           Servicer concentration beneath a fund
 * @description    Looks through every tranche a fund holds, down through any
 *                 CDO layers, to the live loans beneath, and ranks the
 *                 servicers of those loans by share. A loan reached through
 *                 several holdings or routes is counted once.
 * @params         fundId - Identifier of the fund, as in Fund.fundId.
 *                 limit - Maximum number of servicers to return, e.g. 10.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per servicer, most loans first: fund, servicer,
 *                 loans, loanSharePct, balance, balanceSharePct, deals (how
 *                 many deals' pools the servicer's loans sit in), dealNames.
 * @usage          Servicer failure or transfer disrupts collections on every
 *                 loan it services, across every deal, so a fund diversified
 *                 by deal can still depend on one servicer. Counts and
 *                 balances are not weighted by the fund's share of each
 *                 tranche; they describe the collateral beneath, not the
 *                 fund's loss. Loan share and balance share diverge when
 *                 asset classes mix: auto loans are many and small, CLO loans
 *                 few and large.
 * @tags           servicer, concentration, look-through, operational risk,
 *                 fund
 * @sample         Bundled sample data only: $fundId = 'FND-09' (Kilnworth
 *                 Diversified ABS Fund), $limit = 10 returns 8 rows from 1,856
 *                 distinct live loans across five deals. First: Northfen
 *                 Loan Servicing LLC, 801 loans, 43.2% of loans and 42.9% of
 *                 balance, in all 5 deals; second: Kestrelmoor Servicing
 *                 Corp., 288 loans, 15.5%.
 */
MATCH (f:Fund {fundId: $fundId})-[:HOLDS]->(t:Security)
MATCH (t)-[:TRANCHE_OF]->(:Deal)-[:BACKED_BY]->(:Pool)
      ((:Pool)-[c:CONTAINS]->(:Security)-[:TRANCHE_OF]->(:Deal)-[:BACKED_BY]->(:Pool)
        WHERE c.removalDate IS NULL){0,4}
      (pool:Pool)-[ci:CONTAINS]->(l:Loan)-[:SERVICED_BY]->(sv:LegalEntity)
WHERE ci.removalDate IS NULL
MATCH (pool)<-[:BACKED_BY]-(d:Deal)
WITH f, sv, collect(DISTINCT l) AS loans, collect(DISTINCT d.name) AS deals
WITH f, collect({servicer: sv, loans: loans, deals: deals}) AS bySvc
WITH f, bySvc,
     reduce(n = 0, x IN bySvc | n + size(x.loans)) AS totalLoans,
     reduce(b = 0.0, x IN bySvc | b + reduce(s = 0.0, l IN x.loans | s + l.currentBalance)) AS totalBalance
UNWIND bySvc AS x
WITH f, x, totalLoans, totalBalance, reduce(s = 0.0, l IN x.loans | s + l.currentBalance) AS balance
RETURN f.name AS fund, x.servicer.name AS servicer, size(x.loans) AS loans,
       round(100.0 * size(x.loans) / totalLoans, 1) AS loanSharePct,
       round(balance, 2) AS balance, round(100.0 * balance / totalBalance, 1) AS balanceSharePct,
       size(x.deals) AS deals,
       COLLECT { UNWIND x.deals AS n WITH n ORDER BY n RETURN n } AS dealNames
ORDER BY loans DESC, servicer
LIMIT $limit;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database with `SHOW CONSTRAINTS`, not to be created by hand.

CREATE CONSTRAINT dealId_Deal_key IF NOT EXISTS FOR (n:Deal) REQUIRE (n.dealId) IS NODE KEY;
CREATE CONSTRAINT poolId_Pool_key IF NOT EXISTS FOR (n:Pool) REQUIRE (n.poolId) IS NODE KEY;
CREATE CONSTRAINT securityId_Security_key IF NOT EXISTS FOR (n:Security) REQUIRE (n.securityId) IS NODE KEY;
CREATE CONSTRAINT loanId_Loan_key IF NOT EXISTS FOR (n:Loan) REQUIRE (n.loanId) IS NODE KEY;
CREATE CONSTRAINT propertyId_Property_key IF NOT EXISTS FOR (n:Property) REQUIRE (n.propertyId) IS NODE KEY;
CREATE CONSTRAINT entityId_LegalEntity_key IF NOT EXISTS FOR (n:LegalEntity) REQUIRE (n.entityId) IS NODE KEY;
CREATE CONSTRAINT fundId_Fund_key IF NOT EXISTS FOR (n:Fund) REQUIRE (n.fundId) IS NODE KEY;
