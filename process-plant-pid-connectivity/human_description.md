# Process Plants: P&ID Flow and Isolation

Piping and instrumentation diagrams read as a network, from nozzle through pipe, valve and fitting to the next vessel, with the instrument loops that measure and act on them — so flow paths, feeding sources and isolation points can be traced across a whole drawing set rather than sheet by sheet.

## Overview

### Process plants and their P&IDs

Refineries, chemical and pharmaceutical plants, gas processing and utilities are designed and run from their piping and instrumentation diagrams (P&IDs). A P&ID shows every vessel, pump and exchanger, every line between them with its valves and fittings, and every instrument that measures, controls or trips the process. A plant of any size has dozens to thousands of these sheets, kept by the owner-operator and the engineering, procurement and construction (EPC) contractor that designed it.

The people who rely on them include process and piping engineers checking a design, operations and maintenance planners preparing a job, and asset information managers keeping the drawing set consistent with the plant. Their questions follow the piping: where does this line go, what feeds this vessel, which valves must be closed before this pump is opened up. On paper, answering them means following a line by eye, off the edge of one sheet and onto the next, and every crossing is a chance to lose the thread.

DEXPI, an industry initiative of owner-operators, contractors and software vendors, publishes an open information model for exchanging P&IDs between engineering tools. This reference ontology follows DEXPI 2.0.1, simplified so the diagram becomes a network that can be walked.

### What it helps with

Each problem below is a question an engineer would otherwise answer by tracing drawings by hand.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| How does fluid get from this drum to that pump, and is there a bypass? | Piping connections run in the drawn flow direction from nozzle to nozzle, so every route between two items, with its valves, lines and sheets, is a path to follow; a bypass shows up as a second route. |
| Which valves isolate this pump for maintenance, and is any branch left open? | Walking out from every nozzle and stopping at the first manual block valve gives the isolation boundary; a branch that reaches other equipment through only a check valve, or through no valve at all, stands out. |
| What feeds this exchanger, and through what? | Walking the piping backwards from each inlet nozzle finds the first item upstream, or the battery limit where the line enters, with the valves in between. |
| Where does this line go after it leaves the sheet? | Off-page connectors are joined, so a line can be followed from sheet to sheet to the equipment it ends at; a connector reference that does not match its partner is found before it breaks a trace. |
| Does this control loop measure upstream or downstream of its valve? | Instrument functions are tied to the element, nozzle or segment they measure at and the valve they move, so the piping between the two can be read. |
| What is on this drawing, this line or this loop? | Drawings, line numbers, equipment tags and loop numbers are the keys engineers already use, and registers, nozzle schedules, line summaries and instrument indexes follow from them. |

## Ontology

The reference ontology has eight entities. Process equipment has nozzles; piping components sit in piping segments, and directed piping connections join nozzles and components into one network, including across drawing edges through off-page connectors. Equipment and segments are shown on drawings, and drawings, equipment and instrument loops belong to a plant breakdown. Instrument functions belong to loops and attach to the piping where they measure and where they act.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `PlantBreakdown` | An item in the plant breakdown structure, from enterprise and site down to plant section, plus cross-cutting areas, systems and trains. Items nest, and equipment, loops and drawings are assigned to them, usually at section level. |
| `Drawing` | A P&ID sheet, identified by its drawing number. |
| `Equipment` | A tagged item of process equipment, such as a vessel, tank, column, pump, exchanger or filter, that piping connects to through its nozzles. Process equipment only, not electrical equipment. Flow through the item itself is not represented. |
| `Nozzle` | A connection point on an equipment item: a process nozzle where a line begins or ends, an instrument nozzle, or an access opening such as a manway. A process nozzle has at most one piping connection. |
| `PipingComponent` | An item along a line that the fluid passes through or that closes it: a valve, tee, reducer, strainer, flange, blind, flow element or sensorwell. Off-page connectors, where a line leaves or enters a drawing, are held here too. |
| `PipingSegment` | A run of a line on one drawing with uniform size, fluid and piping class, holding the components drawn along it. A line that branches or crosses drawings has several segments sharing its line number. |
| `InstrumentFunction` | An instrumentation function shown on a P&ID: a transmitter or sensor, a control or safety function, the actuator of an operated valve, or an indication or alarm. |
| `InstrumentLoop` | The instrument functions that work together for one purpose, such as measuring, controlling and alarming on a level, under one loop number. |

### Properties

Every property is held as text.

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `PlantBreakdown` | `breakdownId` | String | Identifier of the structure item in the source system. |
| `PlantBreakdown` | `kind` | String | DEXPI plant structure class: Enterprise, Site, IndustrialComplex, ProcessPlant, PlantSection, PlantArea, PlantSystem or PlantTrain. |
| `PlantBreakdown` | `code` | String | Identification code used in tag, line and drawing numbering, such as a unit or section code. |
| `PlantBreakdown` | `name` | String | Name of the structure item. |
| `Drawing` | `drawingNumber` | String | Drawing number, unique in the plant's document register; off-page connectors name the sheet they continue on by it. |
| `Drawing` | `drawingName` | String | Title of the drawing from its title block. |
| `Drawing` | `revisionNumber` | String | Revision code as issued, a letter or number by the project's convention. |
| `Equipment` | `equipmentId` | String | Identifier of the item in the source system. |
| `Equipment` | `tagName` | String | Equipment tag as printed on the P&ID, unique within the plant. Also called equipment tag or tag number. |
| `Equipment` | `kind` | String | DEXPI process equipment class, one of its 99 concrete classes, such as CentrifugalPump, PressureVessel or TubularHeatExchanger. |
| `Equipment` | `description` | String | Short description of the item's service. |
| `Nozzle` | `nozzleId` | String | Identifier of the nozzle in the source system. |
| `Nozzle` | `subTagName` | String | Nozzle mark, unique within its item, such as N1 for a process nozzle, L1 for a level instrument nozzle or M1 for a manway. |
| `Nozzle` | `kind` | String | DEXPI nozzle class: ProcessNozzle, InstrumentNozzle, AccessNozzle, or Nozzle where the purpose is not stated. |
| `Nozzle` | `nominalDiameter` | String | Nominal size: "DN" followed by the nominal diameter in millimetres. |
| `PipingComponent` | `componentId` | String | Identifier of the item in the source system. |
| `PipingComponent` | `kind` | String | DEXPI class of the item: one of 56 piping component classes, such as GateValve, CheckValve, PipeTee or BlindFlange, or one of the two off-page connector classes for flow out and flow in. |
| `PipingComponent` | `componentNumber` | String | Number printed beside the item, such as a valve number or, for a control valve, its instrument tag; empty for fittings and connectors. |
| `PipingComponent` | `nominalDiameter` | String | Nominal size: "DN" followed by millimetres, normally that of its segment. |
| `PipingComponent` | `connectorNumber` | String | Off-page connectors only: the connector's number on its own drawing, unique within that drawing. |
| `PipingComponent` | `toDrawing` | String | Off-page connectors only: the drawing the line continues on or arrives from. A number matching no drawing in the plant names a sheet outside it, such as another unit at the battery limit. |
| `PipingComponent` | `toConnector` | String | Off-page connectors only: the number of the matching connector on that drawing. |
| `PipingSegment` | `segmentId` | String | Identifier of the segment in the source system. |
| `PipingSegment` | `segmentNumber` | String | Number of the segment within its line, such as S1. |
| `PipingSegment` | `lineNumber` | String | Line number as printed along the line, the same on every segment of the line on every drawing; typically size, fluid code, sequence number and piping class. Also called line designation. |
| `PipingSegment` | `fluidCode` | String | Project code for the fluid or service, such as P for process, CWS for cooling water supply or N for nitrogen. |
| `PipingSegment` | `nominalDiameter` | String | Nominal size: "DN" followed by millimetres. |
| `PipingSegment` | `pipingClassCode` | String | Piping class (pipe specification) setting materials and pressure rating. Also called pipe spec. |
| `PipingSegment` | `flowDirection` | String | SingleFlowPipingNetworkSegment for one-way flow or DualFlowPipingNetworkSegment for either way; on a dual-flow segment the connection direction is the drawn one, not the only possible one. |
| `InstrumentFunction` | `functionId` | String | Identifier of the function in the source system. |
| `InstrumentFunction` | `functionNumber` | String | Tag shown in the instrument bubble, usually function letters followed by the loop number. Also called instrument tag. |
| `InstrumentFunction` | `kind` | String | DEXPI instrumentation class: ProcessSignalGeneratingFunction (transmitter or sensor), ActuatingFunction (valve actuator), ProcessControlFunction, ProcessSafetyFunction, or ProcessInstrumentationFunction for an indication, alarm or other function. |
| `InstrumentFunction` | `category` | String | Category letter for the measured or initiating variable, such as F for flow, L for level, P for pressure or T for temperature. |
| `InstrumentFunction` | `functions` | String | Function letters after the category, such as T (transmit), I (indicate), IC (indicate and control), V (valve) or AH and AL (alarm high and low). |
| `InstrumentFunction` | `location` | String | Where the function sits: Field, CentralLocation (the central control room) or ControlPanel (a local panel). |
| `InstrumentLoop` | `loopId` | String | Identifier of the loop in the source system. |
| `InstrumentLoop` | `loopNumber` | String | Loop number, unique within the plant, carried in the tags of the loop's functions. |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `PART_OF` | `PlantBreakdown` → `PlantBreakdown` | Places a structure item under its parent, such as a section under its plant. At most one parent; the top has none. |
| `LOCATED_IN` | `Equipment` → `PlantBreakdown` | Assigns an equipment item to the structure item it belongs to, usually a section. Exactly one per item. |
| `LOCATED_IN` | `InstrumentLoop` → `PlantBreakdown` | Assigns a loop to the structure item it belongs to, usually a section. Exactly one per loop. |
| `COVERS` | `Drawing` → `PlantBreakdown` | The structure item a drawing is drawn for, from its title block. Exactly one per drawing; a section may have several drawings. |
| `SHOWN_ON` | `Equipment` → `Drawing` | The drawing where an item is drawn with its nozzles, its main sheet. Exactly one per item. |
| `SHOWN_ON` | `PipingSegment` → `Drawing` | The drawing a segment is drawn on. Exactly one per segment; a line crossing drawings has a segment on each. |
| `HAS_NOZZLE` | `Equipment` → `Nozzle` | An item's nozzle. Each nozzle belongs to exactly one item. |
| `IN_SEGMENT` | `PipingComponent` → `PipingSegment` | The segment a component or off-page connector is drawn in. Exactly one per component. |
| `FLOWS_TO` | `Nozzle` → `PipingComponent` | A piping connection from a nozzle to the first component of the line leaving it, in the drawn flow direction. At most one per nozzle. |
| `FLOWS_TO` | `PipingComponent` → `PipingComponent` | A piping connection between two components on the same drawing, in the drawn flow direction. A tee has more than one connection on one side; a blind flange or dead end has none out. |
| `FLOWS_TO` | `PipingComponent` → `PipingComponent` | Joins a flow-out off-page connector to the flow-in connector that continues the same line on another drawing, so the network crosses from sheet to sheet. At most one each way; a connector that cannot be matched, or names a sheet outside the plant, has none. Added in this reference ontology: DEXPI records only the connector reference. |
| `FLOWS_TO` | `PipingComponent` → `Nozzle` | A piping connection from the last component of a line into a nozzle, in the drawn flow direction. A nozzle receives at most one. |
| `IN_LOOP` | `InstrumentFunction` → `InstrumentLoop` | Makes a function part of a loop. At most one loop per function; a loop has at least one function. Sensors and actuators join the loop directly. |
| `MEASURES_WITH` | `InstrumentFunction` → `PipingComponent` | The in-line component a sensing function measures through, such as a flow element or sensorwell. At most one per function. |
| `LOCATED_ON` | `InstrumentFunction` → `Nozzle` | The equipment nozzle a sensing function is mounted on, such as a level transmitter on a vessel. At most one per function. |
| `LOCATED_ON` | `InstrumentFunction` → `PipingSegment` | The segment a sensing function measures on where no in-line element is drawn, such as a pressure transmitter on a line. At most one per function. |
| `OPERATES` | `InstrumentFunction` → `PipingComponent` | The valve an actuating function moves, such as a control valve's actuator. One valve per actuator and one actuator per valve. |
