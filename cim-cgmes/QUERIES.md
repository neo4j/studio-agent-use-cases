# Transmission Grid: IEC CIM and CGMES — Queries

Runnable Cypher for the reference ontology in `ONTOLOGY.json`, simplest first.

## Prerequisites

- Neo4j 5.21 or later (including Aura and 2025.x releases), Cypher 5. The queries use `COUNT {}` and `COLLECT {}` subqueries, and the route query uses a quantified path pattern with `SHORTEST`. No APOC or GDS.
- The reference ontology imported through the Import flow, either from the bundled sample CSVs or from the user's own grid model mapped onto it. No post-import setup is needed, and no query writes to the database.
- Every query reads the bus-branch view: a terminal is `CONNECTED_TO` the bus it lands on after switching, and the power flow solution sits on buses (`v`, `angle`) and terminals (`p`, `q`). Queries that read the solution skip buses with no `v`, which are de-energised.
- Sign conventions follow the reference ontology. A terminal's `p` and `q` are the power flowing from the bus into the equipment, so a generator's terminal is negative. An equipment's own `p` and `q` are set points in the load sign convention, so a generator's output is `-p`.
- Several queries look a substation up by `name`. Names are not guaranteed unique; where the user's database repeats one, look up by `mRID` instead.

## Adapting these queries

These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database differs — their own ontology, a modified one, or a database that predates this package — the queries are patterns to rebuild, not Cypher to run.

1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than assuming the reference ontology applies.
2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the pattern below it has no analogue — say so rather than forcing a fit. A graph loaded straight from CGMES files usually keeps one label per CIM class (`ACLineSegment`, `TopologicalNode`, `SvVoltage`) and CIM association names as relationship types; the aliases in `ONTOLOGY.json` name those counterparts. A node-breaker model with no topological nodes has no bus to read a voltage from until a topology processor has run.
3. Rewrite from the pattern, and update the annotation block to describe what the rewritten query actually does.

## Grid overview by region

```cypher
/*
 * @name           Grid overview by region
 * @description    Lists every region with the region it is part of, its
 *                 parts, how many substations, lines and transformers it
 *                 holds, the nominal voltages present, and its generation
 *                 capacity and load.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per region: region, kind, partOf, parts,
 *                 substations, lines, voltagesKV (descending),
 *                 transformers, generationCapacityMW (sum of maxP of the
 *                 generators in its substations) and loadMW (sum of the
 *                 load set points p in its substations).
 * @usage          The entry point: run it first to see how the grid is
 *                 organised and where generation and demand sit. A
 *                 top-level region counts only what is placed in it
 *                 directly; its parts carry their own counts. A line that
 *                 crosses a regional boundary may belong to no region.
 *                 loadMW is the sum of set points, whether or not the load
 *                 is currently supplied.
 * @tags           overview, region, substation, capacity, demand
 * @sample         Bundled sample data only: returns 4 rows; Eastmark has
 *                 three parts and nothing placed in it directly, and
 *                 Eastmark Coast has 5 substations, 4 lines, 2700.0 MW of
 *                 generation capacity and 1370.0 MW of load.
 */
MATCH (r:Region)
OPTIONAL MATCH (r)-[:PART_OF]->(parent:Region)
RETURN r.name AS region, r.kind AS kind, parent.name AS partOf,
       COLLECT { MATCH (r)<-[:PART_OF]-(part:Region) RETURN part.name AS x ORDER BY x } AS parts,
       COUNT { (r)<-[:IN_REGION]-(:Substation) } AS substations,
       COUNT { (r)<-[:IN_REGION]-(:Line) } AS lines,
       COLLECT { MATCH (r)<-[:IN_REGION]-(:Substation)<-[:IN_SUBSTATION]-(vl:VoltageLevel)
                 RETURN DISTINCT vl.nominalVoltage AS kv ORDER BY kv DESC } AS voltagesKV,
       COUNT { (r)<-[:IN_REGION]-(:Substation)<-[:LOCATED_IN]-(:Equipment {kind: 'PowerTransformer'}) } AS transformers,
       COLLECT { MATCH (r)<-[:IN_REGION]-(:Substation)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:LOCATED_IN]-(g:Equipment)
                 WHERE g.generationType IS NOT NULL RETURN sum(g.maxP) AS mw }[0] AS generationCapacityMW,
       COLLECT { MATCH (r)<-[:IN_REGION]-(:Substation)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:LOCATED_IN]-(ld:Equipment)
                 WHERE ld.kind IN ['ConformLoad', 'NonConformLoad', 'EnergyConsumer'] RETURN sum(ld.p) AS mw }[0] AS loadMW
ORDER BY kind, region
```

## Voltage levels of a substation

```cypher
/*
 * @name           Voltage levels of a substation
 * @description    For one substation, lists each voltage level with its
 *                 buses and their solved voltage, its equipment counted by
 *                 kind, the line segments that leave it and the
 *                 transformers that connect it to the substation's other
 *                 levels: a single-line diagram as a table.
 * @params         substation - Substation name, exactly as stored; take one
 *                     from the Grid overview or Lines queries.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per voltage level, highest voltage first:
 *                 substation, voltageLevel, nominalKV, buses ("name: v kV"
 *                 or "name: de-energised"), equipmentByKind ("kind xN"),
 *                 lineSegments and transformers.
 * @usage          Use to show what a substation holds before drilling into
 *                 loadings or outages. More than one bus in a voltage level
 *                 means an open switch has split it; the buses' voltages
 *                 then differ. Transformers sit in the substation, not in a
 *                 level, so they are found through the buses their
 *                 terminals land on.
 * @tags           substation, voltage level, bus, single-line, inventory
 * @sample         Bundled sample data only: $substation = 'Fenwick' returns
 *                 2 rows; Fenwick 400 kV has two buses, FENWICK4A and
 *                 FENWICK4B, three line segments and transformers Fenwick
 *                 SGT1 and SGT2.
 */
MATCH (s:Substation {name: $substation})<-[:IN_SUBSTATION]-(vl:VoltageLevel)
RETURN s.name AS substation, vl.name AS voltageLevel, vl.nominalVoltage AS nominalKV,
       COLLECT { MATCH (vl)<-[:IN_VOLTAGE_LEVEL]-(b:Bus)
                 RETURN b.name + ': ' + coalesce(toString(b.v) + ' kV', 'de-energised') AS x ORDER BY x } AS buses,
       COLLECT { MATCH (vl)<-[:LOCATED_IN]-(e:Equipment)
                 WITH e.kind AS kind, count(*) AS n
                 RETURN kind + ' x' + toString(n) AS x ORDER BY x } AS equipmentByKind,
       COLLECT { MATCH (vl)<-[:IN_VOLTAGE_LEVEL]-(:Bus)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(seg:Equipment {kind: 'ACLineSegment'})
                 RETURN DISTINCT seg.name AS x ORDER BY x } AS lineSegments,
       COLLECT { MATCH (vl)<-[:IN_VOLTAGE_LEVEL]-(:Bus)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(tr:Equipment {kind: 'PowerTransformer'})
                 RETURN DISTINCT tr.name AS x ORDER BY x } AS transformers
ORDER BY nominalKV DESC, voltageLevel
```

## Lines and the substations they connect

```cypher
/*
 * @name           Lines and the substations they connect
 * @description    Lists every line segment with its line, the line's
 *                 Energy Identification Code and region, its nominal
 *                 voltage, length and service state, and the substations at
 *                 its two ends, found through each terminal's bus.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per line segment: line, eic, region, segment,
 *                 nominalKV, km, inService, fromSubstation (terminal 1's
 *                 end) and toSubstation (terminal 2's end). Highest voltage
 *                 first.
 * @usage          Use to read the grid's topology between substations. A
 *                 line with two segments is a double-circuit line: losing
 *                 one circuit leaves the other. A segment with an empty end
 *                 has a terminal that lands on no bus, which is worth
 *                 checking in the source model.
 * @tags           line, topology, circuit, substation, EIC
 * @sample         Bundled sample data only: returns 16 rows; Kestrel Moor -
 *                 Harlow Cross and Merrow Bay - Oakhurst have two circuits
 *                 each, and Oakhurst - Wexley 1 is the one segment with
 *                 inService false.
 */
MATCH (l:Line)<-[:LOCATED_IN]-(seg:Equipment {kind: 'ACLineSegment'})
OPTIONAL MATCH (l)-[:IN_REGION]->(r:Region)
WITH l, r, seg,
     COLLECT { MATCH (seg)<-[:OF_EQUIPMENT]-(t:Terminal)-[:CONNECTED_TO]->(:Bus)
                     -[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
               RETURN s.name ORDER BY t.sequenceNumber } AS ends
RETURN l.name AS line, l.eic AS eic, r.name AS region, seg.name AS segment,
       seg.nominalVoltage AS nominalKV, seg.length AS km, seg.inService AS inService,
       ends[0] AS fromSubstation, ends[1] AS toSubstation
ORDER BY nominalKV DESC, line, segment
```

## Electrical route between two substations

```cypher
/*
 * @name           Electrical route between two substations
 * @description    Finds the shortest route through the energised network
 *                 from any bus of one substation to any bus of another,
 *                 hopping bus to bus through in-service line segments and
 *                 transformers whose terminals are connected. Counts hops,
 *                 lists the branches and buses on the way and sums the line
 *                 length.
 * @params         fromSubstation - Name of the substation to start from,
 *                     exactly as stored.
 *                 toSubstation - Name of the substation to reach, exactly
 *                     as stored.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        At most one row: fromSubstation, toSubstation, branches
 *                 (hops), lineSegments (hops that are line segments),
 *                 route (branch names in order), buses (bus names reached,
 *                 in order) and lineKm (summed segment length). No row
 *                 means no energised route exists.
 * @usage          Use to see how two places are electrically connected
 *                 after switching and outages, and to explain why a
 *                 substation is isolated. Shortest means fewest hops, with
 *                 a transformer counting as one, not shortest distance or
 *                 lowest impedance. The walk is bounded at ten hops, a
 *                 starting bound with no strong prior: enough to cross a
 *                 regional grid; raise it for distant substations in a
 *                 large model, at the cost of a wider search.
 * @tags           route, path, connectivity, topology, SHORTEST
 * @sample         Bundled sample data only: $fromSubstation = 'Brindle',
 *                 $toSubstation = 'Saltmarsh' returns 1 row of 6 branches,
 *                 4 of them line segments, through Fenwick and Oakhurst
 *                 to Calder and Saltmarsh, 179.0 km of line.
 */
MATCH p = SHORTEST 1
      (a:Substation {name: $fromSubstation})<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:IN_VOLTAGE_LEVEL]-(:Bus)
      ((x:Bus)<-[:CONNECTED_TO]-(t1:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)<-[:OF_EQUIPMENT]-(t2:Terminal)-[:CONNECTED_TO]->(y:Bus)
         WHERE e.kind IN ['ACLineSegment', 'PowerTransformer'] AND e.inService
               AND t1.connected AND t2.connected AND x <> y){1,10}
      (:Bus)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(b:Substation {name: $toSubstation})
RETURN a.name AS fromSubstation, b.name AS toSubstation,
       size(e) AS branches,
       size([z IN e WHERE z.kind = 'ACLineSegment']) AS lineSegments,
       [z IN e | z.name] AS route,
       [z IN y | z.name] AS buses,
       round(reduce(km = 0.0, z IN e | km + coalesce(z.length, 0.0)), 1) AS lineKm
```

## Substations held by a single circuit

```cypher
/*
 * @name           Substations held by a single circuit
 * @description    Counts, for every substation, the in-service line
 *                 segments connected at its buses, and returns those with
 *                 no more than a given number: substations that lose their
 *                 connection to the grid if one circuit trips. Lists their
 *                 lines, and the generation and load at stake.
 * @params         maxCircuits - Largest number of in-service circuits a
 *                     substation may have and still be returned. Start at
 *                     1, the single-contingency (N-1) case.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per qualifying substation: substation,
 *                 inServiceCircuits, lines ("far substation (segment)",
 *                 marked when out of service), generation ("name maxP MW")
 *                 and load ("name p MW"). Fewest circuits first.
 * @usage          A structural N-1 screen: it counts circuits, not
 *                 capacity, and does not run a contingency power flow. A
 *                 double-circuit line counts as two, because each circuit
 *                 can carry the substation alone if rated to. A
 *                 substation with zero in-service circuits is already
 *                 isolated. Raise maxCircuits to 2 to see N-2 exposure.
 * @tags           N-1, contingency, radial, security, connectivity
 * @sample         Bundled sample data only: $maxCircuits = 1 returns 4
 *                 rows: Wexley with 0 circuits, then Brindle, Saltmarsh and
 *                 Tarn Valley with 1 each; Kestrel Moor, on one
 *                 double-circuit line, is not returned.
 */
MATCH (s:Substation)
WITH s, COLLECT {
       MATCH (s)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:IN_VOLTAGE_LEVEL]-(:Bus)<-[:CONNECTED_TO]-(t:Terminal)
             -[:OF_EQUIPMENT]->(seg:Equipment {kind: 'ACLineSegment'})
       WHERE seg.inService AND t.connected
       RETURN DISTINCT seg } AS circuits
WHERE size(circuits) <= $maxCircuits
RETURN s.name AS substation, size(circuits) AS inServiceCircuits,
       COLLECT { MATCH (s)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:IN_VOLTAGE_LEVEL]-(:Bus)<-[:CONNECTED_TO]-(:Terminal)
                       -[:OF_EQUIPMENT]->(seg:Equipment {kind: 'ACLineSegment'})<-[:OF_EQUIPMENT]-(:Terminal)
                       -[:CONNECTED_TO]->(:Bus)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(n:Substation)
                 WHERE n <> s
                 RETURN DISTINCT n.name + ' (' + seg.name + CASE WHEN seg.inService THEN '' ELSE ', out of service' END + ')' AS x
                 ORDER BY x } AS lines,
       COLLECT { MATCH (s)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:LOCATED_IN]-(g:Equipment)
                 WHERE g.generationType IS NOT NULL
                 RETURN g.name + ' ' + toString(g.maxP) + ' MW' AS x ORDER BY x } AS generation,
       COLLECT { MATCH (s)<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:LOCATED_IN]-(ld:Equipment)
                 WHERE ld.kind IN ['ConformLoad', 'NonConformLoad', 'EnergyConsumer']
                 RETURN ld.name + ' ' + toString(ld.p) + ' MW' AS x ORDER BY x } AS load
ORDER BY inServiceCircuits, substation
```

## Loading against operational limits

```cypher
/*
 * @name           Loading against operational limits
 * @description    For every limit monitored at a terminal, computes the
 *                 monitored quantity from the power flow at that terminal
 *                 and its bus voltage — current in A from p, q and v,
 *                 apparent power in MVA, or active power in MW — and
 *                 returns each one at or above a share of its limit value.
 * @params         minLoadingPercent - Smallest loading, as a percentage of
 *                     the limit's value, to return. Start at 80, a common
 *                     alert threshold for permanent limits; use 100 to see
 *                     only overloads.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per limit at or above the threshold: equipment,
 *                 kind, terminal, limitKind (patl, tatl and so on),
 *                 durationS (acceptableDuration, empty for permanent),
 *                 quantity, flow (in the limit's unit), limitValue and
 *                 loadingPercent. Most loaded first.
 * @usage          The core post-power-flow check. Current is
 *                 sqrt(p^2 + q^2) / (sqrt(3) * v) * 1000, with p in MW, q in
 *                 Mvar and v in kV phase to phase. A patl row above 100 is
 *                 an overload; if the same terminal's tatl is still below
 *                 100, the overload is tolerable for acceptableDuration
 *                 seconds. Voltage limits, and terminals with no solved
 *                 flow or on a de-energised bus, are skipped. The flows
 *                 are one study's results, not measurements.
 * @tags           loading, overload, limit, PATL, TATL, power flow
 * @sample         Bundled sample data only: $minLoadingPercent = 80
 *                 returns 6 rows, led by Oakhurst - Calder 1's PATL at both
 *                 ends (106.1 and 105.9 %), then Fenwick - Brindle 1's PATL
 *                 at both ends (93.0 and 92.4 %) and Oakhurst - Calder 1's
 *                 TATL at both ends (87.9 and 87.8 %).
 */
MATCH (lim:Limit)-[:MONITORED_AT]->(t:Terminal)-[:CONNECTED_TO]->(b:Bus),
      (lim)-[:LIMITS]->(e:Equipment)
WHERE t.p IS NOT NULL AND b.v IS NOT NULL AND lim.value > 0
  AND lim.quantity IN ['current', 'apparentPower', 'activePower']
WITH e, t, b, lim, sqrt(t.p ^ 2 + coalesce(t.q, 0.0) ^ 2) AS mva
WITH e, t, lim,
     CASE lim.quantity
       WHEN 'current' THEN mva / (sqrt(3) * b.v) * 1000
       WHEN 'apparentPower' THEN mva
       ELSE abs(t.p)
     END AS flow
WITH e, t, lim, flow, 100.0 * flow / lim.value AS loading
WHERE loading >= $minLoadingPercent
RETURN e.name AS equipment, e.kind AS kind, t.name AS terminal,
       lim.kind AS limitKind, lim.acceptableDuration AS durationS, lim.quantity AS quantity,
       round(flow, 1) AS flow, lim.value AS limitValue, round(loading, 1) AS loadingPercent
ORDER BY loadingPercent DESC, equipment, terminal
```

## Bus voltages outside or near their limits

```cypher
/*
 * @name           Bus voltages outside or near their limits
 * @description    Compares every energised bus's solved voltage with its
 *                 voltage level's lowVoltageLimit and highVoltageLimit, and
 *                 returns buses outside them or within a margin of them.
 * @params         marginPercent - Width of the "near limit" band, as a
 *                     percentage of the level's nominal voltage. Start at 2,
 *                     and keep it well inside the gap between nominal and
 *                     the limits (often 5 % at 400 kV), or every bus is
 *                     "near"; use 0 to see only violations.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per flagged bus: substation, voltageLevel, bus,
 *                 kV (solved v), lowLimit, highLimit, percentOfNominal and
 *                 status (below low limit, above high limit, near low
 *                 limit, near high limit). Violations first.
 * @usage          Use after a power flow to find voltage problems. A low
 *                 voltage usually points to heavy reactive demand, a weak
 *                 or long feed, missing reactive support or a transformer
 *                 tap that cannot reach its target; follow up with the
 *                 out-of-service and voltage-target queries. Levels with no
 *                 voltage limits are skipped, and so are de-energised
 *                 buses.
 * @tags           voltage, limit, power flow, reactive power
 * @sample         Bundled sample data only: $marginPercent = 2 returns 2
 *                 rows: BRINDLE2 at 194.2 kV, below its 198.0 kV limit, and
 *                 CALDER2 at 201.4 kV, near it.
 */
MATCH (b:Bus)-[:IN_VOLTAGE_LEVEL]->(vl:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
WHERE b.v IS NOT NULL AND vl.lowVoltageLimit IS NOT NULL AND vl.highVoltageLimit IS NOT NULL
WITH s, vl, b, vl.nominalVoltage * $marginPercent / 100.0 AS margin
WITH s, vl, b,
     CASE
       WHEN b.v < vl.lowVoltageLimit THEN 'below low limit'
       WHEN b.v > vl.highVoltageLimit THEN 'above high limit'
       WHEN b.v < vl.lowVoltageLimit + margin THEN 'near low limit'
       WHEN b.v > vl.highVoltageLimit - margin THEN 'near high limit'
     END AS status
WHERE status IS NOT NULL
RETURN s.name AS substation, vl.name AS voltageLevel, b.name AS bus, b.v AS kV,
       vl.lowVoltageLimit AS lowLimit, vl.highVoltageLimit AS highLimit,
       round(100.0 * b.v / vl.nominalVoltage, 1) AS percentOfNominal, status
ORDER BY status STARTS WITH 'near', substation, bus
```

## Generators, their dispatch and grid connection

```cypher
/*
 * @name           Generators, their dispatch and grid connection
 * @description    Lists every generator with its primary energy source,
 *                 operating range and dispatched output, flags output above
 *                 maxP or below minP, and follows its terminal through its
 *                 bus to the step-up transformer and the grid bus on the
 *                 transformer's other side.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per generator (any equipment with a
 *                 generationType): generator, kind, generationType,
 *                 substation, minP, maxP, outputMW (the set point -p),
 *                 dispatch (out of service, above maxP, below minP, within
 *                 range), stepUpTransformer, gridBus and gridKV. Flagged
 *                 dispatch first.
 * @usage          Use to see where generation feeds the grid and to catch
 *                 set points a unit cannot hold. Output is -p because
 *                 equipment set points use the load sign convention. A unit
 *                 at zero output is treated as off, not below minP. A
 *                 generator connected straight to a grid bus has no
 *                 step-up transformer and returns nulls there.
 * @tags           generation, dispatch, generator, step-up transformer, capacity
 * @sample         Bundled sample data only: returns 5 rows; Tarn Valley G1
 *                 is above maxP (262.0 of 250.0 MW) and Kestrel Moor G1 is
 *                 below minP (250.0 of 280.0 MW); the other three are
 *                 within range.
 */
MATCH (g:Equipment)-[:LOCATED_IN]->(:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
WHERE g.generationType IS NOT NULL
OPTIONAL MATCH (g)<-[:OF_EQUIPMENT]-(:Terminal)-[:CONNECTED_TO]->(gb:Bus)
               <-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(tr:Equipment {kind: 'PowerTransformer'})
               <-[:OF_EQUIPMENT]-(:Terminal)-[:CONNECTED_TO]->(hv:Bus)
WHERE hv <> gb
WITH g, s, tr, hv, -g.p AS output
RETURN g.name AS generator, g.kind AS kind, g.generationType AS generationType, s.name AS substation,
       g.minP AS minP, g.maxP AS maxP, output AS outputMW,
       CASE
         WHEN NOT g.inService THEN 'out of service'
         WHEN output > g.maxP THEN 'above maxP'
         WHEN output > 0 AND output < g.minP THEN 'below minP'
         ELSE 'within range'
       END AS dispatch,
       tr.name AS stepUpTransformer, hv.name AS gridBus, hv.nominalVoltage AS gridKV
ORDER BY dispatch = 'within range', generator
```

## Transformers off their voltage target

```cypher
/*
 * @name           Transformers off their voltage target
 * @description    For every transformer whose tap changer regulates a
 *                 terminal, compares the solved voltage of that terminal's
 *                 bus with the transformer's targetVoltage, and returns
 *                 those further off than a tolerance.
 * @params         maxDeviationPercent - Largest deviation from the target,
 *                     as a percentage of it, still treated as on target.
 *                     Start at 1, about one tap step: a tap changer moves in
 *                     discrete steps and cannot hold its target more
 *                     closely than that.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per transformer off target: substation,
 *                 transformer, tapStep, targetKV, regulatedBus, actualKV,
 *                 deviationKV (actual minus target) and deviationPercent.
 *                 Largest deviation first.
 * @usage          A transformer far off target usually has its tap
 *                 changer at the end of its range, blocked or in manual
 *                 control; the reference ontology does not carry the tap
 *                 range, so check tapStep against the source model. A low
 *                 regulated voltage also lowers the buses fed from it, so
 *                 read this with the bus voltage query.
 * @tags           transformer, tap changer, voltage regulation, target
 * @sample         Bundled sample data only: $maxDeviationPercent = 1
 *                 returns 1 row: Oakhurst SGT1, at tap step 0.0, holding
 *                 OAKHURST2 at 212.9 kV against a 228.0 kV target (6.62 %).
 */
MATCH (tr:Equipment {kind: 'PowerTransformer'})-[:REGULATES_AT]->(:Terminal)-[:CONNECTED_TO]->(b:Bus)
WHERE tr.targetVoltage IS NOT NULL AND b.v IS NOT NULL
WITH tr, b, b.v - tr.targetVoltage AS deviation
WITH tr, b, deviation, 100.0 * abs(deviation) / tr.targetVoltage AS deviationPercent
WHERE deviationPercent > $maxDeviationPercent
OPTIONAL MATCH (tr)-[:LOCATED_IN]->(s:Substation)
RETURN s.name AS substation, tr.name AS transformer, tr.tapStep AS tapStep, tr.targetVoltage AS targetKV,
       b.name AS regulatedBus, b.v AS actualKV, round(deviation, 1) AS deviationKV,
       round(deviationPercent, 2) AS deviationPercent
ORDER BY deviationPercent DESC
```

## Out-of-service equipment and abnormal switch states

```cypher
/*
 * @name           Out-of-service equipment and abnormal switch states
 * @description    Lists every piece of equipment that is out of service,
 *                 a switch whose open state differs from its normal state,
 *                 or equipment disconnected at one of its terminals, with
 *                 where it sits and what is wrong.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per affected piece of equipment: equipment, kind,
 *                 substation (empty for a line segment), container,
 *                 inService, open, normalOpen, disconnectedTerminals and
 *                 issues (out of service; open, normally closed; closed,
 *                 normally open; disconnected at a terminal).
 * @usage          Use to explain a study's topology: what has been taken
 *                 out and what has been switched away from normal. A
 *                 normally open switch that is open is normal and not
 *                 returned. An outage usually shows as an out-of-service
 *                 item together with the open switches that isolate it.
 * @tags           outage, switching, in service, abnormal state, topology
 * @sample         Bundled sample data only: returns 4 rows: Oakhurst -
 *                 Wexley 1 (out of service and disconnected at terminal
 *                 1), its Oakhurst breaker (open, normally closed), Brindle
 *                 MSC1 (out of service) and its breaker (open, normally
 *                 closed). The open, normally open Fenwick bus coupler is
 *                 not returned.
 */
MATCH (e:Equipment)
WITH e, COLLECT { MATCH (e)<-[:OF_EQUIPMENT]-(t:Terminal) WHERE t.connected = false RETURN t.name AS x ORDER BY x } AS disconnected
WHERE e.inService = false OR e.open <> e.normalOpen OR size(disconnected) > 0
OPTIONAL MATCH (e)-[:LOCATED_IN]->(c)
OPTIONAL MATCH (c)-[:IN_SUBSTATION]->(vs:Substation)
RETURN e.name AS equipment, e.kind AS kind,
       coalesce(vs.name, CASE WHEN c:Substation THEN c.name END) AS substation,
       c.name AS container, e.inService AS inService, e.open AS open, e.normalOpen AS normalOpen,
       disconnected AS disconnectedTerminals,
       [x IN [CASE WHEN e.inService = false THEN 'out of service' END,
              CASE WHEN e.open AND NOT e.normalOpen THEN 'open, normally closed' END,
              CASE WHEN NOT e.open AND e.normalOpen THEN 'closed, normally open' END,
              CASE WHEN size(disconnected) > 0 THEN 'disconnected at a terminal' END]
        WHERE x IS NOT NULL] AS issues
ORDER BY substation, equipment
```

## De-energised buses

```cypher
/*
 * @name           De-energised buses
 * @description    Lists every bus with no solved voltage, which the power
 *                 flow treated as de-energised, with the equipment
 *                 connected to it (switches and busbar sections left out)
 *                 and the load set points it carries.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per de-energised bus: substation, voltageLevel,
 *                 bus, equipment ("name (kind)") and unsuppliedLoadMW
 *                 (sum of the in-service load set points p on it).
 * @usage          Use with the outage query to see the consequence of an
 *                 outage: which buses lost supply and how much demand sits
 *                 on them. A bus with no voltage can also mean the power
 *                 flow did not cover it; check the bus has no island before
 *                 treating it as an outage.
 * @tags           de-energised, island, supply, outage, power flow
 * @sample         Bundled sample data only: returns 2 rows: OAKHURST2 L14
 *                 LINE END at Oakhurst, and WEXLEY2 at Wexley with
 *                 140.0 MW of unsupplied load.
 */
MATCH (b:Bus)-[:IN_VOLTAGE_LEVEL]->(vl:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
WHERE b.v IS NULL
RETURN s.name AS substation, vl.name AS voltageLevel, b.name AS bus,
       COLLECT { MATCH (b)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)
                 WHERE NOT e.kind IN ['Breaker', 'Disconnector', 'LoadBreakSwitch', 'BusbarSection']
                 RETURN DISTINCT e.name + ' (' + e.kind + ')' AS x ORDER BY x } AS equipment,
       COLLECT { MATCH (b)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(ld:Equipment)
                 WHERE ld.kind IN ['ConformLoad', 'NonConformLoad', 'EnergyConsumer'] AND ld.inService
                 RETURN sum(ld.p) AS mw }[0] AS unsuppliedLoadMW
ORDER BY substation, bus
```

## Bus power balance check

```cypher
/*
 * @name           Bus power balance check
 * @description    Sums the solved active and reactive power flowing into
 *                 equipment at every connected terminal of each energised
 *                 bus. In a consistent power flow solution each bus's sum
 *                 is zero; returns buses whose active power mismatch
 *                 exceeds a tolerance.
 * @params         maxMismatchMW - Largest absolute active power mismatch,
 *                     in MW, accepted at a bus. Start at 1: a converged
 *                     solution balances to well under that, so a larger
 *                     mismatch is a data fault rather than rounding.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unbalanced bus: substation, bus, terminals
 *                 (count of terminals with a flow), pMismatchMW,
 *                 qMismatchMvar and flows ("equipment p" per terminal).
 *                 Largest mismatch first.
 * @usage          A quality check on an imported solution: a mismatch
 *                 means a flow is missing, stale or attached to the wrong
 *                 bus. Read the flows list to find the odd one out, then
 *                 compare it with the far end of the same branch. Terminals
 *                 with no p, such as switches and busbar sections, add
 *                 nothing.
 * @tags           data quality, power flow, Kirchhoff, balance, validation
 * @sample         Bundled sample data only: $maxMismatchMW = 1 returns 1
 *                 row: ASHCOMBE2, with 4 terminals and a 25.0 MW mismatch.
 */
MATCH (b:Bus)<-[:CONNECTED_TO]-(t:Terminal)
WHERE b.v IS NOT NULL AND t.connected AND t.p IS NOT NULL
WITH b, sum(t.p) AS pMismatch, sum(coalesce(t.q, 0.0)) AS qMismatch, count(t) AS terminals
WHERE abs(pMismatch) > $maxMismatchMW
MATCH (b)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
RETURN s.name AS substation, b.name AS bus, terminals,
       round(pMismatch, 1) AS pMismatchMW, round(qMismatch, 1) AS qMismatchMvar,
       COLLECT { MATCH (b)<-[:CONNECTED_TO]-(t2:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)
                 WHERE t2.p IS NOT NULL
                 RETURN e.name + ' ' + toString(t2.p) AS x ORDER BY x } AS flows
ORDER BY abs(pMismatch) DESC
```

## Node-key constraints

Import creates these from the `key: true` properties in `ONTOLOGY.json`. They are listed here to check against `SHOW CONSTRAINTS` on the live database, not to run.

```cypher
CREATE CONSTRAINT region_mRID_key IF NOT EXISTS FOR (n:Region) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT substation_mRID_key IF NOT EXISTS FOR (n:Substation) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT voltagelevel_mRID_key IF NOT EXISTS FOR (n:VoltageLevel) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT line_mRID_key IF NOT EXISTS FOR (n:Line) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT equipment_mRID_key IF NOT EXISTS FOR (n:Equipment) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT terminal_mRID_key IF NOT EXISTS FOR (n:Terminal) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT bus_mRID_key IF NOT EXISTS FOR (n:Bus) REQUIRE n.mRID IS NODE KEY;
CREATE CONSTRAINT limit_mRID_key IF NOT EXISTS FOR (n:Limit) REQUIRE n.mRID IS NODE KEY;
```
