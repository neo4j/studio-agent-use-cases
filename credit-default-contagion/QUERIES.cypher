// # Credit Risk: Guarantees, Ratings and Default Contagion — Queries

// Runnable Cypher for the reference ontology in `ONTOLOGY.json`, simplest first.

// ## Prerequisites

// - Neo4j 5.23 or later (including Aura and 2025.x releases), Cypher 5. The queries use quantified path patterns, `SHORTEST`, `COLLECT {}`, `COUNT {}` and `EXISTS {}` subqueries and the `CALL (x) { … }` variable-scope clause. No APOC or GDS.
// - The reference ontology imported through the Import flow, either from the bundled sample CSVs or from the user's own data mapped onto it. No post-import setup is needed, and no query writes to the database.
// - Ratings are one `Rating` node per agency per rated entity or security, holding the current rating and watch status; there is no rating history. Compare ratings across agencies with `investmentGrade`, never by sorting `ratingValue` text.
// - A guarantor reaches the debt it supports through `(:LegalEntity)<-[:GUARANTEED_BY]-(:Guarantee)-[:COVERS]->(:Security)-[:ISSUED_BY]->(:LegalEntity)`: three hops from guarantor to obligor. Group structure is `DIRECTLY_CONSOLIDATED_BY`, pointing from subsidiary to direct parent.
// - Market values on `HOLDS` are in each fund's base currency. The queries that add them up across funds assume the funds report in one currency; check `Fund.baseCurrency` first.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit. A database that links guarantor to security directly, with no guarantee node, still supports every walk; drop the `Guarantee` hop and the filters on its type, coverage and priority.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

// ## Entity credit profile

/*
 * @name           Entity credit profile
 * @description    One row describing a legal entity's credit position: its
 *                 direct and ultimate consolidating parents, its issuer
 *                 ratings from each agency with any credit watch, how many
 *                 securities it issued and how many of those carry a
 *                 guarantee, the guarantees it has given and the obligors
 *                 they support, and the credit events recorded against it or
 *                 against securities it issued.
 * @params         entityId - The entity to profile: an issuer, a parent, a
 *                     guarantor, a bank, a bond insurer or a rating agency.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row: entityId, name, lei, directParent,
 *                 ultimateParent (null when the entity reports no parent),
 *                 issuerRatings ('agency: rating', with the watch status
 *                 when it is not none), securitiesIssued,
 *                 ownIssuesGuaranteed, guaranteesGiven, obligorsGuaranteed
 *                 (names), creditEvents ('type date', oldest first).
 * @usage          The starting point for any question about one name:
 *                 whether it is a guarantor others rely on, whether an agency
 *                 has it on watch, and whether it has already had a credit
 *                 event. The parent walk is bounded at eight levels of
 *                 DIRECTLY_CONSOLIDATED_BY, deeper than most corporate
 *                 groups.
 * @tags           entity, issuer, ratings, guarantees, credit events, lookup
 * @sample         Bundled sample data only: $entityId = 'LE-0003' returns 1
 *                 row for Relund K.K.: no parent, rated BBB by Hialvow Credit
 *                 Rating Agency S.A. and BBB on credit watch downgrade by
 *                 Priross Ratings Ltd, 3 securities issued, 5 guarantees
 *                 given for Relund Finance B.V. and Relund Manufacturing LLC,
 *                 no credit events.
 */
MATCH (e:LegalEntity {entityId: $entityId})
OPTIONAL MATCH (e)-[:DIRECTLY_CONSOLIDATED_BY]->(parent:LegalEntity)
OPTIONAL MATCH (e)-[:DIRECTLY_CONSOLIDATED_BY*1..8]->(top:LegalEntity)
  WHERE NOT (top)-[:DIRECTLY_CONSOLIDATED_BY]->()
RETURN e.entityId AS entityId, e.name AS name, e.lei AS lei,
       parent.name AS directParent, top.name AS ultimateParent,
       COLLECT { MATCH (e)<-[:RATES]-(r:Rating)-[:ASSIGNED_BY]->(ag:LegalEntity)
                 RETURN ag.name + ': ' + r.ratingValue
                        + CASE r.watchStatus WHEN 'none' THEN '' ELSE ' (' + r.watchStatus + ')' END
                 ORDER BY ag.name } AS issuerRatings,
       COUNT { (e)<-[:ISSUED_BY]-(:Security) } AS securitiesIssued,
       COUNT { (e)<-[:ISSUED_BY]-(s:Security) WHERE EXISTS { (s)<-[:COVERS]-(:Guarantee) } } AS ownIssuesGuaranteed,
       COUNT { (e)<-[:GUARANTEED_BY]-(:Guarantee) } AS guaranteesGiven,
       COLLECT { MATCH (e)<-[:GUARANTEED_BY]-(:Guarantee)-[:COVERS]->(:Security)-[:ISSUED_BY]->(o:LegalEntity)
                 RETURN DISTINCT o.name AS obligor ORDER BY obligor } AS obligorsGuaranteed,
       COLLECT { MATCH (ev:CreditEvent)-[:AFFECTS]->(x)
                 WHERE x = e OR (x:Security AND (x)-[:ISSUED_BY]->(e))
                 RETURN ev.eventType + ' ' + toString(date(ev.eventDate)) AS event
                 ORDER BY ev.eventDate } AS creditEvents;

// ## Split ratings

/*
 * @name           Split ratings
 * @description    Finds securities that one agency rates investment grade
 *                 and another rates speculative grade, with what the funds
 *                 hold of each.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per split-rated security, largest holding first:
 *                 securityId, security, issuer, seniority, investmentGradeAt
 *                 and speculativeGradeAt ('agency: rating', by agency name),
 *                 fundsHolding, heldMarketValue (summed across funds).
 * @usage          A split rating at the investment-grade boundary decides
 *                 index eligibility, mandate limits and capital treatment, and
 *                 the rule for which agency counts differs by mandate and
 *                 regulator (lowest of two, middle of three, a named agency).
 *                 Each row is a holding whose treatment depends on that rule.
 *                 Compares investmentGrade, so letter and alphanumeric scales
 *                 mix safely.
 * @tags           ratings, split rating, investment grade, fallen angel,
 *                 screen
 * @sample         Bundled sample data only: returns 6 rows, led by SEC-0338
 *                 (Braelvoss Group AG 3.979% Sr Notes 2037: BBB- at Priross
 *                 Ratings Ltd, Ba1 at Dothence Credit Assessment Inc.), held
 *                 by 6 funds.
 */
MATCH (s:Security)<-[:RATES]-(r:Rating)-[:ASSIGNED_BY]->(ag:LegalEntity)
WITH s, r, ag ORDER BY ag.name
WITH s, collect({agency: ag.name, rating: r.ratingValue, ig: r.investmentGrade}) AS ratings
WHERE any(x IN ratings WHERE x.ig) AND any(x IN ratings WHERE NOT x.ig)
MATCH (s)-[:ISSUED_BY]->(issuer:LegalEntity)
RETURN s.securityId AS securityId, s.name AS security, issuer.name AS issuer, s.seniority AS seniority,
       [x IN ratings WHERE x.ig | x.agency + ': ' + x.rating] AS investmentGradeAt,
       [x IN ratings WHERE NOT x.ig | x.agency + ': ' + x.rating] AS speculativeGradeAt,
       COUNT { (s)<-[:HOLDS]-(:Fund) } AS fundsHolding,
       round(reduce(t = 0.0, v IN COLLECT { MATCH (s)<-[h:HOLDS]-(:Fund) RETURN h.marketValue } | t + v), 2)
         AS heldMarketValue
ORDER BY heldMarketValue DESC, securityId;

// ## Rating relies on a weakened guarantor

/*
 * @name           Rating relies on a weakened guarantor
 * @description    Finds securities rated investment grade whose issuer has
 *                 no investment-grade rating of its own, so the rating rests
 *                 on a guarantee, and whose guarantor is now on credit watch
 *                 downgrade or rated below investment grade by any agency.
 *                 These are the ratings most likely to fall next.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per security and guarantor, largest holding
 *                 first: securityId, security, issuer, issuerRatings (empty
 *                 when unrated), investmentGradeRatings ('agency: rating'),
 *                 guarantor, guaranteeType, coveragePct, guarantorRatings
 *                 ('agency: rating', with watch status), fundsHolding,
 *                 heldMarketValue (summed across funds).
 * @usage          An instrument rating that leans on a guarantee follows
 *                 the guarantor down, but agencies often move it later than
 *                 the guarantor's own rating, so a stale investment-grade
 *                 rating on a wrapped or guaranteed bond is the typical
 *                 finding. Securities whose issuer is investment grade on
 *                 its own are left out: they do not depend on the guarantor.
 * @tags           ratings, guarantee, credit watch, bond insurance, screen
 * @sample         Bundled sample data only: returns 6 rows — 4 bonds of
 *                 Relund Finance B.V. and Relund Manufacturing LLC guaranteed
 *                 by Relund K.K. (BBB on credit watch downgrade at Priross
 *                 Ratings Ltd), and 2 Pomane Hospital District bonds wrapped
 *                 by Goskent Guaranty Insurance Co. (BB+, Ba1) and still
 *                 rated A.
 */
MATCH (s:Security)<-[:RATES]-(ir:Rating {investmentGrade: true})-[:ASSIGNED_BY]->(ia:LegalEntity)
MATCH (s)-[:ISSUED_BY]->(issuer:LegalEntity)
WHERE NOT EXISTS { (issuer)<-[:RATES]-(:Rating {investmentGrade: true}) }
WITH s, issuer, collect(ia.name + ': ' + ir.ratingValue) AS investmentGradeRatings
MATCH (s)<-[:COVERS]-(g:Guarantee)-[:GUARANTEED_BY]->(gr:LegalEntity)
MATCH (gr)<-[:RATES]-(gRating:Rating)-[:ASSIGNED_BY]->(gAgency:LegalEntity)
WITH s, issuer, investmentGradeRatings, g, gr, gRating, gAgency ORDER BY gAgency.name
WITH s, issuer, investmentGradeRatings, g, gr,
     collect({agency: gAgency.name, rating: gRating.ratingValue, ig: gRating.investmentGrade,
              watch: gRating.watchStatus}) AS gRatings
WHERE any(x IN gRatings WHERE x.watch = 'credit watch downgrade' OR NOT x.ig)
RETURN s.securityId AS securityId, s.name AS security, issuer.name AS issuer,
       COLLECT { MATCH (issuer)<-[:RATES]-(x:Rating) RETURN x.ratingValue } AS issuerRatings,
       investmentGradeRatings,
       gr.name AS guarantor, g.guaranteeType AS guaranteeType, g.coveragePct AS coveragePct,
       [x IN gRatings | x.agency + ': ' + x.rating
                        + CASE x.watch WHEN 'none' THEN '' ELSE ' (' + x.watch + ')' END] AS guarantorRatings,
       COUNT { (s)<-[:HOLDS]-(:Fund) } AS fundsHolding,
       round(reduce(t = 0.0, v IN COLLECT { MATCH (s)<-[h:HOLDS]-(:Fund) RETURN h.marketValue } | t + v), 2)
         AS heldMarketValue
ORDER BY heldMarketValue DESC, securityId;

// ## Funds exposed to recent credit events

/*
 * @name           Funds exposed to recent credit events
 * @description    Starts from the credit events of the chosen types since a
 *                 date, finds each obligor in difficulty (the entity an
 *                 entity event names, or the issuer of the security an
 *                 obligation event names), and lists every fund holding a
 *                 security that obligor issued or guaranteed.
 * @params         since - Earliest event date to include, as an ISO string
 *                     'YYYY-MM-DD'. Start at the first day of the current
 *                     reporting period, so the result is what changed since
 *                     the last report.
 *                 eventTypes - CreditEvent.eventType values to include.
 *                     Start with ['bankruptcy', 'filing for bankruptcy',
 *                     'moratorium', 'failure to pay', 'failure to pay
 *                     interest', 'failure to pay principal', 'obligation
 *                     default', 'obligation acceleration', 'repudiation'],
 *                     the types that mean the obligor has defaulted; add
 *                     'obligation restructuring', 'downgrade' or 'distressed
 *                     ratings downgrade' for an earlier warning.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per fund and obligor, largest first: fundId, fund,
 *                 obligor, events ('type date', oldest first), securities
 *                 (held securities exposed), viaGuaranteeOnly (of those,
 *                 how many the obligor guaranteed but did not issue),
 *                 weightPct (percent of the fund's net assets), marketValue
 *                 (in the fund's base currency).
 * @usage          A guaranteed security counts even though its own issuer
 *                 has had no event: the guarantee behind it has failed.
 *                 Subsidiaries of the obligor are not walked here; Default
 *                 blast radius follows the group below one obligor.
 * @tags           credit events, default, exposure, fund, guarantee
 * @sample         Bundled sample data only: $since = '2026-06-01' and the
 *                 default $eventTypes return 6 rows for 2 obligors,
 *                 Griastane SE (filing for bankruptcy, then bankruptcy) and
 *                 Nidova Corp. (failure to pay interest), led by FND-03 with
 *                 2 Griastane SE securities, 1 of them held only through
 *                 Griastane SE's guarantee.
 */
MATCH (ev:CreditEvent)-[:AFFECTS]->(x)
WHERE ev.eventDate >= datetime($since) AND ev.eventType IN $eventTypes
MATCH (x)-[:ISSUED_BY*0..1]->(obligor:LegalEntity)
WITH obligor, ev ORDER BY ev.eventDate
WITH obligor, collect(DISTINCT ev.eventType + ' ' + toString(date(ev.eventDate))) AS events
CALL (obligor) {
  MATCH (obligor)<-[:ISSUED_BY]-(s:Security)
  RETURN s, 'issued' AS route
  UNION
  MATCH (obligor)<-[:GUARANTEED_BY]-(:Guarantee)-[:COVERS]->(s:Security)
  RETURN s, 'guaranteed' AS route
}
MATCH (f:Fund)-[h:HOLDS]->(s)
WITH f, obligor, events, s, h, collect(route) AS routes
RETURN f.fundId AS fundId, f.name AS fund, obligor.name AS obligor, events,
       count(s) AS securities,
       sum(CASE WHEN 'issued' IN routes THEN 0 ELSE 1 END) AS viaGuaranteeOnly,
       round(sum(h.weightPct), 2) AS weightPct, round(sum(h.marketValue), 2) AS marketValue
ORDER BY marketValue DESC, fundId, obligor;

// ## Default blast radius

/*
 * @name           Default blast radius
 * @description    Assumes one legal entity defaults and finds every security
 *                 that default reaches: those issued by the entity or by any
 *                 entity consolidated beneath it, and those covered by a
 *                 guarantee that the entity or its subsidiaries gave —
 *                 including guarantees of debt outside the group. Each row
 *                 carries the route and the funds holding the security.
 * @params         entityId - The entity assumed to default.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per security and route, issued first:
 *                 defaulted, route ('issued in group' or 'guaranteed by
 *                 group'), via (the group entity that issued or guaranteed
 *                 it), levelsBelow (0 for the defaulted entity itself),
 *                 securityId, security, issuer, heldBy (fund ids),
 *                 heldMarketValue (summed across funds), and p, the route
 *                 itself, for display.
 * @usage          A security issued in the group and also guaranteed by it
 *                 appears once per route. The walk goes down the group only:
 *                 a parent or sister company is not hit by a subsidiary's
 *                 default unless it guaranteed the subsidiary's debt, which
 *                 shows up when that parent is analysed. Bounded at four
 *                 levels of DIRECTLY_CONSOLIDATED_BY below the entity; a
 *                 deeper group would lose its lowest levels, so raise the
 *                 bound for one. Funds hit by a default rolls the result up
 *                 by fund.
 * @tags           default, contagion, guarantee, corporate group, exposure,
 *                 path
 * @sample         Bundled sample data only: $entityId = 'LE-0055' (Senayne
 *                 Group AG) returns 13 rows for 11 securities: 10 issued by
 *                 the group, down to Senayne Networks Inc. two levels below,
 *                 and 3 guaranteed by Senayne Group AG, one of them the bond
 *                 of Senayne Ziaskoss Infrastructure S.A., outside the group.
 */
MATCH (d:LegalEntity {entityId: $entityId})
CALL (d) {
  MATCH p = (d)<-[:DIRECTLY_CONSOLIDATED_BY]-{0,4}(m:LegalEntity)<-[:ISSUED_BY]-(s:Security)
  RETURN p, m, s, 'issued in group' AS route
  UNION
  MATCH p = (d)<-[:DIRECTLY_CONSOLIDATED_BY]-{0,4}(m:LegalEntity)<-[:GUARANTEED_BY]-(:Guarantee)-[:COVERS]->(s:Security)
  RETURN p, m, s, 'guaranteed by group' AS route
}
MATCH (s)-[:ISSUED_BY]->(issuer:LegalEntity)
RETURN d.name AS defaulted, route, m.name AS via,
       size([r IN relationships(p) WHERE type(r) = 'DIRECTLY_CONSOLIDATED_BY']) AS levelsBelow,
       s.securityId AS securityId, s.name AS security, issuer.name AS issuer,
       COLLECT { MATCH (f:Fund)-[:HOLDS]->(s) RETURN f.fundId AS fundId ORDER BY fundId } AS heldBy,
       round(reduce(t = 0.0, v IN COLLECT { MATCH (:Fund)-[h:HOLDS]->(s) RETURN h.marketValue } | t + v), 2)
         AS heldMarketValue,
       p
ORDER BY route DESC, levelsBelow, securityId;

// ## Funds hit by a default

/*
 * @name           Funds hit by a default
 * @description    Rolls Default blast radius up by fund: for one assumed
 *                 default, each fund's holdings of the securities the default
 *                 reaches, counted once however many routes reach them, and
 *                 how much of that sits outside the defaulting group and is
 *                 reached only through its guarantees.
 * @params         entityId - The entity assumed to default.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per fund holding anything reached, largest first:
 *                 defaulted, fundId, fund, baseCurrency, securities,
 *                 securityIds, weightPct (percent of the fund's net assets),
 *                 marketValue, outsideGroupMarketValue (the part issued
 *                 outside the group and reached through a guarantee), both
 *                 in the fund's base currency.
 * @usage          outsideGroupMarketValue is the exposure an issuer-group
 *                 limit misses: the holding is booked against another
 *                 issuer, but its guarantee fails with this one. Same bounds
 *                 as Default blast radius: four levels of
 *                 DIRECTLY_CONSOLIDATED_BY below the entity.
 * @tags           default, contagion, guarantee, fund, exposure, aggregation
 * @sample         Bundled sample data only: $entityId = 'LE-0055' (Senayne
 *                 Group AG) returns 7 rows, led by FND-03 with 3 securities
 *                 worth 70980000.00, of which 28980000.00 is the guaranteed
 *                 bond of Senayne Ziaskoss Infrastructure S.A., outside the
 *                 group.
 */
MATCH (d:LegalEntity {entityId: $entityId})
CALL (d) {
  MATCH (d)<-[:DIRECTLY_CONSOLIDATED_BY]-{0,4}(:LegalEntity)<-[:ISSUED_BY]-(s:Security)
  RETURN s
  UNION
  MATCH (d)<-[:DIRECTLY_CONSOLIDATED_BY]-{0,4}(:LegalEntity)<-[:GUARANTEED_BY]-(:Guarantee)-[:COVERS]->(s:Security)
  RETURN s
}
MATCH (f:Fund)-[h:HOLDS]->(s)
WITH d, f, s, h,
     EXISTS { (s)-[:ISSUED_BY]->(:LegalEntity)-[:DIRECTLY_CONSOLIDATED_BY]->{0,4}(d) } AS inGroup
ORDER BY s.securityId
WITH d, f, collect(s.securityId) AS securityIds, sum(h.weightPct) AS weightPct, sum(h.marketValue) AS marketValue,
     sum(CASE WHEN inGroup THEN 0.0 ELSE h.marketValue END) AS outsideGroupMarketValue
RETURN d.name AS defaulted, f.fundId AS fundId, f.name AS fund, f.baseCurrency AS baseCurrency,
       size(securityIds) AS securities, securityIds,
       round(weightPct, 2) AS weightPct, round(marketValue, 2) AS marketValue,
       round(outsideGroupMarketValue, 2) AS outsideGroupMarketValue
ORDER BY marketValue DESC, fundId;

// ## Circular guarantees

/*
 * @name           Circular guarantees
 * @description    Finds chains of guarantees that return to where they
 *                 started — A guarantees a bond of B, B guarantees a bond of
 *                 C, C guarantees a bond of A — anywhere in the database.
 *                 The credit support in such a loop is illusory: when one
 *                 member fails, every guarantee in the loop is called on a
 *                 member under the same strain.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per cycle: cycle (entity names in guarantee
 *                 order, starting from the lowest entityId), entities (cycle
 *                 length), links (who guarantees which security, with the
 *                 guarantee type and coveragePct), and p, the loop itself,
 *                 for display.
 * @usage          Cycles of two to five entities, each reported once from
 *                 its lowest entityId; a longer loop is not reported, so
 *                 raise the bound for a database with long guarantee chains.
 *                 An open chain that does not close is not a cycle. Loops
 *                 inside one corporate group (cross-guarantees between
 *                 sister companies) are common and lawful; loops between
 *                 unrelated groups deserve the first look.
 * @tags           guarantee, cycle, circular, connected counterparty, path
 * @sample         Bundled sample data only: returns 1 row — Stulvane Corp.
 *                 → Hilvell Holdings Inc. → Houlvere S.A. → Stulvane Corp.,
 *                 three full guaranties.
 */
MATCH p = (a:LegalEntity)
          ((x:LegalEntity)<-[:GUARANTEED_BY]-(g:Guarantee)-[:COVERS]->(s:Security)-[:ISSUED_BY]->(:LegalEntity)){2,5}
          (a)
WHERE all(e IN x WHERE e.entityId >= a.entityId)
  AND all(i IN range(0, size(x) - 2) WHERE NOT x[i] IN x[i + 1..])
RETURN [e IN x | e.name] AS cycle, size(x) AS entities,
       [i IN range(0, size(x) - 1) | x[i].name + ' guarantees ' + s[i].name
                                     + ' (' + g[i].guaranteeType + ', ' + toString(g[i].coveragePct) + '%)'] AS links,
       p
ORDER BY entities, cycle;

// ## Connected-counterparty group

/*
 * @name           Connected-counterparty group
 * @description    Builds the group of connected counterparties around one
 *                 legal entity, as large-exposure rules define it: every
 *                 entity linked to it by control (consolidation, up or down)
 *                 or by economic interdependence through guarantees, however
 *                 many links away within the bound. Each member comes with
 *                 the shortest chain of links that brings it in, and the
 *                 funds' holdings of its securities are summed into one group
 *                 exposure.
 * @params         entityId - The counterparty to build the group around.
 *                 guaranteeTypes - Guarantee.guaranteeType values that count
 *                     as interdependence. Start with ['guaranty', 'joint
 *                     guaranty']: a corporate guarantor is likely to fail if
 *                     the guarantee is called, while a bank writing a letter
 *                     of credit or a bond insurer writing a wrap usually is
 *                     not, and counting them links every obligor that bank
 *                     or insurer supports into one group.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per member, anchor first, then by guarantee links:
 *                 anchor, entityId, member, link ('anchor', 'control' when
 *                 reached by consolidation alone, 'guarantee' otherwise),
 *                 guaranteeLinks (guarantees on the chain), memberExposure
 *                 (funds' holdings of securities the member issued),
 *                 groupSize, groupExposure (summed over members), and p, the
 *                 chain itself, for display (null for the anchor).
 * @usage          Walks DIRECTLY_CONSOLIDATED_BY and guarantees in either
 *                 direction, at most twelve relationships: four guarantee
 *                 links, or more steps of consolidation. A member further
 *                 away is left out and reads as unconnected, so raise the
 *                 bound if the group's chains are long. A guaranteed
 *                 security's holdings count once, against its issuer.
 *                 Exposure sums market values across funds and assumes one
 *                 base currency.
 * @tags           connected counterparties, large exposures, guarantee,
 *                 corporate group, concentration, path
 * @sample         Bundled sample data only: $entityId = 'LE-0158'
 *                 (Quendell Retail Ltd) and $guaranteeTypes = ['guaranty',
 *                 'joint guaranty'] return 7 rows: the anchor, 3 Quendell
 *                 group members by control, and Proundane Group AG with its
 *                 2 subsidiaries through one guaranty, group exposure
 *                 154530000.00.
 */
MATCH (a:LegalEntity {entityId: $entityId})
OPTIONAL MATCH p = SHORTEST 1 (a)
      ((n1)-[:DIRECTLY_CONSOLIDATED_BY|ISSUED_BY|COVERS|GUARANTEED_BY]-(n2)
        WHERE (NOT n1:Guarantee OR n1.guaranteeType IN $guaranteeTypes)
          AND (NOT n2:Guarantee OR n2.guaranteeType IN $guaranteeTypes)){1,12}
      (b:LegalEntity)
WHERE b <> a
WITH a, collect({member: b, p: p}) AS reached
UNWIND [{member: a, p: null}] + [x IN reached WHERE x.member IS NOT NULL] AS r
WITH a, r.member AS member, r.p AS p
WITH a, member, p,
     size([x IN coalesce(relationships(p), []) WHERE type(x) = 'GUARANTEED_BY']) AS guaranteeLinks,
     reduce(t = 0.0, v IN COLLECT { MATCH (member)<-[:ISSUED_BY]-(:Security)<-[h:HOLDS]-(:Fund)
                                    RETURN h.marketValue } | t + v) AS memberExposure
WITH a, collect({member: member, p: p, guaranteeLinks: guaranteeLinks, exposure: memberExposure}) AS rows
WITH a, rows, size(rows) AS groupSize, reduce(t = 0.0, x IN rows | t + x.exposure) AS groupExposure
UNWIND rows AS r
WITH a, r, groupSize, groupExposure, r.member AS member
RETURN a.name AS anchor, member.entityId AS entityId, member.name AS member,
       CASE WHEN r.p IS NULL THEN 'anchor' WHEN r.guaranteeLinks = 0 THEN 'control' ELSE 'guarantee' END AS link,
       r.guaranteeLinks AS guaranteeLinks,
       round(r.exposure, 2) AS memberExposure, groupSize, round(groupExposure, 2) AS groupExposure,
       r.p AS p
ORDER BY guaranteeLinks, link, member;

// ## Node-key constraints

// Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check the live database with `SHOW CONSTRAINTS`, not to be created by hand.

CREATE CONSTRAINT entityId_LegalEntity_key IF NOT EXISTS FOR (n:LegalEntity) REQUIRE (n.entityId) IS NODE KEY;
CREATE CONSTRAINT securityId_Security_key IF NOT EXISTS FOR (n:Security) REQUIRE (n.securityId) IS NODE KEY;
CREATE CONSTRAINT fundId_Fund_key IF NOT EXISTS FOR (n:Fund) REQUIRE (n.fundId) IS NODE KEY;
CREATE CONSTRAINT guaranteeId_Guarantee_key IF NOT EXISTS FOR (n:Guarantee) REQUIRE (n.guaranteeId) IS NODE KEY;
CREATE CONSTRAINT ratingId_Rating_key IF NOT EXISTS FOR (n:Rating) REQUIRE (n.ratingId) IS NODE KEY;
CREATE CONSTRAINT eventId_CreditEvent_key IF NOT EXISTS FOR (n:CreditEvent) REQUIRE (n.eventId) IS NODE KEY;
