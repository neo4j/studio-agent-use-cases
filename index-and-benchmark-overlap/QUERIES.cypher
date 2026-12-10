// # Indices and Benchmarks — Queries

// Runnable Cypher for the reference ontology in `ONTOLOGY.json`, simplest first.

// ## Prerequisites

// - Neo4j 5.23 or later (including Aura and 2025.x releases), Cypher 5. The queries use `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries and the `CALL (x) { … }` variable-scope clause. No APOC or GDS.
// - The reference ontology imported through the Import flow, either from the bundled sample CSVs or from the user's own data mapped onto it. No post-import setup is needed, and no query writes to the database.
// - Dates are `ZONED DATETIME` values at midnight UTC. Date parameters (`$asOf`, `$effectiveDate`) are ISO strings such as `'2026-10-30'`, converted with `datetime()` before comparison.
// - A `CONSTITUENT_OF` relationship is in force on a date `d` when `fromDate <= d` and `toDate` is empty or later than `d`. A blended index reaches securities through its component indices, so its weight in a security is the product of the `weightPct / 100` values along the route, summed over routes.
// - Weights are percentages, 0–100: `CONSTITUENT_OF.weightPct` of the index's value, `HOLDS.weightPct` of the fund's total net assets.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit. A benchmark held as a code on the fund rather than as a relationship to an index still supports overlap with that index, but not look-through into blended benchmarks or rebalance reach.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Index constituents at a date

/*
 * @name           Index constituents at a date
 * @description    Lists the constituents of one index in force on a date,
 *                 largest weight first, with the index's provider, its
 *                 member count and the sum of the weights. For an equity or
 *                 credit index the constituents are securities; for a
 *                 blended index they are its component indices.
 * @params         indexId - Identifier of the index (Index.indexId).
 *                 asOf - Date to read membership at, as an ISO string
 *                     'YYYY-MM-DD'. Use the index's weightingDate to read the
 *                     weights as published.
 *                 limit - Maximum rows to return. Start at 25.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per constituent, up to $limit: index, provider,
 *                 members and totalWeightPct (over every constituent in
 *                 force, not only the rows returned), constituentId,
 *                 constituent, constituentType (the security type, or
 *                 'index' for a component index), issuer, weightPct and
 *                 memberSince.
 * @usage          The starting point for any question about what an index
 *                 holds. totalWeightPct near 100 on the weightingDate shows
 *                 the membership dates and weights are consistent; on other
 *                 dates the weights are those of the weightingDate snapshot
 *                 (or, for a membership that has ended, its last weight), so
 *                 the total drifts from 100. An empty result means the index
 *                 had no constituents in force on the date.
 * @tags           index, constituents, benchmark, weights, point in time
 * @sample         Bundled sample data only: $indexId = 'IDX-001', $asOf =
 *                 '2026-10-30', $limit = 25 returns 25 rows of the Vantrell
 *                 Global Equity Index (260 members, totalWeightPct 100.0),
 *                 led by Bostavia Aerospace Class A Common Stock at 4.6 and
 *                 Nolvundra Industries Ordinary Shares at 4.4.
 */
MATCH (i:Index {indexId: $indexId})-[:PUBLISHED_BY]->(provider:LegalEntity)
WITH i, provider, datetime($asOf) AS d
CALL (i, d) {
  MATCH (x)-[c:CONSTITUENT_OF]->(i)
  WHERE c.fromDate <= d AND (c.toDate IS NULL OR c.toDate > d)
  RETURN count(c) AS members, round(sum(c.weightPct), 4) AS totalWeightPct
}
MATCH (x)-[c:CONSTITUENT_OF]->(i)
WHERE c.fromDate <= d AND (c.toDate IS NULL OR c.toDate > d)
OPTIONAL MATCH (x)-[:ISSUED_BY]->(issuer:LegalEntity)
RETURN i.name AS index, provider.name AS provider, members, totalWeightPct,
       coalesce(x.securityId, x.indexId) AS constituentId, x.name AS constituent,
       CASE WHEN x:Index THEN 'index' ELSE x.securityType END AS constituentType,
       issuer.name AS issuer, c.weightPct AS weightPct, date(c.fromDate) AS memberSince
ORDER BY weightPct DESC, constituentId
LIMIT $limit;

// ## Fund versus benchmark overlap

/*
 * @name           Fund versus benchmark overlap
 * @description    For every actively managed fund, how much of its
 *                 portfolio is its own benchmark: the overlap, the sum over
 *                 securities of the smaller of the fund's weight and the
 *                 benchmark's weight, and active share, 100 minus the
 *                 overlap. A blended benchmark is looked through to the
 *                 securities of its component indices, each weighted by the
 *                 component's share of the blend.
 * @params         minOverlapPct - Lowest overlap to report, 0-100. Start at
 *                     40 (active share of 60% or less, the line the
 *                     closet-indexing literature and supervisors' screens
 *                     use), and raise it toward 80 to keep only funds that
 *                     are close to index replicas.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per fund with a BENCHMARKED_AGAINST relationship
 *                 and overlap at or above $minOverlapPct: fundId, fund,
 *                 manager, benchmark, overlapPct, activeSharePct,
 *                 heldMembers (benchmark constituents the fund holds),
 *                 holdings (all its positions) and indexMembers (benchmark
 *                 constituents in force), highest overlap first.
 * @usage          Benchmark membership is read at each fund's
 *                 reportingDate, so holdings and index weights describe the
 *                 same day only when the index's weightingDate is close to
 *                 it. The walk follows CONSTITUENT_OF up to three
 *                 relationships: a security directly in the benchmark, or
 *                 through up to two levels of blended index. Active share
 *                 counts cash and off-benchmark holdings as departures from
 *                 the benchmark. High overlap is a lead for a product
 *                 governance review of fees against active management, not
 *                 a finding of closet indexing, which also looks at tracking
 *                 error. Funds that track an index are left out: overlap
 *                 near 100 is their purpose.
 * @tags           benchmark, overlap, active share, closet indexing, product governance
 * @sample         Bundled sample data only: $minOverlapPct = 40 returns 4
 *                 rows: Weskando Global Core Equity Fund at 85.0 (active
 *                 share 15.0) and Vornayne Global Quality Equity Fund at
 *                 60.0 against the Vantrell Global Equity Index, then
 *                 Falqique Investment Grade Credit Fund at 45.41 and
 *                 Vornayne Global Credit Fund at 42.13 against the
 *                 Quillmere Global Corporate Bond Index.
 */
MATCH (f:Fund)-[:BENCHMARKED_AGAINST]->(b:Index)
CALL (f, b) {
  MATCH p = (s:Security)-[:CONSTITUENT_OF*1..3]->(b)
  WHERE all(r IN relationships(p) WHERE r.fromDate <= f.reportingDate AND (r.toDate IS NULL OR r.toDate > f.reportingDate))
  WITH s, sum(reduce(w = 100.0, r IN relationships(p) | w * r.weightPct / 100.0)) AS indexWeightPct
  OPTIONAL MATCH (f)-[h:HOLDS]->(s)
  RETURN count(s) AS indexMembers, count(h) AS heldMembers,
         sum(CASE WHEN h IS NULL THEN 0.0 WHEN h.weightPct < indexWeightPct THEN h.weightPct ELSE indexWeightPct END) AS overlap
}
WITH f, b, indexMembers, heldMembers, overlap
WHERE overlap >= $minOverlapPct
MATCH (f)-[:MANAGED_BY]->(m:LegalEntity)
RETURN f.fundId AS fundId, f.name AS fund, m.name AS manager, b.name AS benchmark,
       round(overlap, 2) AS overlapPct, round(100 - overlap, 2) AS activeSharePct,
       heldMembers, COUNT { (f)-[:HOLDS]->() } AS holdings, indexMembers
ORDER BY overlapPct DESC, fundId;

// ## Overlap between funds

/*
 * @name           Overlap between funds
 * @description    Starting from one fund, finds the other funds that hold
 *                 mostly the same securities although neither one's index
 *                 contains the other's: the shared weight is the sum over
 *                 common holdings of the smaller of the two weights. Funds
 *                 whose tracked or benchmark index is the anchor's own, a
 *                 blended index containing it, or a component of it are left
 *                 out, because overlap with them is expected.
 * @params         fundId - Identifier of the anchor fund (Fund.fundId).
 *                 minSharedPct - Lowest shared weight to report, 0-100.
 *                     Start at 50, more than half of each portfolio in the
 *                     same positions; there is no market convention, so
 *                     lower it to see the next tier.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per other fund at or above $minSharedPct: fund,
 *                 manager and reference (the anchor's tracked or benchmark
 *                 index), otherFundId, otherFund, otherManager,
 *                 otherReference, sharedPct, sharedNames (securities held by
 *                 both) and sameManager, highest shared weight first.
 * @usage          Use for diversification across a fund range or a client's
 *                 portfolio: two funds with different benchmarks and
 *                 different managers that share most of their weight
 *                 duplicate each other's risk. Holdings are compared as of
 *                 each fund's reportingDate; check the two dates match. The
 *                 containment test reads CONSTITUENT_OF between indices up
 *                 to two relationships, in force on the anchor's
 *                 reportingDate. A fund with neither TRACKS nor
 *                 BENCHMARKED_AGAINST is compared with every other fund.
 * @tags           fund overlap, diversification, portfolio construction, holdings
 * @sample         Bundled sample data only: $fundId = 'FND-009', $minSharedPct
 *                 = 50 returns 1 row: Delvith European Opportunities Fund
 *                 (FND-015, Delvith Kapitalverwaltung AG, benchmark Vantrell
 *                 Europe Equity Index) shares 69.57 with Delveda Global
 *                 Leaders Equity Fund across 40 securities.
 */
MATCH (a:Fund {fundId: $fundId})-[:MANAGED_BY]->(am:LegalEntity)
WITH a, am,
     COLLECT { MATCH p = (a)-[:TRACKS|BENCHMARKED_AGAINST]->(:Index)-[:CONSTITUENT_OF*0..2]->(x:Index)
               WHERE all(r IN relationships(p)[1..] WHERE r.fromDate <= a.reportingDate AND (r.toDate IS NULL OR r.toDate > a.reportingDate))
               RETURN x }
   + COLLECT { MATCH p = (a)-[:TRACKS|BENCHMARKED_AGAINST]->(:Index)<-[:CONSTITUENT_OF*0..2]-(x:Index)
               WHERE all(r IN relationships(p)[1..] WHERE r.fromDate <= a.reportingDate AND (r.toDate IS NULL OR r.toDate > a.reportingDate))
               RETURN x } AS relatedIndices
MATCH (a)-[ha:HOLDS]->(s:Security)<-[hb:HOLDS]-(b:Fund)
WHERE b <> a AND NOT EXISTS { MATCH (b)-[:TRACKS|BENCHMARKED_AGAINST]->(x:Index) WHERE x IN relatedIndices }
WITH a, am, b, count(s) AS sharedNames,
     sum(CASE WHEN ha.weightPct < hb.weightPct THEN ha.weightPct ELSE hb.weightPct END) AS shared
WHERE shared >= $minSharedPct
MATCH (b)-[:MANAGED_BY]->(bm:LegalEntity)
OPTIONAL MATCH (a)-[:TRACKS|BENCHMARKED_AGAINST]->(ar:Index)
OPTIONAL MATCH (b)-[:TRACKS|BENCHMARKED_AGAINST]->(br:Index)
RETURN a.name AS fund, am.name AS manager, ar.name AS reference,
       b.fundId AS otherFundId, b.name AS otherFund, bm.name AS otherManager, br.name AS otherReference,
       round(shared, 2) AS sharedPct, sharedNames, am = bm AS sameManager
ORDER BY sharedPct DESC, otherFundId;

// ## Crowded off-benchmark positions

/*
 * @name           Crowded off-benchmark positions
 * @description    Securities that are a constituent of no index on a date
 *                 but are held by many funds: crowded positions that no
 *                 benchmark explains, where many funds would sell into the
 *                 same thin market at once.
 * @params         asOf - Date to read index membership at, as an ISO string
 *                     'YYYY-MM-DD'. Use the funds' reportingDate.
 *                 minFunds - Fewest holding funds to report. Integer. Start
 *                     at a fifth of the funds in scope, rounded up, and
 *                     lower it to see the next tier.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per security outside every index held by at least
 *                 $minFunds funds: securityId, security, type, issuer,
 *                 holders, avgWeightPct and maxWeightPct (of the holding
 *                 funds' net assets) and fundIds, most holders first.
 * @usage          "Outside every index" means outside every index in the
 *                 database, so the answer depends on which indices are
 *                 loaded: a security in a small-cap or regional index the
 *                 user has not loaded shows up here. Membership that ended
 *                 before $asOf, or starts after it, does not count, so a
 *                 security announced as an addition still appears until its
 *                 effective date. Pair with liquidity data before drawing
 *                 conclusions; holder counts alone do not measure crowding
 *                 risk.
 * @tags           crowding, off-benchmark, holdings, liquidity, risk
 * @sample         Bundled sample data only: $asOf = '2026-10-30', $minFunds
 *                 = 6 returns 2 rows: Haskoro Robotics Common Stock
 *                 (SEC-00024) held by 9 funds and Brelayne Instruments
 *                 Common Stock (SEC-00072) held by 8.
 */
WITH datetime($asOf) AS d
MATCH (f:Fund)-[h:HOLDS]->(s:Security)
WHERE NOT EXISTS {
  MATCH (s)-[c:CONSTITUENT_OF]->(:Index)
  WHERE c.fromDate <= d AND (c.toDate IS NULL OR c.toDate > d)
}
WITH s, f, h ORDER BY f.fundId
WITH s, count(f) AS holders, avg(h.weightPct) AS avgWeight, max(h.weightPct) AS maxWeightPct, collect(f.fundId) AS fundIds
WHERE holders >= $minFunds
MATCH (s)-[:ISSUED_BY]->(issuer:LegalEntity)
RETURN s.securityId AS securityId, s.name AS security, s.securityType AS type, issuer.name AS issuer,
       holders, round(avgWeight, 4) AS avgWeightPct, maxWeightPct, fundIds
ORDER BY holders DESC, securityId;

// ## Issuer-group concentration inside an index

/*
 * @name           Issuer-group concentration inside an index
 * @description    Combines an index's weight in every security of one
 *                 corporate group, across share classes, subsidiaries'
 *                 shares and, for a blended index, the bonds its credit
 *                 component holds, and reports the groups above a cap.
 *                 Each line is returned with its route: from the group's
 *                 ultimate parent down DIRECTLY_CONSOLIDATED_BY to the
 *                 issuer, to the security, and through CONSTITUENT_OF to
 *                 the index.
 * @params         indexId - Identifier of the index (Index.indexId).
 *                 asOf - Date to read membership at, as an ISO string
 *                     'YYYY-MM-DD'. Use the index's weightingDate.
 *                 capPct - Group weight to exceed, 0-100. Start at 10, the
 *                     single-issuer limit of UCITS diversification rules and
 *                     of many capped index methodologies; use the cap in the
 *                     index's own rules where there is one.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per security line of each group above $capPct:
 *                 index, issuerGroup (the ultimate parent), groupWeightPct,
 *                 groupLines, securityId, security, weightPct (the line's
 *                 weight in the index, looked through any blend),
 *                 issuerChain (issuer up to the ultimate parent) and p, the
 *                 route itself, for display. Heaviest group first.
 * @usage          For index and ETF teams checking capping rules, and for
 *                 risk teams asking how much of a benchmark one group really
 *                 is. The walk climbs DIRECTLY_CONSOLIDATED_BY at most four
 *                 levels above the issuer; a group deeper than that is split
 *                 at the fourth level, and shows up as a separate, smaller
 *                 group headed by a holding subsidiary — raise the bound if
 *                 an issuerGroup is itself a subsidiary. CONSTITUENT_OF is
 *                 followed up to three relationships: directly, or through
 *                 up to two levels of blended index. A security reached
 *                 through two components of a blend appears once per route.
 *                 Fund-level issuer-group exposure is a different question,
 *                 answered by the Securities: Reference Data and
 *                 Look-through Exposure package.
 * @tags           concentration, issuer group, capping, share classes, index, path
 * @sample         Bundled sample data only: $indexId = 'IDX-001', $asOf =
 *                 '2026-10-30', $capPct = 10 returns 3 rows, all Bostavia
 *                 Aerospace Inc. at 10.6: Class A shares 4.6, Class B shares
 *                 3.1, and Bostavia Networks Common Stock 2.9, issued two
 *                 levels down through Bostavia Holdings B.V.
 */
MATCH (i:Index {indexId: $indexId})
WITH i, datetime($asOf) AS d
MATCH p = (g:LegalEntity)<-[:DIRECTLY_CONSOLIDATED_BY*0..4]-(:LegalEntity)<-[:ISSUED_BY]-(s:Security)-[:CONSTITUENT_OF*1..3]->(i)
WITH i, d, g, s, p,
     [r IN relationships(p) WHERE type(r) = 'CONSTITUENT_OF'] AS membership,
     size([r IN relationships(p) WHERE type(r) = 'DIRECTLY_CONSOLIDATED_BY']) AS levels
WHERE all(r IN membership WHERE r.fromDate <= d AND (r.toDate IS NULL OR r.toDate > d))
  AND (levels = 4 OR NOT EXISTS { (g)-[:DIRECTLY_CONSOLIDATED_BY]->() })
WITH i, g, s, p, reduce(w = 100.0, r IN membership | w * r.weightPct / 100.0) AS lineWeight
WITH i, g, sum(lineWeight) AS groupWeight, collect([s, lineWeight, p]) AS lines
WHERE groupWeight > $capPct
UNWIND lines AS line
WITH i, g, groupWeight, size(lines) AS groupLines, line[0] AS s, line[1] AS lineWeight, line[2] AS p
RETURN i.name AS index, g.name AS issuerGroup, round(groupWeight, 4) AS groupWeightPct, groupLines,
       s.securityId AS securityId, s.name AS security, round(lineWeight, 4) AS weightPct,
       reverse([n IN nodes(p) WHERE n:LegalEntity | n.name]) AS issuerChain, p
ORDER BY groupWeightPct DESC, issuerGroup, weightPct DESC, securityId;

// ## Rebalance impact

/*
 * @name           Rebalance impact
 * @description    For one index rebalance, the additions and deletions
 *                 effective on a date, and every fund the change reaches:
 *                 funds that track or are benchmarked against the index
 *                 itself, and funds whose reference is a blended index that
 *                 holds it as a component on that date. Each fund comes with
 *                 its route to the index, the index's share of its
 *                 reference, and which added and deleted securities it
 *                 already holds.
 * @params         indexId - Identifier of the rebalanced index
 *                     (Index.indexId).
 *                 effectiveDate - Effective date of the rebalance, as an ISO
 *                     string 'YYYY-MM-DD': the fromDate of the additions and
 *                     the toDate of the deletions.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per affected fund: fundId, fund, link (TRACKS or
 *                 BENCHMARKED_AGAINST), reference (the index the fund
 *                 follows), indexShareOfReferencePct (100 when it is the
 *                 rebalanced index itself), additions and deletions (counts
 *                 in the rebalance), additionsHeld and deletionsHeld
 *                 (securityIds the fund holds now), deletionWeightHeldPct
 *                 (its weight in the deleted securities),
 *                 additionWeightInReferencePct (the additions' pro-forma
 *                 weight in the fund's reference) and p, the route from the
 *                 index to the fund, for display.
 * @usage          For index, ETF and portfolio teams before an effective
 *                 date: a tracking fund must trade every change in
 *                 proportion to the index's share of its reference; an
 *                 active fund decides whether its holdings of deleted names
 *                 become off-benchmark bets. The route reads CONSTITUENT_OF
 *                 between indices up to two relationships, in force on
 *                 $effectiveDate, so a blend that dropped the index as a
 *                 component before that date does not carry the change. An
 *                 empty result means no membership starts or ends on the
 *                 date. Holdings are each fund's latest reported snapshot,
 *                 not a forecast of its position on the date.
 * @tags           rebalance, index changes, additions, deletions, tracking, path
 * @sample         Bundled sample data only: $indexId = 'IDX-001',
 *                 $effectiveDate = '2026-12-21' returns 15 rows for 4
 *                 additions and 3 deletions: 11 funds tracking or
 *                 benchmarked against the Vantrell Global Equity Index and
 *                 4 against the Vantrell Global Balanced 60/40 Index (60%);
 *                 Weskando Global Core Equity Fund holds all 3 deletions.
 */
MATCH (i:Index {indexId: $indexId})
WITH i, datetime($effectiveDate) AS d
CALL (i, d) {
  MATCH (s:Security)-[c:CONSTITUENT_OF]->(i)
  WHERE c.fromDate = d OR c.toDate = d
  WITH s, c, d ORDER BY s.securityId
  RETURN collect(CASE WHEN c.fromDate = d THEN s END) AS additions,
         collect(CASE WHEN c.toDate = d THEN s END) AS deletions,
         sum(CASE WHEN c.fromDate = d THEN c.weightPct ELSE 0.0 END) AS additionWeight
}
WITH i, d, additions, deletions, additionWeight
WHERE size(additions) + size(deletions) > 0
MATCH p = (i)-[:CONSTITUENT_OF*0..2]->(ref:Index)<-[:TRACKS|BENCHMARKED_AGAINST]-(f:Fund)
WITH d, additions, deletions, additionWeight, f, ref, p,
     [r IN relationships(p) WHERE type(r) = 'CONSTITUENT_OF'] AS route
WHERE all(r IN route WHERE r.fromDate <= d AND (r.toDate IS NULL OR r.toDate > d))
WITH f, ref, p, additions, deletions, additionWeight,
     reduce(w = 100.0, r IN route | w * r.weightPct / 100.0) AS share,
     type(last(relationships(p))) AS link
RETURN f.fundId AS fundId, f.name AS fund, link, ref.name AS reference,
       round(share, 2) AS indexShareOfReferencePct,
       size(additions) AS additions, size(deletions) AS deletions,
       [s IN additions WHERE EXISTS { (f)-[:HOLDS]->(s) } | s.securityId] AS additionsHeld,
       [s IN deletions WHERE EXISTS { (f)-[:HOLDS]->(s) } | s.securityId] AS deletionsHeld,
       round(reduce(t = 0.0, w IN [(f)-[h:HOLDS]->(x) WHERE x IN deletions | h.weightPct] | t + w), 4) AS deletionWeightHeldPct,
       round(additionWeight * share / 100.0, 4) AS additionWeightInReferencePct,
       p
ORDER BY indexShareOfReferencePct DESC, deletionWeightHeldPct DESC, fundId;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database with `SHOW CONSTRAINTS`, not to be created by hand.

CREATE CONSTRAINT entityId_LegalEntity_key IF NOT EXISTS FOR (n:LegalEntity) REQUIRE (n.entityId) IS NODE KEY;
CREATE CONSTRAINT indexId_Index_key IF NOT EXISTS FOR (n:Index) REQUIRE (n.indexId) IS NODE KEY;
CREATE CONSTRAINT securityId_Security_key IF NOT EXISTS FOR (n:Security) REQUIRE (n.securityId) IS NODE KEY;
CREATE CONSTRAINT fundId_Fund_key IF NOT EXISTS FOR (n:Fund) REQUIRE (n.fundId) IS NODE KEY;
