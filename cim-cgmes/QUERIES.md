# Transmission Grid: IEC CIM and CGMES — Queries

Runnable Cypher for the reference ontology in `ONTOLOGY.json`, simplest first.

## Prerequisites

- Neo4j 5.21 or later (including Aura and 2025.x releases), Cypher 5. The queries use `COUNT {}`, `COLLECT {}` and `EXISTS {}` subqueries, and the network queries use quantified path patterns, several with `SHORTEST`. No APOC or GDS.
- The network queries walk the grid bus to bus: from a bus, through a terminal to a line segment or transformer, and through its other terminal to the next bus. Those that return `p` return the path itself, for display as a graph.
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
 * @usage          The entry point. A top-level region counts only what is
 *                 placed in it directly. loadMW sums set points, supplied
 *                 or not.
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
 * @usage          More than one bus in a level means an open switch has
 *                 split it. Transformers sit in the substation, so they
 *                 are found through the buses their terminals land on.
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
 * @usage          A line with two segments is a double-circuit line. An
 *                 empty end means a terminal lands on no bus; check the
 *                 source model.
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
 *                 in order), lineKm (summed segment length) and p, the
 *                 path itself, for display. No row means no energised
 *                 route exists.
 * @usage          Shortest means fewest hops (a transformer is one), not
 *                 distance or impedance. The ten-hop bound has no strong
 *                 prior; raise it for distant substations in a large
 *                 model.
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
       round(reduce(km = 0.0, z IN e | km + coalesce(z.length, 0.0)), 1) AS lineKm, p
```

## Alternative routes between two substations

```cypher
/*
 * @name           Alternative routes between two substations
 * @description    Finds the shortest few distinct routes through the
 *                 energised network between two substations, each a
 *                 sequence of buses joined by in-service line segments and
 *                 transformers, with no bus visited twice. Routes that
 *                 differ only in which parallel circuit they use are
 *                 counted as one.
 * @params         fromSubstation - Name of the substation to start from,
 *                     exactly as stored.
 *                 toSubstation - Name of the substation to reach, exactly
 *                     as stored.
 *                 maxRoutes - How many routes to return. Start at 3: the
 *                     main route and the next two backups.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        Up to maxRoutes rows, shortest first: branches (hops),
 *                 buses (bus names reached, in order), route (branch names
 *                 of one variant), circuitVariants (how many combinations
 *                 of parallel circuits give the same buses) and p, one
 *                 variant's path, for display.
 * @usage          Use to see how much redundancy lies between two places:
 *                 a branch that appears in every route is a single point
 *                 of failure between them, which the branches-whose-loss
 *                 query confirms. It searches the 16 shortest paths, then
 *                 drops those that pass back through either end substation
 *                 or revisit a bus; raise 16 if fewer routes come back
 *                 than asked for.
 * @tags           route, path, redundancy, alternative, SHORTEST
 * @sample         Bundled sample data only: $fromSubstation = 'Harlow
 *                 Cross', $toSubstation = 'Oakhurst', $maxRoutes = 3
 *                 returns 3 rows: 2 branches via FENWICK4B; 3 via
 *                 GREYSTONE4 and MERROW4 (2 circuit variants); 4 via
 *                 ASHCOMBE2 and FENWICK2.
 */
MATCH p = SHORTEST 16
      (a:Substation {name: $fromSubstation})<-[:IN_SUBSTATION]-(:VoltageLevel)<-[:IN_VOLTAGE_LEVEL]-(:Bus)
      ((x:Bus)<-[:CONNECTED_TO]-(t1:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)<-[:OF_EQUIPMENT]-(t2:Terminal)-[:CONNECTED_TO]->(y:Bus)
         WHERE e.kind IN ['ACLineSegment', 'PowerTransformer'] AND e.inService
               AND t1.connected AND t2.connected AND x <> y){1,10}
      (:Bus)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(b:Substation {name: $toSubstation})
WITH a, b, p, x, y, e
WHERE none(n IN x[1..] WHERE EXISTS { (n)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(a) })
  AND none(n IN y[..-1] WHERE EXISTS { (n)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(b) })
  AND size(y) + 1 = size(reduce(seen = [x[0]], n IN y | CASE WHEN n IN seen THEN seen ELSE seen + n END))
WITH p, [n IN y | n.name] AS buses, [r IN e | r.name] AS route
WITH buses, collect(route) AS routes, collect(p) AS paths
RETURN size(buses) AS branches, buses, routes[0] AS route, size(routes) AS circuitVariants, paths[0] AS p
ORDER BY branches, buses
LIMIT $maxRoutes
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
 * @usage          Counts line circuits, not capacity; a double-circuit
 *                 line counts as two. Zero means already isolated. The
 *                 branches-whose-loss query also catches single
 *                 transformers.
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

## Branches whose loss splits the network

```cypher
/*
 * @name           Branches whose loss splits the network
 * @description    For every in-service line segment and transformer,
 *                 checks whether its two buses stay connected through the
 *                 rest of the energised network without it, and returns
 *                 those that do not: branches whose loss alone separates
 *                 part of the grid.
 * @params         None
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per such branch: branch, kind, fromSubstation,
 *                 fromBus, toSubstation, toBus, and p, the branch with its
 *                 two terminals and buses, for display. Line segments
 *                 first.
 * @usage          The topological N-1 check: it counts transformers as
 *                 well as lines, so it also finds a substation fed through
 *                 a single transformer, which the circuit count misses. A
 *                 generator's step-up transformer always appears, because
 *                 losing it disconnects only the generator; read those as
 *                 expected. Follow up with the trip query to see what a
 *                 branch cuts off. It runs one shortest-path search per
 *                 branch, bounded at 30 hops; on a large model, run it on
 *                 one region at a time.
 * @tags           N-1, bridge, contingency, single point of failure, topology
 * @sample         Bundled sample data only: returns 10 rows: line segments
 *                 Fenwick - Brindle 1, Oakhurst - Calder 1, Saltmarsh -
 *                 Calder 1 and Tarn Valley - Ashcombe 1, then six
 *                 transformers, among them Oakhurst SGT1.
 */
MATCH p = (x:Bus)<-[:CONNECTED_TO]-(t1:Terminal {sequenceNumber: 1})-[:OF_EQUIPMENT]->(e:Equipment)
          <-[:OF_EQUIPMENT]-(t2:Terminal {sequenceNumber: 2})-[:CONNECTED_TO]->(y:Bus)
WHERE e.kind IN ['ACLineSegment', 'PowerTransformer'] AND e.inService
  AND t1.connected AND t2.connected AND x <> y
WITH p, e, x, y
WHERE NOT EXISTS {
  MATCH SHORTEST 1 (x)
        ((a:Bus)<-[:CONNECTED_TO]-(u1:Terminal)-[:OF_EQUIPMENT]->(f:Equipment)<-[:OF_EQUIPMENT]-(u2:Terminal)-[:CONNECTED_TO]->(c:Bus)
           WHERE f.kind IN ['ACLineSegment', 'PowerTransformer'] AND f.inService
                 AND u1.connected AND u2.connected AND a <> c AND f <> e){1,30}
        (y) }
MATCH (x)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(sx:Substation),
      (y)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(sy:Substation)
RETURN e.name AS branch, e.kind AS kind, sx.name AS fromSubstation, x.name AS fromBus,
       sy.name AS toSubstation, y.name AS toBus, p
ORDER BY kind, branch
```

## What a branch trip cuts off

```cypher
/*
 * @name           What a branch trip cuts off
 * @description    Takes one line segment or transformer out, finds every
 *                 bus still reachable from a reference bus through the
 *                 rest of the energised network, and returns the energised
 *                 buses that are not, with the load and generation on
 *                 them.
 * @params         branch - Name of the line segment or transformer to
 *                     trip, exactly as stored.
 *                 referenceBus - Name of a bus that stays energised: start
 *                     with the power flow's reference bus, the one whose
 *                     angle is 0, or a bus at the largest power station.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row: tripped, substationsCutOff, busesCutOff,
 *                 loadCutOffMW (in-service load set points on them) and
 *                 generationCutOffMW (in-service generator output on them).
 *                 Empty lists and zeros mean the trip cuts nothing off; no
 *                 row means the branch or reference bus name did not match.
 * @usage          A topological contingency check, not a contingency power
 *                 flow: it says what loses its connection, not whether the
 *                 rest stays within limits. A cut-off part with generation
 *                 is an island; compare its load and generation to judge
 *                 whether it could stand alone. The search is bounded at
 *                 30 hops; a bus further than that from the reference is
 *                 reported as cut off, so raise the bound on a large model.
 * @tags           contingency, trip, island, N-1, supply loss
 * @sample         Bundled sample data only: $branch = 'Oakhurst - Calder 1',
 *                 $referenceBus = 'GREYSTONE4' returns 1 row: Saltmarsh
 *                 and Calder cut off, 780.0 MW of load and 310.0 MW of
 *                 generation.
 */
MATCH (trip:Equipment {name: $branch}), (ref:Bus {name: $referenceBus})
OPTIONAL MATCH SHORTEST 1 (ref)
      ((x:Bus)<-[:CONNECTED_TO]-(t1:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)<-[:OF_EQUIPMENT]-(t2:Terminal)-[:CONNECTED_TO]->(y:Bus)
         WHERE e.kind IN ['ACLineSegment', 'PowerTransformer'] AND e.inService
               AND t1.connected AND t2.connected AND x <> y AND e <> trip){1,30}
      (b:Bus)
WITH trip, ref, collect(DISTINCT b) AS reached
WITH trip, [ref] + reached AS stillConnected
OPTIONAL MATCH (lost:Bus)-[:IN_VOLTAGE_LEVEL]->(:VoltageLevel)-[:IN_SUBSTATION]->(s:Substation)
WHERE lost.v IS NOT NULL AND NOT lost IN stillConnected
WITH trip, lost, s,
     COLLECT { MATCH (lost)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(ld:Equipment)
               WHERE ld.kind IN ['ConformLoad', 'NonConformLoad', 'EnergyConsumer'] AND ld.inService
               RETURN sum(ld.p) AS mw }[0] AS loadMW,
     COLLECT { MATCH (lost)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(g:Equipment)
               WHERE g.generationType IS NOT NULL AND g.inService
               RETURN sum(-g.p) AS mw }[0] AS generationMW
RETURN trip.name AS tripped, collect(DISTINCT s.name) AS substationsCutOff, collect(lost.name) AS busesCutOff,
       sum(loadMW) AS loadCutOffMW, sum(generationMW) AS generationCutOffMW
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
 * @usage          Current is sqrt(p^2 + q^2) / (sqrt(3) * v) * 1000 (MW,
 *                 Mvar, kV). A patl row above 100 is an overload, tolerable
 *                 for acceptableDuration seconds if the tatl is still below
 *                 100. Voltage limits and unsolved terminals are skipped.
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
 * @usage          A low voltage usually means heavy reactive demand, a
 *                 weak feed, missing reactive support or a tap that cannot
 *                 reach its target; follow up with the outage and
 *                 voltage-target queries. De-energised buses are skipped.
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
 * @usage          Output is -p (load sign convention). A unit at zero
 *                 output counts as off, not below minP. A generator with no
 *                 step-up transformer returns nulls there.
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

## Supply paths into a bus

```cypher
/*
 * @name           Supply paths into a bus
 * @description    Walks back from a bus against the solved active power
 *                 flow, only through in-service line segments and
 *                 transformers carrying power towards it, until it reaches
 *                 a bus with a generator or an external injection. Returns
 *                 each distinct supply path, with its smallest flow.
 * @params         bus - Name of the bus to trace, exactly as stored; a
 *                     load's bus is the usual choice.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per source and route: source, sourceKind, hops,
 *                 buses (source to the traced bus, in order), branches,
 *                 circuitVariants (parallel-circuit combinations with the
 *                 same buses), bottleneckMW (the smallest active power
 *                 entering any branch on the route) and p, one variant's
 *                 path, for display.
 * @usage          Shows where a bus's power arrives from in this
 *                 solution and along which routes. It follows the
 *                 direction of flow, which a power flow fixes; it does not
 *                 say how much of any one generator's output reaches the
 *                 bus, which physics leaves undefined. A small
 *                 bottleneckMW marks a route that carries little. Walks
 *                 are bounded at eight hops; raise it if a known source is
 *                 missing.
 * @tags           power flow, supply, upstream, path, tracing
 * @sample         Bundled sample data only: $bus = 'BRINDLE2' returns 9
 *                 rows: 2 routes from the Greystone interconnector, 1 from
 *                 Kestrel Moor G1 and 3 each from Merrow Bay U1 and U2.
 */
MATCH p = (target:Bus {name: $bus})
      ((y:Bus)<-[:CONNECTED_TO]-(tIn:Terminal)-[:OF_EQUIPMENT]->(e:Equipment)<-[:OF_EQUIPMENT]-(tOut:Terminal)-[:CONNECTED_TO]->(x:Bus)
         WHERE e.kind IN ['ACLineSegment', 'PowerTransformer'] AND e.inService
               AND tIn.p < 0 AND tOut.p > 0){1,8}
      (src:Bus)
MATCH (src)<-[:CONNECTED_TO]-(:Terminal)-[:OF_EQUIPMENT]->(g:Equipment)
WHERE g.inService AND g.p < 0
  AND (g.generationType IS NOT NULL OR g.kind IN ['ExternalNetworkInjection', 'EquivalentInjection'])
WITH g, p, e,
     reverse([n IN x | n.name]) + target.name AS buses,
     reduce(m = tOut[0].p, t IN tOut | CASE WHEN t.p < m THEN t.p ELSE m END) AS bottleneck
WITH g, buses, collect(reverse([r IN e | r.name])) AS routes, collect(p) AS paths, max(bottleneck) AS bottleneck
RETURN g.name AS source, g.kind AS sourceKind, size(buses) - 1 AS hops, buses,
       routes[0] AS branches, size(routes) AS circuitVariants, round(bottleneck, 1) AS bottleneckMW, paths[0] AS p
ORDER BY source, hops, buses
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
 * @usage          Far off target usually means a tap changer at the end of
 *                 its range, blocked or in manual; the tap range is not in
 *                 the reference ontology, so check tapStep at source.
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
 * @usage          An outage usually shows as an out-of-service item with
 *                 the open switches that isolate it. An open, normally open
 *                 switch is normal and not returned.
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
 * @usage          Pairs with the outage query. A bus with no voltage can
 *                 also mean the power flow did not cover it; check it has
 *                 no island before calling it an outage.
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
 * @usage          A mismatch means a flow is missing, stale or on the
 *                 wrong bus; find the odd one out in flows and compare it
 *                 with the far end of the same branch.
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
