// # Process Plants: P&ID Flow and Isolation — Query Guidance

// Cypher for the `process-plant-pid-connectivity` use case. Every query references only labels,
// relationship types and properties defined in the reference ontology (`ONTOLOGY.json`). No query
// writes to the database. The queries run from drawing, equipment, line and loop lookups to the
// questions that need the piping network itself: how fluid gets from one item to another, where a
// line goes across drawings, what feeds an item, what a control loop measures and acts on, and
// which valves isolate an item.

// ## Prerequisites

// - Neo4j 5.21 or later (including Aura), Cypher 5. The graph queries use quantified path patterns
//   and the `SHORTEST` path selector; several queries use `COUNT {}` and `COLLECT {}` subqueries.
//   No APOC and no Graph Data Science.
// - The graph is loaded through the Import flow from `ONTOLOGY.json`: the bundled `sample-data/`
//   CSVs, or the user's own data mapped onto the reference ontology. No `SETUP.md` statements are
//   needed, and no query creates a label, relationship type or property.
// - `FLOWS_TO` is the piping connection, in the drawn flow direction. It runs nozzle to component,
//   component to component, component to nozzle, and from a flow-out off-page connector to the
//   flow-in connector that continues the line on another drawing. Walks over it pass through piping
//   components only: flow through a vessel, pump or exchanger is not modelled, so every walk stops
//   at the first equipment nozzle it meets. On a dual-flow segment (`flowDirection`
//   `DualFlowPipingNetworkSegment`) the drawn direction is not the only possible one.
// - Every variable-length walk carries a literal bound in the pattern, because Cypher cannot take a
//   bound from a parameter. Each query's `@usage` says what its bound means and what a bound that
//   is too small looks like. Raise a bound by editing the literal.
// - Valve lists use the components whose `kind` ends in `Valve`. Equipment, lines, loops and
//   drawings are named by `tagName`, `lineNumber`, `loopNumber` and `drawingNumber`, the
//   identifiers printed on the P&ID; ask the user for one, or take it from an earlier query's
//   output, rather than guessing.

// ## Adapting these queries

// These queries assume the reference ontology in `ONTOLOGY.json`. When the user's database
// differs — their own ontology, a modified one, or a database that predates this package — the
// queries are patterns to rebuild, not Cypher to run.
//
// 1. Read the live schema (`CALL db.schema.visualization()`, `SHOW CONSTRAINTS`) rather than
//    assuming the reference ontology applies.
// 2. Map their labels onto the role map in `SKILL.md`. A role with no counterpart means the
//    pattern below it has no analogue — say so rather than forcing a fit.
// 3. Rewrite from the pattern, and update the annotation block to describe what the rewritten
//    query actually does.

// ## Drawing register by plant section

/*
 * @name           Drawing register by plant section
 * @description    Lists every P&ID with the plant structure item it covers,
 *                 and counts what is drawn on it: process equipment items,
 *                 distinct line numbers and off-page connectors.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per drawing: section (code), sectionName,
 *                 drawing (drawingNumber), title, revision, equipment,
 *                 lines and offPageConnectors. Ordered by section, then
 *                 drawing number.
 * @usage          A first look at an imported plant, and a check that every
 *                 drawing came through with its equipment and piping. A
 *                 drawing with equipment but no lines, or with no off-page
 *                 connectors in a plant where lines cross sheets, points at
 *                 an incomplete import.
 * @tags           drawing register, P&ID, plant breakdown, overview
 * @sample         Bundled sample data only: returns 12 rows, three drawings
 *                 for each of the plant sections U100, U200, U300 and U400.
 */
MATCH (d:Drawing)-[:COVERS]->(s:PlantBreakdown)
RETURN s.code AS section, s.name AS sectionName, d.drawingNumber AS drawing, d.drawingName AS title,
       d.revisionNumber AS revision,
       COUNT { (d)<-[:SHOWN_ON]-(:Equipment) } AS equipment,
       size(COLLECT { MATCH (d)<-[:SHOWN_ON]-(g:PipingSegment) RETURN DISTINCT g.lineNumber }) AS lines,
       COUNT { (d)<-[:SHOWN_ON]-(:PipingSegment)<-[:IN_SEGMENT]-(c:PipingComponent)
               WHERE c.kind IN ['FlowInPipeOffPageConnector', 'FlowOutPipeOffPageConnector'] } AS offPageConnectors
ORDER BY section, drawing;

// ## Nozzle schedule for an equipment item

/*
 * @name           Nozzle schedule for an equipment item
 * @description    Lists the nozzles of one process equipment item with their
 *                 class and nominal size, whether a line leaves or enters
 *                 through each, the line number, the first piping component
 *                 on the line, and the instrument functions mounted on it.
 * @params         tagName - Equipment.tagName of the item, exactly as printed
 *                     on the P&ID.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per nozzle: equipment, nozzle (subTagName), kind,
 *                 size (nominalDiameter, DN and millimetres), connection
 *                 (outlet, inlet or not piped), lineNumber, nextItem (the
 *                 component number and kind of the first item on the line)
 *                 and instruments (functionNumber of each function located
 *                 on the nozzle). Ordered by nozzle mark.
 * @usage          Use before tracing anything from an item, to see which
 *                 nozzles are piped and which lines to follow. Inlet and
 *                 outlet follow the drawn FLOWS_TO direction. An instrument
 *                 or access nozzle is normally not piped.
 * @tags           equipment, nozzle, nozzle schedule, line number
 * @sample         Bundled sample data only: $tagName = 'V-1201' returns 10
 *                 rows: N1 to N7, instrument nozzles L1 (LT-1201) and L2
 *                 (LSHH-1201), and manway M1; N2 is the outlet on line
 *                 150-P-1203-A1A.
 */
MATCH (e:Equipment {tagName: $tagName})-[:HAS_NOZZLE]->(n:Nozzle)
OPTIONAL MATCH (n)-[:FLOWS_TO]->(out:PipingComponent)-[:IN_SEGMENT]->(so:PipingSegment)
OPTIONAL MATCH (inc:PipingComponent)-[:FLOWS_TO]->(n)
OPTIONAL MATCH (inc)-[:IN_SEGMENT]->(si:PipingSegment)
WITH e, n, out, inc, so, si, coalesce(out, inc) AS first
RETURN e.tagName AS equipment, n.subTagName AS nozzle, n.kind AS kind, n.nominalDiameter AS size,
       CASE WHEN out IS NOT NULL THEN 'outlet' WHEN inc IS NOT NULL THEN 'inlet' ELSE 'not piped' END AS connection,
       coalesce(so.lineNumber, si.lineNumber) AS lineNumber,
       CASE WHEN first IS NULL THEN null ELSE coalesce(first.componentNumber + ' ', '') + first.kind END AS nextItem,
       COLLECT { MATCH (f:InstrumentFunction)-[:LOCATED_ON]->(n) RETURN f.functionNumber AS t ORDER BY t } AS instruments
ORDER BY nozzle;

// ## Line summary by drawing

/*
 * @name           Line summary by drawing
 * @description    Summarises one line, drawing by drawing: how many of its
 *                 segments are on each sheet, their sizes and piping
 *                 classes, the valves along it, its off-page connectors with
 *                 the sheet and connector each one names, and the instrument
 *                 functions that sense on it or operate a valve in it.
 * @params         lineNumber - PipingSegment.lineNumber of the line, exactly
 *                     as printed along it.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per drawing the line appears on: drawing,
 *                 segments, sizes, pipingClasses, valves ("componentNumber
 *                 kind"), offPageConnectors ("out|in connectorNumber /
 *                 toDrawing toConnector") and instruments (functionNumber).
 *                 Ordered by drawing number.
 * @usage          A line list entry assembled from the drawings. Branches
 *                 that carry the same line number, such as drains, vents
 *                 and instrument connections, are included, so sizes can
 *                 be smaller than the line's main size. A line on several
 *                 drawings should show matching out and in connectors on
 *                 consecutive rows.
 * @tags           line, line list, segment, valve, off-page connector
 * @sample         Bundled sample data only: $lineNumber = '80-P-1124-A1A'
 *                 returns 3 rows, PID-U100-001, PID-U100-002 and
 *                 PID-U100-003, joined by connectors 06 to 05 and 06 to 06.
 */
MATCH (s:PipingSegment {lineNumber: $lineNumber})-[:SHOWN_ON]->(d:Drawing)
WITH d, collect(s) AS segs
RETURN d.drawingNumber AS drawing, size(segs) AS segments,
       COLLECT { UNWIND segs AS s RETURN DISTINCT s.nominalDiameter AS dn ORDER BY dn } AS sizes,
       COLLECT { UNWIND segs AS s RETURN DISTINCT s.pipingClassCode AS pc ORDER BY pc } AS pipingClasses,
       COLLECT { UNWIND segs AS s
                 MATCH (c:PipingComponent)-[:IN_SEGMENT]->(s) WHERE c.kind ENDS WITH 'Valve'
                 RETURN coalesce(c.componentNumber + ' ', '') + c.kind AS v ORDER BY v } AS valves,
       COLLECT { UNWIND segs AS s
                 MATCH (c:PipingComponent)-[:IN_SEGMENT]->(s) WHERE c.kind ENDS WITH 'OffPageConnector'
                 RETURN CASE c.kind WHEN 'FlowOutPipeOffPageConnector' THEN 'out ' ELSE 'in ' END
                        + c.connectorNumber + ' / ' + c.toDrawing + ' ' + c.toConnector AS x ORDER BY x } AS offPageConnectors,
       COLLECT { UNWIND segs AS s
                 MATCH (f:InstrumentFunction)-[:LOCATED_ON]->(s) RETURN f.functionNumber AS t
                 UNION
                 UNWIND segs AS s
                 MATCH (f:InstrumentFunction)-[:MEASURES_WITH|OPERATES]->(:PipingComponent)-[:IN_SEGMENT]->(s)
                 RETURN f.functionNumber AS t } AS instruments
ORDER BY drawing;

// ## Instrument loops in a plant section

/*
 * @name           Instrument loops in a plant section
 * @description    Lists the instrumentation loops assigned to one plant
 *                 structure item, each with its functions, where it
 *                 measures (an in-line element, an equipment nozzle or a
 *                 piping segment) and the valve it operates.
 * @params         sectionCode - PlantBreakdown.code of the plant section
 *                     (or other structure item) the loops are located in.
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per loop: loop (loopNumber), functions
 *                 (functionNumber, sorted), measuredAt ("componentNumber
 *                 kind", "tagName nozzle" or "lineNumber segmentNumber")
 *                 and operates ("componentNumber kind"). Ordered by loop
 *                 number.
 * @usage          An instrument index for one section. A loop with an
 *                 empty measuredAt has no sensing location recorded; a
 *                 control loop with an empty operates acts through another
 *                 loop (a cascade) or has lost its valve link. Loops are
 *                 matched on their LOCATED_IN structure item only, not on
 *                 items below it.
 * @tags           instrumentation, loop, instrument index, plant section
 * @sample         Bundled sample data only: $sectionCode = 'U100' returns
 *                 29 rows, from loop 1101 (LT-1101 on TK-1101 L1) upward.
 */
MATCH (:PlantBreakdown {code: $sectionCode})<-[:LOCATED_IN]-(l:InstrumentLoop)
RETURN l.loopNumber AS loop,
       COLLECT { MATCH (f:InstrumentFunction)-[:IN_LOOP]->(l) RETURN f.functionNumber AS t ORDER BY t } AS functions,
       COLLECT { MATCH (l)<-[:IN_LOOP]-(:InstrumentFunction)-[:MEASURES_WITH|LOCATED_ON]->(x)
                 OPTIONAL MATCH (e:Equipment)-[:HAS_NOZZLE]->(x)
                 RETURN CASE WHEN x:Nozzle THEN e.tagName + ' ' + x.subTagName
                             WHEN x:PipingSegment THEN x.lineNumber + ' ' + x.segmentNumber
                             ELSE coalesce(x.componentNumber + ' ', '') + x.kind END AS at ORDER BY at } AS measuredAt,
       COLLECT { MATCH (l)<-[:IN_LOOP]-(:InstrumentFunction)-[:OPERATES]->(v)
                 RETURN coalesce(v.componentNumber + ' ', '') + v.kind AS v ORDER BY v } AS operates
ORDER BY loop;

// ## Off-page connectors that do not join up

/*
 * @name           Off-page connectors that do not join up
 * @description    Finds off-page connectors with no recorded continuation
 *                 to a drawing that is in the model, and says why the
 *                 connector reference does not resolve: the named connector
 *                 does not exist, runs the same way, is on another line,
 *                 or names a different connector in return.
 * @params         None
 * @prerequisites  None beyond the imported reference ontology.
 * @returns        One row per unjoined connector: drawing, connector
 *                 (connectorNumber), direction (out or in), lineNumber,
 *                 namesDrawing and namesConnector (its toDrawing and
 *                 toConnector) and finding. Ordered by drawing and
 *                 connector.
 * @usage          A drawing-set quality check to run before tracing lines
 *                 across sheets: every row is a place where a walk over
 *                 FLOWS_TO stops at a sheet edge. Connectors that name a
 *                 drawing outside the model (another unit at the battery
 *                 limit) are expected to have no continuation and are not
 *                 returned. A broken pair usually shows up twice, once
 *                 from each end.
 * @tags           off-page connector, drawing set, data quality, continuation
 * @sample         Bundled sample data only: returns 2 rows, the two ends of
 *                 nitrogen line 50-N-4205-A1A: PID-U400-002 connector 13
 *                 names connector 30 on PID-U300-003, which does not exist,
 *                 and PID-U300-003 connector 03 names connector 13, which
 *                 names 30 in return.
 */
MATCH (c:PipingComponent)-[:IN_SEGMENT]->(s:PipingSegment)-[:SHOWN_ON]->(d:Drawing)
WHERE (c.kind = 'FlowOutPipeOffPageConnector'
       AND NOT EXISTS { (c)-[:FLOWS_TO]->(:PipingComponent {kind: 'FlowInPipeOffPageConnector'}) })
   OR (c.kind = 'FlowInPipeOffPageConnector'
       AND NOT EXISTS { (:PipingComponent {kind: 'FlowOutPipeOffPageConnector'})-[:FLOWS_TO]->(c) })
MATCH (td:Drawing {drawingNumber: c.toDrawing})
OPTIONAL MATCH (t:PipingComponent {connectorNumber: c.toConnector})-[:IN_SEGMENT]->(ts:PipingSegment)-[:SHOWN_ON]->(td)
RETURN d.drawingNumber AS drawing, c.connectorNumber AS connector,
       CASE c.kind WHEN 'FlowOutPipeOffPageConnector' THEN 'out' ELSE 'in' END AS direction,
       s.lineNumber AS lineNumber, c.toDrawing AS namesDrawing, c.toConnector AS namesConnector,
       CASE
         WHEN t IS NULL THEN 'no connector ' + c.toConnector + ' on ' + td.drawingNumber
         WHEN t.kind = c.kind THEN 'connector ' + c.toConnector + ' on ' + td.drawingNumber + ' runs the same way'
         WHEN ts.lineNumber <> s.lineNumber
           THEN 'connector ' + c.toConnector + ' on ' + td.drawingNumber + ' is on line ' + ts.lineNumber
         WHEN coalesce(t.toDrawing, '') <> d.drawingNumber OR coalesce(t.toConnector, '') <> c.connectorNumber
           THEN 'connector ' + c.toConnector + ' on ' + td.drawingNumber + ' names '
                + coalesce(t.toDrawing, '?') + ' connector ' + coalesce(t.toConnector, '?')
         ELSE 'the two connectors name each other, but no continuation is recorded'
       END AS finding
ORDER BY drawing, connector;

// ## Flow path between two equipment items

/*
 * @name           Flow path between two equipment items
 * @description    Finds the shortest routes the fluid can take through the
 *                 piping from any nozzle of one process equipment item to
 *                 any nozzle of another, following FLOWS_TO in the drawn
 *                 flow direction and across off-page connectors, and lists
 *                 the valves, lines and drawings each route passes through.
 * @params         fromTag - Equipment.tagName of the item the flow leaves.
 *                 toTag - Equipment.tagName of the item the flow reaches.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        Up to three routes in all, whichever nozzles they use,
 *                 shortest first: fromNozzle and toNozzle ("tagName
 *                 subTagName"),
 *                 components (piping components on the route), valves
 *                 ("componentNumber kind", in flow order), lines and
 *                 drawings (in the order the route meets them), and p, the
 *                 route itself, for display.
 * @usage          Use to see what the fluid passes through between two
 *                 items, and whether there is more than one way: a bypass
 *                 shows up as a second route. Shortest means fewest piping
 *                 connections, not shortest length. The walk passes through
 *                 piping only, so two items connected only through a third
 *                 item, such as a pump between a drum and a filter, return
 *                 no row; trace each leg instead. The walk is bounded at 60
 *                 piping connections, a starting bound with no strong
 *                 prior: enough for a line crossing a few sheets; a route
 *                 longer than the bound is missed, not shortened. To see
 *                 more than three routes, raise the 3 after SHORTEST.
 * @tags           route, flow path, bypass, valves, SHORTEST
 * @sample         Bundled sample data only: $fromTag = 'V-1201', $toTag =
 *                 'P-1201A' returns 2 rows, both from V-1201 N2 to P-1201A
 *                 N1: 7 components through bypass globe valve GL-12002,
 *                 then 9 through the strainer and its block valves
 *                 GA-12007 and GA-12008.
 */
MATCH p = SHORTEST 3 (a:Equipment {tagName: $fromTag})-[:HAS_NOZZLE]->(n1:Nozzle)-[:FLOWS_TO]->{1,60}(n2:Nozzle)
          <-[:HAS_NOZZLE]-(b:Equipment {tagName: $toTag})
WITH a, b, n1, n2, p, [x IN nodes(p) WHERE x:PipingComponent] AS items
WITH a, b, n1, n2, p, items, [x IN items | [(x)-[:IN_SEGMENT]->(g:PipingSegment) | g][0]] AS segs
RETURN a.tagName + ' ' + n1.subTagName AS fromNozzle, b.tagName + ' ' + n2.subTagName AS toNozzle,
       size(items) AS components,
       [x IN items WHERE x.kind ENDS WITH 'Valve' | coalesce(x.componentNumber + ' ', '') + x.kind] AS valves,
       reduce(acc = [], g IN segs | CASE WHEN g.lineNumber IN acc THEN acc ELSE acc + g.lineNumber END) AS lines,
       reduce(acc = [], g IN segs |
              CASE WHEN size(acc) > 0 AND acc[-1] = [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] THEN acc
                   ELSE acc + [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] END) AS drawings,
       p
ORDER BY components, fromNozzle, toNozzle;

// ## Where a line continues across drawings

/*
 * @name           Where a line continues across drawings
 * @description    Starting from the flow-out off-page connectors of one
 *                 line on one drawing, follows the piping onward across
 *                 every connector pair to each equipment nozzle the line
 *                 reaches, and reports the drawings and lines crossed. A
 *                 connector with no recorded continuation is reported as
 *                 such.
 * @params         lineNumber - PipingSegment.lineNumber of the line.
 *                 drawingNumber - Drawing.drawingNumber of the sheet to
 *                     start from.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per flow-out connector and nozzle reached:
 *                 leavesAt ("drawingNumber connector connectorNumber"),
 *                 named (the toDrawing and toConnector the connector
 *                 names), reaches ("tagName subTagName", or why nothing is
 *                 reached), drawings and lines in the order the route
 *                 meets them, components, and p, the route itself, for
 *                 display.
 * @usage          The P&ID chore of following a line off the edge of one
 *                 sheet and onto the next, done for every branch at once.
 *                 A line that branches returns a row per item it feeds;
 *                 drains, vents and other branches that end without
 *                 reaching equipment return none. The walk is bounded at
 *                 80 piping connections, a starting bound with no strong
 *                 prior; a destination beyond it shows as "continues, but
 *                 reaches no equipment within the bound". For a line that
 *                 does not join up, run Off-page connectors that do not
 *                 join up.
 * @tags           off-page connector, line, route, drawings, SHORTEST
 * @sample         Bundled sample data only: $lineNumber = '80-P-1124-A1A',
 *                 $drawingNumber = 'PID-U100-001' returns 1 row: from
 *                 PID-U100-001 connector 06 across PID-U100-002 to V-1301
 *                 N1 on PID-U100-003, 17 components.
 */
MATCH (d:Drawing {drawingNumber: $drawingNumber})<-[:SHOWN_ON]-(:PipingSegment {lineNumber: $lineNumber})
      <-[:IN_SEGMENT]-(c:PipingComponent {kind: 'FlowOutPipeOffPageConnector'})
OPTIONAL MATCH p = SHORTEST 1 (c)-[:FLOWS_TO]->{1,80}(n:Nozzle)
OPTIONAL MATCH (e:Equipment)-[:HAS_NOZZLE]->(n)
WITH d, c, n, e, p,
     [x IN nodes(p) WHERE x:PipingComponent | [(x)-[:IN_SEGMENT]->(g:PipingSegment) | g][0]] AS segs
RETURN d.drawingNumber + ' connector ' + c.connectorNumber AS leavesAt,
       c.toDrawing + ' connector ' + c.toConnector AS named,
       CASE WHEN p IS NOT NULL THEN e.tagName + ' ' + n.subTagName
            WHEN EXISTS { (c)-[:FLOWS_TO]->() } THEN 'continues, but reaches no equipment within the bound'
            ELSE 'no continuation recorded'
       END AS reaches,
       reduce(acc = [], g IN segs |
              CASE WHEN size(acc) > 0 AND acc[-1] = [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] THEN acc
                   ELSE acc + [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] END) AS drawings,
       reduce(acc = [], g IN segs | CASE WHEN g.lineNumber IN acc THEN acc ELSE acc + g.lineNumber END) AS lines,
       size([x IN nodes(p) WHERE x:PipingComponent]) AS components,
       p
ORDER BY leavesAt, reaches;

// ## Upstream sources of an equipment item

/*
 * @name           Upstream sources of an equipment item
 * @description    Walks the piping backwards from every nozzle of one
 *                 process equipment item to the first equipment upstream
 *                 on each route, or to a battery-limit connector where the
 *                 line enters from outside the model, and lists the lines,
 *                 drawings and valves in between.
 * @params         tagName - Equipment.tagName of the item to trace from.
 *                 maxComponents - Largest number of piping components
 *                     between a source and the item. Start at 30, a
 *                     starting bound with no strong prior, and raise it
 *                     when a feed line runs across many sheets.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per source and inlet nozzle: source (tagName,
 *                 or "outside the model: toDrawing"), sourceKind,
 *                 fromNozzle, intoNozzle, components, lines and drawings
 *                 (in flow order), valves ("componentNumber kind", in flow
 *                 order), and p, the route itself, for display.
 * @usage          Answers what feeds this item and through what. Each
 *                 route stops at the first equipment it meets, because
 *                 flow through equipment is not modelled: to go further
 *                 upstream, run the query again from a source. Each source
 *                 is found once per inlet, by its shortest route. Besides
 *                 maxComponents, the walk is capped at 60 piping
 *                 connections; a source beyond either bound is missing
 *                 from the result, not shown as distant. A battery-limit
 *                 source is a flow-in connector with no continuation.
 * @tags           upstream, sources, dependency, feed, SHORTEST
 * @sample         Bundled sample data only: $tagName = 'E-2101',
 *                 $maxComponents = 30 returns 3 rows: F-1301A and F-1301B
 *                 into N1 across PID-U100-003 and PID-U200-001, and R-2201
 *                 into N3 from PID-U200-002; E-2102 and the pumps behind
 *                 the filters are not returned.
 */
MATCH (e:Equipment {tagName: $tagName})-[:HAS_NOZZLE]->(inlet:Nozzle)
MATCH p = SHORTEST 1 (src:Nozzle|PipingComponent)-[:FLOWS_TO]->{1,60}(inlet)
WHERE src:Nozzle
   OR (src.kind = 'FlowInPipeOffPageConnector' AND NOT EXISTS { ()-[:FLOWS_TO]->(src) })
WITH e, inlet, src, p, [x IN nodes(p) WHERE x:PipingComponent AND x <> src] AS items
WHERE size(items) <= $maxComponents
OPTIONAL MATCH (s:Equipment)-[:HAS_NOZZLE]->(src)
WITH inlet, src, s, p, items, [x IN items | [(x)-[:IN_SEGMENT]->(g:PipingSegment) | g][0]] AS segs
RETURN CASE WHEN s IS NULL THEN 'outside the model: ' + src.toDrawing ELSE s.tagName END AS source,
       CASE WHEN s IS NULL THEN 'battery limit' ELSE s.kind END AS sourceKind,
       coalesce(src.subTagName, 'connector ' + src.connectorNumber) AS fromNozzle,
       inlet.subTagName AS intoNozzle,
       size(items) AS components,
       reduce(acc = [], g IN segs | CASE WHEN g.lineNumber IN acc THEN acc ELSE acc + g.lineNumber END) AS lines,
       reduce(acc = [], g IN segs |
              CASE WHEN size(acc) > 0 AND acc[-1] = [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] THEN acc
                   ELSE acc + [(g)-[:SHOWN_ON]->(x) | x.drawingNumber][0] END) AS drawings,
       [x IN items WHERE x.kind ENDS WITH 'Valve' | coalesce(x.componentNumber + ' ', '') + x.kind] AS valves,
       p
ORDER BY intoNozzle, components, source;

// ## Control loop reach

/*
 * @name           Control loop reach
 * @description    For one instrumentation loop, finds where it measures and
 *                 which valve it operates, then the piping between them:
 *                 whether the measuring point is upstream or downstream of
 *                 the valve on the same flow path, or, for a measurement on
 *                 an equipment nozzle, whether the valve is on a line into
 *                 or out of that equipment.
 * @params         loopNumber - InstrumentLoop.loopNumber of the loop.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per measuring function and operated valve pair:
 *                 loop, functions (all functionNumbers in the loop),
 *                 measuredBy, measuredAt, operatedBy, valve, position,
 *                 pipingConnections and segmentsBetween ("lineNumber
 *                 segmentNumber", in flow order), attachments (the paths
 *                 from the loop through each function to what it measures
 *                 or operates) and p, the flow path between measuring
 *                 point and valve, for display.
 * @usage          Use to review a loop's layout: a flow element downstream
 *                 of its control valve, or a level valve on the outlet
 *                 rather than the inlet, are design choices worth checking
 *                 against the control narrative. "No flow path between
 *                 them" covers a valve on a different line (a cooling
 *                 medium return, say) or beyond a pump or exchanger, since
 *                 walks do not pass through equipment. A loop with no
 *                 operated valve is an indication or alarm loop, or acts
 *                 through another loop. The walks are bounded at 40 piping
 *                 connections; a longer separation reads as no flow path.
 * @tags           instrumentation, control loop, control valve, surroundings, SHORTEST
 * @sample         Bundled sample data only: $loopNumber = '1202' returns 1
 *                 row: FT-1202 measures at flow element FE-1202, upstream
 *                 of control valve FV-1202, 4 piping connections apart on
 *                 100-P-1204-A1A S1.
 */
MATCH (l:InstrumentLoop {loopNumber: $loopNumber})
OPTIONAL MATCH (l)<-[:IN_LOOP]-(fm:InstrumentFunction)-[:MEASURES_WITH|LOCATED_ON]->(m)
OPTIONAL MATCH (l)<-[:IN_LOOP]-(fv:InstrumentFunction)-[:OPERATES]->(v:PipingComponent)
OPTIONAL MATCH (me:Equipment)-[:HAS_NOZZLE]->(m)
OPTIONAL MATCH down = SHORTEST 1 (m)-[:FLOWS_TO]->{1,40}(v)
OPTIONAL MATCH up = SHORTEST 1 (v)-[:FLOWS_TO]->{1,40}(m)
OPTIONAL MATCH feeds = SHORTEST 1 (v)-[:FLOWS_TO]->{1,40}(:Nozzle)<-[:HAS_NOZZLE]-(me)
OPTIONAL MATCH draws = SHORTEST 1 (me)-[:HAS_NOZZLE]->(:Nozzle)-[:FLOWS_TO]->{1,40}(v)
WITH l, fm, m, me, fv, v, coalesce(down, up, feeds, draws) AS p,
     CASE
       WHEN m IS NULL THEN 'no measuring point in the loop'
       WHEN v IS NULL THEN 'no operated valve in the loop'
       WHEN down IS NOT NULL THEN 'measured upstream of the valve'
       WHEN up IS NOT NULL THEN 'measured downstream of the valve'
       WHEN feeds IS NOT NULL THEN 'valve on a line into the measured equipment'
       WHEN draws IS NOT NULL THEN 'valve on a line out of the measured equipment'
       WHEN m:PipingSegment AND EXISTS { (v)-[:IN_SEGMENT]->(m) } THEN 'measured on the segment that holds the valve'
       ELSE 'no flow path between them'
     END AS position
RETURN l.loopNumber AS loop,
       COLLECT { MATCH (f:InstrumentFunction)-[:IN_LOOP]->(l) RETURN f.functionNumber AS t ORDER BY t } AS functions,
       fm.functionNumber AS measuredBy,
       CASE WHEN m:Nozzle THEN me.tagName + ' ' + m.subTagName
            WHEN m:PipingSegment THEN m.lineNumber + ' ' + m.segmentNumber
            ELSE coalesce(m.componentNumber + ' ', '') + m.kind END AS measuredAt,
       fv.functionNumber AS operatedBy,
       coalesce(v.componentNumber + ' ', '') + v.kind AS valve,
       position,
       size([r IN relationships(p) WHERE type(r) = 'FLOWS_TO']) AS pipingConnections,
       reduce(acc = [], x IN nodes(p) |
              CASE WHEN NOT x:PipingComponent OR [(x)-[:IN_SEGMENT]->(g) | g.lineNumber + ' ' + g.segmentNumber][0] IN acc
                   THEN acc
                   ELSE acc + [(x)-[:IN_SEGMENT]->(g) | g.lineNumber + ' ' + g.segmentNumber][0] END) AS segmentsBetween,
       COLLECT { MATCH a = (l)<-[:IN_LOOP]-(:InstrumentFunction)-[:MEASURES_WITH|LOCATED_ON|OPERATES]->() RETURN a } AS attachments,
       p
ORDER BY measuredBy, operatedBy;

// ## Isolation boundary of an equipment item

/*
 * @name           Isolation boundary of an equipment item
 * @description    Walks the piping out from every nozzle of one process
 *                 equipment item, in both directions, through fittings,
 *                 check valves, control valves and other items that do not
 *                 isolate, and stops on each branch at the first manually
 *                 operated isolating valve. Branches that reach other
 *                 equipment, leave the drawing set or end open without
 *                 meeting one are reported as not isolated.
 * @params         tagName - Equipment.tagName of the item to isolate.
 *                 isolatingKinds - PipingComponent.kind values that count
 *                     as isolating valves. Start with ['GateValve',
 *                     'BallValve', 'GlobeValve', 'PlugValve',
 *                     'ButterflyValve', 'NeedleValve'], the manual block
 *                     valve classes; never add CheckValve, which closes
 *                     only against reverse flow.
 * @prerequisites  Neo4j 5.21 or later for SHORTEST.
 * @returns        One row per boundary point: equipment, nozzle (the
 *                 nozzle its branch starts from), boundary ("isolating
 *                 valve", "closed end", or a "not isolated" or "not
 *                 resolved" reason), boundaryItem ("componentNumber kind",
 *                 or "tagName subTagName" for equipment reached),
 *                 valvesPassed (non-isolating valves on the way),
 *                 componentsBetween, and p, the branch itself, for display.
 *                 Isolating valves first.
 * @usage          A first cut of the valves to close and lock for
 *                 maintenance, not an isolation certificate: it reads the
 *                 P&ID only, ignores valve condition, double block and
 *                 bleed requirements and positive isolation by spades,
 *                 and treats a valve as non-isolating when an instrument
 *                 function OPERATES it. Every "not isolated" row needs an
 *                 isolation point added or a decision recorded; a branch
 *                 whose only valve is a check valve is one. The walk is
 *                 bounded at 40 piping connections; a branch longer than
 *                 that reads "not resolved: walk bound reached".
 * @tags           isolation, maintenance, valves, failure, SHORTEST
 * @sample         Bundled sample data only: $tagName = 'P-1201A',
 *                 $isolatingKinds = ['GateValve', 'BallValve', 'GlobeValve',
 *                 'PlugValve', 'ButterflyValve', 'NeedleValve'] returns 5
 *                 rows: GA-12009 (suction), GA-12011 (discharge) and
 *                 BA-12004 (casing drain), then two not isolated branches
 *                 into V-1201, N5 past check valve CK-12002 and N6 through
 *                 sight glass SG-1201.
 */
MATCH (e:Equipment {tagName: $tagName})-[:HAS_NOZZLE]->(n0:Nozzle)
WITH e, n0, COLLECT { MATCH (:InstrumentFunction)-[:OPERATES]->(v:PipingComponent) RETURN v } AS operated
MATCH p = SHORTEST 1 (n0)((a)-[:FLOWS_TO]-(b:PipingComponent)
                          WHERE NOT (b.kind IN $isolatingKinds AND NOT b IN operated)){0,39}(last)-[:FLOWS_TO]-(stop)
WITH e, n0, p, stop, operated, COUNT { (stop)-[:FLOWS_TO]-() } AS degree
WITH e, n0, p, stop,
     CASE
       WHEN stop:Nozzle THEN 'not isolated: reaches equipment'
       WHEN stop.kind IN $isolatingKinds AND NOT stop IN operated THEN 'isolating valve'
       WHEN degree = 1 AND stop.kind IN ['BlindFlange', 'LineBlind'] THEN 'closed end'
       WHEN degree = 1 AND stop.kind ENDS WITH 'OffPageConnector' THEN 'not isolated: leaves the drawing set'
       WHEN degree = 1 THEN 'not isolated: open end'
       WHEN length(p) = 40 THEN 'not resolved: walk bound reached'
     END AS boundary
WHERE boundary IS NOT NULL
WITH e, stop, boundary, n0, p ORDER BY length(p)
WITH e, stop, boundary, collect({nozzle: n0.subTagName, p: p})[0] AS best
WITH e, stop, boundary, best.nozzle AS nozzle, best.p AS p
OPTIONAL MATCH (other:Equipment)-[:HAS_NOZZLE]->(stop)
RETURN e.tagName AS equipment, nozzle, boundary,
       CASE WHEN stop:Nozzle THEN other.tagName + ' ' + stop.subTagName
            WHEN stop.kind ENDS WITH 'OffPageConnector' THEN 'connector ' + stop.connectorNumber + ' to ' + stop.toDrawing
            ELSE coalesce(stop.componentNumber + ' ', '') + stop.kind END AS boundaryItem,
       [x IN nodes(p)[1..-1] WHERE x.kind ENDS WITH 'Valve' | coalesce(x.componentNumber + ' ', '') + x.kind] AS valvesPassed,
       size(nodes(p)) - 2 AS componentsBetween,
       p
ORDER BY CASE WHEN boundary STARTS WITH 'not' THEN 1 ELSE 0 END, nozzle, componentsBetween, boundaryItem;

// ## Node-key constraints

// Import creates these node-key constraints from the key definitions in `ONTOLOGY.json`. They are
// listed as a reference for checking the live database (`SHOW CONSTRAINTS`), not as statements to
// run: recreating them, or adding `UNIQUE` variants, conflicts with the existing `KEY` constraints.

CREATE CONSTRAINT plant_breakdown_key IF NOT EXISTS
FOR (n:PlantBreakdown) REQUIRE n.breakdownId IS NODE KEY;

CREATE CONSTRAINT drawing_key IF NOT EXISTS
FOR (n:Drawing) REQUIRE n.drawingNumber IS NODE KEY;

CREATE CONSTRAINT equipment_key IF NOT EXISTS
FOR (n:Equipment) REQUIRE n.equipmentId IS NODE KEY;

CREATE CONSTRAINT nozzle_key IF NOT EXISTS
FOR (n:Nozzle) REQUIRE n.nozzleId IS NODE KEY;

CREATE CONSTRAINT piping_component_key IF NOT EXISTS
FOR (n:PipingComponent) REQUIRE n.componentId IS NODE KEY;

CREATE CONSTRAINT piping_segment_key IF NOT EXISTS
FOR (n:PipingSegment) REQUIRE n.segmentId IS NODE KEY;

CREATE CONSTRAINT instrument_function_key IF NOT EXISTS
FOR (n:InstrumentFunction) REQUIRE n.functionId IS NODE KEY;

CREATE CONSTRAINT instrument_loop_key IF NOT EXISTS
FOR (n:InstrumentLoop) REQUIRE n.loopId IS NODE KEY;
