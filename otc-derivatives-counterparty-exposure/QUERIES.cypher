// # OTC Derivatives: Counterparty Exposure and Documentation — Query Guidance

// Cypher for the `otc-derivatives-counterparty-exposure` use case. Every query references only labels, relationship types, and properties defined in the reference ontology (`ONTOLOGY.json`). No query writes to the database.

// ## Prerequisites

// - Neo4j 5.x and Cypher 5, at a release that supports `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries and the scoped `CALL (x) { … }` subquery (5.23 or later; Aura is current). No APOC or Graph Data Science required.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the bundled `sample-data/` CSVs, or the user's own data mapped onto the reference ontology.
// - **Current exposure** in these queries is replacement cost from mark-to-market values, not a regulatory exposure measure: for each netting set, the larger of zero and the sum of its trades' `mtmValue`, summed over the netting sets. A **netting set** is one master agreement's trades with one counterparty when `isNettingEnforceable` is true; otherwise each trade is a netting set of its own. Trades with no `GOVERNED_BY` agreement are each their own netting set. Collateral held is not deducted.
// - Exposure counts bilateral trades only (`isCleared = false`). A trade flagged as cleared drops out of bilateral exposure whatever it faces, which is why Clearing status mismatches matters.
// - `mtmValue`, `creditLimit` and `thresholdAmount` are in one reporting currency (US dollars in the reference ontology); `notional` is in each trade's own currency. Mark-to-market values are a snapshot as of `valuationDate`, and every trade in one load is expected to share that date.
// - A central counterparty is a `LegalEntity` whose `entityType` is `central counterparty clearing house`. Roles (counterparty, booking entity, reference entity, covered affiliate) are relationships, not labels.
// - `creditLimit` on an entity covers the exposure to that entity and to every entity it consolidates. Corporate groups are walked through `DIRECTLY_CONSOLIDATED_BY`, bounded at six levels; each entity reports at most one direct parent, so a walk cannot loop. Raise the bound if the user's groups are deeper.
// - Dates are ZONED DATETIME at midnight UTC; only the calendar date carries meaning. Wrap a value in `date()` to display it.
// - No `SETUP.md` statements are needed, and no query creates a label, relationship type, or property.
// - Queries run from single-trade and single-counterparty lookups, through portfolio checks on clearing, documentation, collateral and limits, to group-level exposure and wrong-way risk walks through corporate groups.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Trade overview

/*
 * @name           Trade overview
 * @description    Gathers what the reference ontology holds about one trade
 *                 into a single row: product, direction, notional, dates,
 *                 mark-to-market value, clearing flag, counterparty and
 *                 booking entity, the master agreement and its credit
 *                 support, the reference entity of a credit default swap,
 *                 and the swap legs.
 * @params         tradeId - Trade.tradeId of the trade to describe.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: trade fields, counterparty with its entityType,
 *                 bookingEntity, masterAgreement and nettingEnforceable
 *                 (null when the trade has no agreement), creditSupport as
 *                 a list of margin types, referenceEntity (null except on
 *                 a single name credit default swap), and legs as maps of
 *                 legId, payReceive, legType, fixedRate, notional and
 *                 currency. No row when the tradeId does not exist.
 * @usage          The starting point for any question about one trade. To
 *                 find a trade by its reporting identifier, match on
 *                 Trade.uti instead of tradeId.
 * @tags           trade, lookup, overview, swap leg
 * @sample         Bundled sample data only: $tradeId = 'T-00021' returns 1
 *                 row: a GBP 50,000,000 interest rate swap with Ostrevan
 *                 Bank plc booked by Brenmoor Bank plc under MA-001
 *                 (variation and initial margin), with a fixed and a
 *                 floating leg.
 */
MATCH (t:Trade {tradeId: $tradeId})
OPTIONAL MATCH (t)-[:WITH_COUNTERPARTY]->(cp:LegalEntity)
OPTIONAL MATCH (t)-[:BOOKED_BY]->(us:LegalEntity)
OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
OPTIONAL MATCH (t)-[:REFERENCES_ENTITY]->(ref:LegalEntity)
RETURN t.tradeId AS tradeId, t.uti AS uti, t.productType AS productType, t.assetClass AS assetClass,
       t.buySell AS buySell, t.notional AS notional, t.notionalCurrency AS notionalCurrency,
       date(t.tradeDate) AS tradeDate, date(t.maturityDate) AS maturityDate,
       t.mtmValue AS mtmValue, date(t.valuationDate) AS valuationDate, t.isCleared AS isCleared,
       cp.name AS counterparty, cp.entityType AS counterpartyType, us.name AS bookingEntity,
       ma.agreementId AS masterAgreement, ma.isNettingEnforceable AS nettingEnforceable,
       COLLECT { MATCH (t)-[:GOVERNED_BY]->(:MasterAgreement)-[:SUPPORTED_BY]->(c:CreditSupportAgreement)
                 RETURN c.marginType } AS creditSupport,
       ref.name AS referenceEntity,
       COLLECT { MATCH (t)-[:HAS_LEG]->(l:SwapLeg)
                 RETURN {legId: l.legId, payReceive: l.payReceive, legType: l.legType, fixedRate: l.fixedRate,
                         notional: l.notional, currency: l.currency} } AS legs;

// ## Counterparty exposure by netting set

/*
 * @name           Counterparty exposure by netting set
 * @description    Breaks one counterparty's current exposure down by
 *                 netting set: each master agreement with enforceable
 *                 netting, and each trade that is netted alone because its
 *                 agreement's netting is not enforceable or it has no
 *                 agreement. Shows the collateral agreements behind each
 *                 set and the entity's credit limit.
 * @params         entityId - LegalEntity.entityId of the counterparty.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per netting set, largest exposure first:
 *                 counterparty, creditLimit, nettingSet (the agreementId,
 *                 or the tradeId of a trade netted alone), masterAgreement
 *                 (null for trades with no agreement), nettingEnforceable,
 *                 creditSupport, bookedBy, trades, netMtm, and exposure
 *                 (net value floored at zero). No rows when the entity has
 *                 no bilateral trades.
 * @usage          Use when a counterparty's exposure looks wrong or before
 *                 an increase in its limit. Total exposure is the sum of
 *                 the exposure column; creditLimit also covers the
 *                 entities it consolidates, so compare it with Group
 *                 exposure for a counterparty, not with this total alone.
 * @tags           counterparty, exposure, netting set, collateral
 * @sample         Bundled sample data only: $entityId = 'LE-034'
 *                 (Kestrelmont Bank AG) returns 3 rows: MA-009 with
 *                 exposure 18,000,000, MA-010 with 12,000,000, and trade
 *                 T-00008 with no agreement at 1,200,000.
 */
MATCH (cp:LegalEntity {entityId: $entityId})<-[:WITH_COUNTERPARTY]-(t:Trade)
WHERE t.isCleared = false
OPTIONAL MATCH (t)-[:BOOKED_BY]->(us:LegalEntity)
OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
WITH cp, ma, t, us,
     CASE WHEN ma.isNettingEnforceable THEN ma.agreementId ELSE t.tradeId END AS nettingSet
WITH cp, nettingSet, ma, collect(DISTINCT us.name) AS bookedBy, count(t) AS trades, sum(t.mtmValue) AS netMtm
RETURN cp.name AS counterparty, cp.creditLimit AS creditLimit, nettingSet,
       ma.agreementId AS masterAgreement, ma.isNettingEnforceable AS nettingEnforceable,
       COLLECT { MATCH (ma)-[:SUPPORTED_BY]->(c:CreditSupportAgreement) RETURN c.marginType } AS creditSupport,
       bookedBy, trades, round(netMtm, 2) AS netMtm,
       round(CASE WHEN netMtm > 0 THEN netMtm ELSE 0.0 END, 2) AS exposure
ORDER BY exposure DESC, nettingSet;

// ## Clearing status mismatches

/*
 * @name           Clearing status mismatches
 * @description    Finds trades whose clearing flag disagrees with what
 *                 they face: flagged as cleared but facing a counterparty
 *                 that is not a central counterparty clearing house, or
 *                 flagged as bilateral but facing one. Shows which entity
 *                 generated each trade's UTI, from the LEI that prefixes
 *                 it, since a cleared trade's UTI usually comes from the
 *                 clearing house.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology. Relies on
 *                 LegalEntity.entityType to recognise clearing houses.
 * @returns        One row per mismatched trade, largest absolute
 *                 mark-to-market value first: tradeId, uti, productType,
 *                 isCleared, counterparty, counterpartyType, issue,
 *                 bookingEntity, masterAgreement, utiGeneratedBy (null
 *                 when no entity in the graph has that LEI), and mtmValue.
 * @usage          A trade flagged as cleared but still facing a dealer has
 *                 usually failed clearing or been booked wrongly; it drops
 *                 out of bilateral exposure although the dealer is still
 *                 the counterparty. Fix the flag or the counterparty in the
 *                 source system, then rerun the exposure queries.
 * @tags           clearing, data quality, trade reporting, CCP
 * @sample         Bundled sample data only: returns 5 rows, all flagged
 *                 as cleared but facing dealers: T-00012, T-00013
 *                 (Ostrevan Bank plc), T-00014 (Wyndrake Capital Markets
 *                 LLC), T-00015 (Tsukihara Securities Europe Ltd) and
 *                 T-00016 (Valdane Markets SA), each with a UTI generated
 *                 by a Brenmoor booking entity.
 */
MATCH (t:Trade)-[:WITH_COUNTERPARTY]->(cp:LegalEntity)
WITH t, cp, coalesce(cp.entityType = 'central counterparty clearing house', false) AS facesClearingHouse
WHERE t.isCleared <> facesClearingHouse
OPTIONAL MATCH (t)-[:BOOKED_BY]->(us:LegalEntity)
OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
OPTIONAL MATCH (gen:LegalEntity)
  WHERE gen.lei = left(t.uti, 20)
RETURN t.tradeId AS tradeId, t.uti AS uti, t.productType AS productType, t.isCleared AS isCleared,
       cp.name AS counterparty, cp.entityType AS counterpartyType,
       CASE WHEN t.isCleared THEN 'flagged cleared, counterparty is not a clearing house'
            ELSE 'flagged bilateral, counterparty is a clearing house' END AS issue,
       us.name AS bookingEntity, ma.agreementId AS masterAgreement, gen.name AS utiGeneratedBy,
       t.mtmValue AS mtmValue
ORDER BY abs(t.mtmValue) DESC;

// ## Undocumented trades

/*
 * @name           Undocumented trades
 * @description    Finds trades with a counterparty other than a clearing
 *                 house that no master agreement documents for both sides:
 *                 no agreement at all, an agreement the booking entity did
 *                 not sign, or an agreement the counterparty neither signed
 *                 nor is covered by as an affiliate.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per undocumented trade, grouped by issue: issue
 *                 ('no master agreement', 'booking entity not a party', or
 *                 'counterparty not a party or covered affiliate'),
 *                 tradeId, productType, isCleared, counterparty,
 *                 bookingEntity, masterAgreement, agreementParties,
 *                 coveredAffiliates, notional, notionalCurrency and
 *                 mtmValue.
 * @usage          Each row is a trade the documentation team must paper or
 *                 re-book: sign an agreement, add the entity as a covered
 *                 affiliate, or move the trade to the booking entity that
 *                 signed. Agreements in a counterparty's group shows
 *                 which agreement could be extended. A trade flagged as
 *                 cleared is checked too when it faces a dealer.
 * @tags           documentation, master agreement, covered affiliate, operations
 * @sample         Bundled sample data only: returns 7 rows: 4 with no
 *                 master agreement (T-00005 to T-00008), 1 where the
 *                 booking entity is not a party (T-00011), and 2 where
 *                 Pellmar subsidiaries trade under Pellmar Group plc's
 *                 MA-044 without being covered (T-00009, T-00010).
 */
MATCH (t:Trade)-[:WITH_COUNTERPARTY]->(cp:LegalEntity)
WHERE coalesce(cp.entityType, '') <> 'central counterparty clearing house'
MATCH (t)-[:BOOKED_BY]->(us:LegalEntity)
OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
WITH t, cp, us, ma,
     CASE
       WHEN ma IS NULL THEN 'no master agreement'
       WHEN NOT EXISTS { (ma)-[:HAS_PARTY]->(us) } THEN 'booking entity not a party'
       WHEN NOT EXISTS { (ma)-[:HAS_PARTY|COVERS]->(cp) } THEN 'counterparty not a party or covered affiliate'
     END AS issue
WHERE issue IS NOT NULL
RETURN issue, t.tradeId AS tradeId, t.productType AS productType, t.isCleared AS isCleared,
       cp.name AS counterparty, us.name AS bookingEntity, ma.agreementId AS masterAgreement,
       COLLECT { MATCH (ma)-[:HAS_PARTY]->(p:LegalEntity) RETURN p.name } AS agreementParties,
       COLLECT { MATCH (ma)-[:COVERS]->(a:LegalEntity) RETURN a.name } AS coveredAffiliates,
       t.notional AS notional, t.notionalCurrency AS notionalCurrency, t.mtmValue AS mtmValue
ORDER BY issue, tradeId;

// ## Uncollateralised agreements

/*
 * @name           Uncollateralised agreements
 * @description    Lists master agreements with no credit support agreement
 *                 whose current exposure, after netting where it is
 *                 enforceable, reaches a threshold. Shows the exposure
 *                 before netting alongside, so the effect of a netting
 *                 opinion is visible.
 * @params         minExposure - Smallest exposure, in the reporting
 *                 currency, worth reporting for an agreement with no
 *                 collateral. Start at the level above which your credit
 *                 policy requires a CSA; without one, start at 20000000
 *                 and lower it until the list holds the agreements you
 *                 would act on.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per agreement at or above minExposure, largest
 *                 first: masterAgreement, nettingEnforceable, parties,
 *                 counterparties (signing party and covered affiliates
 *                 with trades), trades, exposure, and grossPositiveMtm
 *                 (the sum of positive trade values, the exposure with no
 *                 netting at all).
 * @usage          Candidates for a new CSA or for reducing exposure. Where
 *                 grossPositiveMtm is far above exposure, the netting
 *                 opinion is doing the work; where they are equal on an
 *                 agreement with several trades, netting is not
 *                 enforceable.
 * @tags           collateral, CSA, exposure, netting, master agreement
 * @sample         Bundled sample data only: $minExposure = 20000000
 *                 returns 3 rows: MA-045 (Aldmoor Energy plc and two
 *                 covered affiliates) at 41,000,000, MA-047 (Sorrenby
 *                 Motor Credit Inc.) at 28,000,000, and MA-058 (Montclare
 *                 Hotels Inc., netting not enforceable) at 26,000,000.
 */
MATCH (ma:MasterAgreement)
WHERE NOT EXISTS { (ma)-[:SUPPORTED_BY]->(:CreditSupportAgreement) }
MATCH (t:Trade)-[:GOVERNED_BY]->(ma)
WHERE t.isCleared = false
MATCH (t)-[:WITH_COUNTERPARTY]->(cp:LegalEntity)
WITH ma, cp, CASE WHEN ma.isNettingEnforceable THEN '' ELSE t.tradeId END AS nettingSet,
     sum(t.mtmValue) AS netMtm, count(t) AS trades,
     sum(CASE WHEN t.mtmValue > 0 THEN t.mtmValue ELSE 0.0 END) AS grossPositive
WITH ma, sum(CASE WHEN netMtm > 0 THEN netMtm ELSE 0.0 END) AS exposure, sum(trades) AS trades,
     sum(grossPositive) AS grossPositive, collect(DISTINCT cp.name) AS counterparties
WHERE exposure >= $minExposure
RETURN ma.agreementId AS masterAgreement, ma.isNettingEnforceable AS nettingEnforceable,
       COLLECT { MATCH (ma)-[:HAS_PARTY]->(p:LegalEntity) RETURN p.name } AS parties,
       counterparties, trades, round(exposure, 2) AS exposure, round(grossPositive, 2) AS grossPositiveMtm
ORDER BY exposure DESC;

// ## Credit limit breaches

/*
 * @name           Credit limit breaches
 * @description    Compares every credit limit with the current exposure it
 *                 covers: the entity's own bilateral trades plus those of
 *                 every entity it consolidates, walking down
 *                 DIRECTLY_CONSOLIDATED_BY. Returns the limits used at or
 *                 above a utilisation threshold, whether set on a single
 *                 entity or on a group's top parent.
 * @params         minUtilisation - Exposure divided by limit at which to
 *                 report. Start at 1.0 (at or over the limit), then lower
 *                 to 0.9 to see limits close to being used up.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per limit at or above minUtilisation, highest
 *                 first: entityId, name, isTopParent (it reports no
 *                 parent), creditLimit, exposure, utilisation, and
 *                 tradingEntities (how many entities with bilateral trades
 *                 the limit covers).
 * @usage          A limit set on a top parent with several trading
 *                 entities can be breached while every subsidiary stays
 *                 inside its own limit; use Group exposure for a
 *                 counterparty on any member to see the breakdown and the
 *                 routes. Corporate groups are walked six levels down.
 * @tags           credit limit, exposure, group, utilisation
 * @sample         Bundled sample data only: $minUtilisation = 1.0 returns
 *                 2 rows: Corvane Holdings plc (130,000,000 against a
 *                 group limit of 120,000,000 across 6 trading entities)
 *                 and Kestrelmont International plc (52,000,000 against
 *                 50,000,000).
 */
MATCH (e:LegalEntity)
WHERE e.creditLimit IS NOT NULL
MATCH (m:LegalEntity)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(e)
WHERE EXISTS { (t:Trade)-[:WITH_COUNTERPARTY]->(m) WHERE t.isCleared = false }
CALL (m) {
  MATCH (t:Trade)-[:WITH_COUNTERPARTY]->(m)
  WHERE t.isCleared = false
  OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
  WITH CASE WHEN ma.isNettingEnforceable THEN ma.agreementId ELSE t.tradeId END AS nettingSet,
       sum(t.mtmValue) AS netMtm
  RETURN sum(CASE WHEN netMtm > 0 THEN netMtm ELSE 0.0 END) AS exposure
}
WITH e, sum(exposure) AS exposure, count(m) AS tradingEntities
WITH e, exposure, tradingEntities, exposure / e.creditLimit AS utilisation
WHERE utilisation >= $minUtilisation
RETURN e.entityId AS entityId, e.name AS name,
       NOT EXISTS { (e)-[:DIRECTLY_CONSOLIDATED_BY]->(:LegalEntity) } AS isTopParent,
       e.creditLimit AS creditLimit, round(exposure, 2) AS exposure, round(utilisation, 3) AS utilisation,
       tradingEntities
ORDER BY utilisation DESC;

// ## Group exposure for a counterparty

/*
 * @name           Group exposure for a counterparty
 * @description    Walks up DIRECTLY_CONSOLIDATED_BY from one counterparty
 *                 to the top parent of its corporate group, then back down
 *                 to every group member with bilateral trades, and sets
 *                 each member's current exposure and limit beside the
 *                 group's total and the top parent's limit. Each row
 *                 carries the route from the member up to the top parent.
 * @params         entityId - LegalEntity.entityId of any entity in the
 *                 group, such as the counterparty on a proposed trade.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per group member with bilateral trades, largest
 *                 exposure first: topParent, groupLimit, groupExposure,
 *                 groupUtilisation, member, levelsBelowTop, memberLimit,
 *                 memberExposure, chain (entity names from the member up
 *                 to the top parent), and p, the route as a path. No rows
 *                 when no entity in the group has bilateral trades.
 * @usage          The question before a new trade or a limit increase:
 *                 how much the whole group owes, not just the entity in
 *                 front of you. Membership comes from reported parents
 *                 only, so a similarly named company with no reported link
 *                 is not counted; where reported parents are missing or
 *                 stale, the Business Entities: Ownership and Control
 *                 package's ownership queries show the group by ownership.
 *                 Walks six levels each way.
 * @tags           group, exposure, credit limit, hierarchy, graph
 * @pattern        (member)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(top)
 * @sample         Bundled sample data only: $entityId = 'LE-015' (Corvane
 *                 Energy Trading LLC) returns 6 rows under Corvane
 *                 Holdings plc, with group exposure 130,000,000 against a
 *                 group limit of 120,000,000 while each member stays
 *                 inside its own limit; Corvane Energy Trading LLC is 3
 *                 levels below the top. Corvane Holdings Ltd, a separate
 *                 entity with no reported link, is not among them.
 */
MATCH (e:LegalEntity {entityId: $entityId})-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(top:LegalEntity)
WHERE NOT EXISTS { (top)-[:DIRECTLY_CONSOLIDATED_BY]->(:LegalEntity) }
MATCH p = (m:LegalEntity)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(top)
WHERE EXISTS { (t:Trade)-[:WITH_COUNTERPARTY]->(m) WHERE t.isCleared = false }
CALL (m) {
  MATCH (t:Trade)-[:WITH_COUNTERPARTY]->(m)
  WHERE t.isCleared = false
  OPTIONAL MATCH (t)-[:GOVERNED_BY]->(ma:MasterAgreement)
  WITH CASE WHEN ma.isNettingEnforceable THEN ma.agreementId ELSE t.tradeId END AS nettingSet,
       sum(t.mtmValue) AS netMtm
  RETURN sum(CASE WHEN netMtm > 0 THEN netMtm ELSE 0.0 END) AS exposure
}
WITH top, collect({member: m, exposure: exposure, route: p}) AS members
WITH top, members, reduce(s = 0.0, x IN members | s + x.exposure) AS groupExposure
UNWIND members AS x
WITH top, groupExposure, x.member AS m, x.exposure AS exposure, x.route AS p
RETURN top.name AS topParent, top.creditLimit AS groupLimit, round(groupExposure, 2) AS groupExposure,
       round(groupExposure / top.creditLimit, 3) AS groupUtilisation,
       m.name AS member, length(p) AS levelsBelowTop, m.creditLimit AS memberLimit,
       round(exposure, 2) AS memberExposure, [n IN nodes(p) | n.name] AS chain, p
ORDER BY memberExposure DESC;

// ## Agreements in a counterparty's group

/*
 * @name           Agreements in a counterparty's group
 * @description    Finds the master agreements signed by one entity or by
 *                 any parent above it in its corporate group, walking up
 *                 DIRECTLY_CONSOLIDATED_BY, and says for each whether it
 *                 already covers the entity, how many of the entity's
 *                 trades it governs, and whether it is collateralised.
 * @params         entityId - LegalEntity.entityId of the entity that
 *                 needs (or has) documentation.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per agreement, nearest signer first: entity,
 *                 masterAgreement, signedBy, levelsUp (0 when the entity
 *                 signed it), ourParty, coversEntity (true when the entity
 *                 signed it or is a covered affiliate), entityTrades (the
 *                 entity's trades governed by it), nettingEnforceable,
 *                 creditSupport, and p, the route from the entity up to
 *                 the signer and across to the agreement. No rows when
 *                 neither the entity nor any parent has signed one.
 * @usage          Use on a row from Undocumented trades, or before
 *                 onboarding a new subsidiary of an existing client: an
 *                 agreement with coversEntity false is the one to extend
 *                 with the entity as a covered affiliate, or a reason to
 *                 sign its own. Walks six levels up.
 * @tags           documentation, master agreement, covered affiliate, group, graph
 * @pattern        (entity)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(signer)<-[:HAS_PARTY]-(agreement)
 * @sample         Bundled sample data only: $entityId = 'LE-031' (Pellmar
 *                 Retail Europe B.V.) returns 1 row: MA-044, signed by
 *                 Pellmar Group plc 2 levels up, not covering the entity,
 *                 governing 1 of its trades, with no credit support.
 */
MATCH (e:LegalEntity {entityId: $entityId})
MATCH p = (e)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(signer:LegalEntity)<-[:HAS_PARTY]-(ma:MasterAgreement)
OPTIONAL MATCH (ma)-[:HAS_PARTY]->(us:LegalEntity)
  WHERE us <> signer
RETURN e.name AS entity, ma.agreementId AS masterAgreement, signer.name AS signedBy,
       length(p) - 1 AS levelsUp, us.name AS ourParty,
       (signer = e OR EXISTS { (ma)-[:COVERS]->(e) }) AS coversEntity,
       COUNT { (t:Trade)-[:GOVERNED_BY]->(ma) WHERE EXISTS { (t)-[:WITH_COUNTERPARTY]->(e) } } AS entityTrades,
       ma.isNettingEnforceable AS nettingEnforceable,
       COLLECT { MATCH (ma)-[:SUPPORTED_BY]->(c:CreditSupportAgreement) RETURN c.marginType } AS creditSupport,
       p
ORDER BY levelsUp, masterAgreement;

// ## Wrong-way credit protection

/*
 * @name           Wrong-way credit protection
 * @description    Finds credit default swaps on which the user bought
 *                 protection from a seller in the same corporate group as
 *                 the reference entity, so the seller is likely to be in
 *                 trouble exactly when the protection is needed. Joins
 *                 seller and reference entity through their shared top
 *                 parent along DIRECTLY_CONSOLIDATED_BY and returns that
 *                 route.
 * @params         None.
 * @prerequisites  None beyond the imported reference ontology. Needs
 *                 Trade.buySell and REFERENCES_ENTITY on single name credit
 *                 default swaps.
 * @returns        One row per wrong-way trade: tradeId, notional,
 *                 notionalCurrency, mtmValue, protectionSeller,
 *                 referenceEntity, commonParent (the shared top parent),
 *                 hops (0 when the seller is the reference entity itself),
 *                 chain (entity names along the route), and p, the route
 *                 from seller to reference entity.
 * @usage          Specific wrong-way risk: the protection is worth least
 *                 when it pays out. Review each trade for unwinding or
 *                 replacing the seller. Sellers that only share a sector or
 *                 country with the reference entity are general wrong-way
 *                 risk and are not returned. Walks six levels each way.
 * @tags           credit default swap, wrong-way risk, group, graph
 * @pattern        (seller)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(top)<-[:DIRECTLY_CONSOLIDATED_BY*0..6]-(reference)
 * @sample         Bundled sample data only: returns 2 rows: T-00001,
 *                 protection on Ostrevan Bank Finance B.V. bought from
 *                 Ostrevan Securities Inc. (3 hops through Ostrevan Banking
 *                 Group plc), and T-00002, protection on Lindmarck
 *                 Industrie GmbH bought from Lindmarck Re AG (2 hops
 *                 through Lindmarck Holding AG).
 */
MATCH (t:Trade)-[:REFERENCES_ENTITY]->(ref:LegalEntity)
WHERE t.buySell = 'buy'
MATCH (t)-[:WITH_COUNTERPARTY]->(seller:LegalEntity)
MATCH p = (seller)-[:DIRECTLY_CONSOLIDATED_BY*0..6]->(top:LegalEntity)<-[:DIRECTLY_CONSOLIDATED_BY*0..6]-(ref)
WHERE NOT EXISTS { (top)-[:DIRECTLY_CONSOLIDATED_BY]->(:LegalEntity) }
RETURN t.tradeId AS tradeId, t.notional AS notional, t.notionalCurrency AS notionalCurrency,
       t.mtmValue AS mtmValue, seller.name AS protectionSeller, ref.name AS referenceEntity,
       top.name AS commonParent, length(p) AS hops, [n IN nodes(p) | n.name] AS chain, p
ORDER BY hops, tradeId;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database (`SHOW CONSTRAINTS`), not to be run: recreating them conflicts with the constraints Import already made.

CREATE CONSTRAINT trade_tradeId_key IF NOT EXISTS FOR (n:Trade) REQUIRE n.tradeId IS NODE KEY;
CREATE CONSTRAINT swap_leg_legId_key IF NOT EXISTS FOR (n:SwapLeg) REQUIRE n.legId IS NODE KEY;
CREATE CONSTRAINT master_agreement_agreementId_key IF NOT EXISTS FOR (n:MasterAgreement) REQUIRE n.agreementId IS NODE KEY;
CREATE CONSTRAINT credit_support_agreement_csaId_key IF NOT EXISTS FOR (n:CreditSupportAgreement) REQUIRE n.csaId IS NODE KEY;
CREATE CONSTRAINT legal_entity_entityId_key IF NOT EXISTS FOR (n:LegalEntity) REQUIRE n.entityId IS NODE KEY;
CREATE CONSTRAINT jurisdiction_jurisdictionId_key IF NOT EXISTS FOR (n:Jurisdiction) REQUIRE n.jurisdictionId IS NODE KEY;
