# Transmission Grid: IEC CIM and CGMES

Explore an electricity transmission grid as a connected network — region, substation, equipment, terminal and bus — and check line loadings, voltages, outages and switching after a power flow, in the terms the IEC Common Information Model and CGMES already use.

## Overview

### Grid models at a transmission system operator

A transmission system operator (TSO) runs the high-voltage grid: the substations, the overhead lines and cables between them, and every transformer, generator connection, load, breaker and busbar in them. It keeps a grid model — a description of all of that — and the grid model drives its control-room tools, its planning studies and its exchanges with neighbouring operators.

In Europe those exchanges use CGMES, the Common Grid Model Exchange Standard (IEC 61970-600), a profile of the IEC Common Information Model (CIM) for power systems. The same models are used by planners, market parties and the software vendors who build grid tools.

What makes the work hard is that a grid is defined by its connections, and the connections change with every switching operation. Which pieces of equipment are electrically joined depends on which switches are closed. A CGMES exchange also spreads the picture across several profiles — the equipment in one, the topology in another, the power flow results and the operating limits in others — and the answers come from joining them.

### What it helps with

The questions a grid engineer brings to a grid model, and what the reference ontology makes answerable:

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| Which lines and transformers are overloaded after a power flow, and for how long that is tolerable | Each limit is attached to its equipment and to the terminal where it is checked, so the solved flow at that terminal is compared with the permanent and temporary limit directly |
| Which parts of the grid are running at low or high voltage | Every bus carries its solved voltage and sits in a voltage level that carries the allowed range |
| What a substation contains, at which voltages | Substations hold voltage levels; equipment and buses sit in the levels, transformers in the substation |
| How two places are electrically connected, and what an outage cuts off | Terminals tie equipment to buses, so the grid can be walked bus to bus through lines and transformers that are in service |
| Which single line or transformer would split the grid if it failed | Each branch's two buses can be checked for another route through the rest of the network; where there is none, one fault separates part of the grid |
| What one fault would cut off, and how much load and generation with it | Taking a branch out and walking from a bus that stays energised shows which buses can no longer be reached |
| How much redundancy lies between two places | The shortest few distinct routes between two substations show the backups, and any branch every route shares |
| Where a substation's power is coming from | Walking back against the solved power flow, branch by branch, leads to the generators and interconnections feeding it |
| Where generation connects, and whether it is dispatched within its range | A generator carries its operating range and set point, and its terminal leads through its step-up transformer to the grid |
| Whether a transformer is holding its voltage target | A regulating transformer points at the terminal it regulates, whose bus voltage is compared with the target |
| What is out of service, switched away from normal, or not supplied | Equipment carries its service state, switches their actual and normal positions, terminals whether they are connected, and de-energised buses have no solved voltage |
| Whether an imported power flow solution is consistent | The flows at a bus's terminals should sum to zero; a bus where they do not points to a missing or stale result |

This is the bus-branch view of a grid: buses are the electrical nodes that a topology processor computes from the detailed switching arrangement. Anything that depends on the arrangement of switches inside a substation needs that more detailed node-breaker view. Power flows and voltages are the results of one study, not measurements of the grid at a moment.

## Ontology

The reference ontology follows the grid's containment. Regions hold substations and lines; substations hold voltage levels; voltage levels hold equipment and buses. Equipment connects to the grid through its terminals, and each terminal lands on one bus — the electrical node a power flow solves. Limits sit beside the equipment they bound and the terminal where they are checked.

Three choices keep it small. Equipment of every kind shares one entity and is told apart by its kind, so most properties apply only to some kinds. Terminals connect straight to buses. And things CGMES exchanges as separate objects — a transformer's windings and tap changer, a generator's generating unit, the power flow's results, a substation's location — are properties of the entity they describe.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Region` | A geographical area of the grid, such as a TSO's area of responsibility, or a part of one |
| `Substation` | A site where equipment is switched and transformed, made up of one or more voltage levels; a power station's grid connection is one too |
| `VoltageLevel` | The part of a substation at one nominal voltage — its busbars, switches and buses — operated together as one switchyard |
| `Line` | A transmission line between substations, made up of line segments, one per circuit |
| `Equipment` | A piece of conducting equipment, told apart by its kind: line segment, transformer, generator, load, switch, busbar section, compensator or external injection |
| `Terminal` | A point where a piece of equipment connects to the grid; two-ended equipment has two, the rest one |
| `Bus` | An electrical node as the power flow sees it: the terminals joined by closed switches. Its voltage is what a power flow solves |
| `Limit` | An operational limit on a piece of equipment, checked at one of its terminals, such as the current a line may carry permanently or for 20 minutes |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Region` | `mRID` | String | Master resource identifier: the region's unique, stable identity; a UUID is recommended |
| `Region` | `name` | String | Human-readable name, not necessarily unique |
| `Region` | `kind` | String | `GeographicalRegion` for a top-level region, `SubGeographicalRegion` for a part of one |
| `Substation` | `mRID` | String | Master resource identifier |
| `Substation` | `name` | String | Human-readable name, not necessarily unique |
| `Substation` | `shortName` | String | Short name of at most 12 characters, as used on operator displays |
| `Substation` | `description` | String | Free text describing the substation, such as the power station it serves |
| `Substation` | `address` | String | Postal or site address |
| `Substation` | `latitude` | Float | Latitude in decimal degrees, WGS 84, north positive |
| `Substation` | `longitude` | Float | Longitude in decimal degrees, WGS 84, east positive |
| `VoltageLevel` | `mRID` | String | Master resource identifier |
| `VoltageLevel` | `name` | String | Human-readable name, not necessarily unique |
| `VoltageLevel` | `nominalVoltage` | Float | Nominal voltage, phase to phase, in kV |
| `VoltageLevel` | `lowVoltageLimit` | Float | Lowest voltage the level's buses may run at, in kV; a specific operational voltage limit takes precedence |
| `VoltageLevel` | `highVoltageLimit` | Float | Highest voltage the level's buses may run at, in kV; a specific operational voltage limit takes precedence |
| `Line` | `mRID` | String | Master resource identifier |
| `Line` | `name` | String | Human-readable name, not necessarily unique |
| `Line` | `eic` | String | The line's 16-character Energy Identification Code (EIC) |
| `Equipment` | `mRID` | String | Master resource identifier |
| `Equipment` | `name` | String | Human-readable name, not necessarily unique |
| `Equipment` | `kind` | String | The CIM class of the equipment, such as `ACLineSegment`, `PowerTransformer`, `SynchronousMachine`, `PowerElectronicsConnection`, `ConformLoad`, `NonConformLoad`, `Breaker`, `Disconnector`, `BusbarSection`, `LinearShuntCompensator` or `ExternalNetworkInjection`; it decides which other properties apply |
| `Equipment` | `nominalVoltage` | Float | Nominal voltage, phase to phase, in kV; not used for a transformer, whose terminals carry their windings' rated voltages |
| `Equipment` | `inService` | Boolean | Whether the equipment is available to network applications; false means it is treated as absent, for example during an outage |
| `Equipment` | `open` | Boolean | Whether a switch is open in the state the power flow solved |
| `Equipment` | `normalOpen` | Boolean | Whether a switch is open in the grid's normal configuration |
| `Equipment` | `ratedCurrent` | Float | Current a switch is rated to carry continuously, in A |
| `Equipment` | `length` | Float | A line segment's length, in km |
| `Equipment` | `r` | Float | A line segment's positive-sequence series resistance for its whole length, in ohms |
| `Equipment` | `x` | Float | A line segment's positive-sequence series reactance for its whole length, in ohms |
| `Equipment` | `ratedS` | Float | Rated apparent power of a generator or transformer, in MVA |
| `Equipment` | `ratedU` | Float | A generator's rated voltage, phase to phase, in kV |
| `Equipment` | `p` | Float | Active power set point of a generator, load or external injection, in MW, positive for consumption and negative for generation |
| `Equipment` | `q` | Float | Reactive power set point of a generator, load or external injection, in Mvar, positive when absorbed |
| `Equipment` | `generationType` | String | A generator's primary energy source: `thermal`, `hydro`, `nuclear`, `wind`, `solar` or `other` |
| `Equipment` | `maxP` | Float | Most active power a generator can produce in operation, in MW |
| `Equipment` | `minP` | Float | Least active power a generator can run at while operating, in MW |
| `Equipment` | `tapStep` | Float | Position of a transformer's tap changer, as a step number |
| `Equipment` | `targetVoltage` | Float | Voltage a transformer's tap changer regulates to, in kV, at the terminal it regulates |
| `Terminal` | `mRID` | String | Master resource identifier |
| `Terminal` | `name` | String | Human-readable name, not necessarily unique |
| `Terminal` | `sequenceNumber` | Integer | The terminal's position among its equipment's terminals, from 1; terminal 1 is the starting end of a line or transformer |
| `Terminal` | `connected` | Boolean | Whether the terminal is connected to its bus; false means the equipment is disconnected at this end |
| `Terminal` | `phases` | String | The phases the terminal connects, as a CIM phase code such as `ABC`; three-phase is assumed when empty |
| `Terminal` | `ratedU` | Float | For a transformer's terminal, the rated voltage of the winding behind it, in kV |
| `Terminal` | `p` | Float | Solved active power flowing from the bus into the equipment at this terminal, in MW; negative where power flows out |
| `Terminal` | `q` | Float | Solved reactive power flowing from the bus into the equipment at this terminal, in Mvar |
| `Bus` | `mRID` | String | Master resource identifier |
| `Bus` | `name` | String | Human-readable name, not necessarily unique |
| `Bus` | `nominalVoltage` | Float | Nominal voltage, phase to phase, in kV |
| `Bus` | `v` | Float | Solved voltage magnitude, phase to phase, in kV; empty when the bus is de-energised |
| `Bus` | `angle` | Float | Solved voltage angle in degrees, relative to the power flow's reference bus; empty when de-energised |
| `Bus` | `island` | String | Name of the electrically connected island the bus belongs to; empty when de-energised |
| `Limit` | `mRID` | String | Master resource identifier |
| `Limit` | `name` | String | Human-readable name, not necessarily unique |
| `Limit` | `quantity` | String | What the limit bounds, which sets its unit: `current` (A), `activePower` (MW), `apparentPower` (MVA) or `voltage` (kV) |
| `Limit` | `value` | Float | The limit's value, zero or positive, in its quantity's unit |
| `Limit` | `kind` | String | The kind of limit, such as `patl` (permanently admissible) or `tatl` (temporarily admissible), plus tripping, voltage and stability kinds |
| `Limit` | `acceptableDuration` | Float | How long a temporary limit may be reached, in seconds; empty for a permanent limit |
| `Limit` | `direction` | String | Which way the limit applies: `high`, `low` or `absoluteValue` |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `PART_OF` | `Region` → `Region` | The larger region a region belongs to; at most one, and a region may have many parts |
| `IN_REGION` | `Substation` → `Region` | The region a substation belongs to; exactly one per substation |
| `IN_REGION` | `Line` → `Region` | The region a line belongs to; at most one, and a line crossing a boundary may have none |
| `IN_SUBSTATION` | `VoltageLevel` → `Substation` | The substation a voltage level is part of; exactly one per voltage level |
| `LOCATED_IN` | `Equipment` → `VoltageLevel` | The voltage level holding single-voltage equipment such as a switch, busbar section, generator, load or compensator |
| `LOCATED_IN` | `Equipment` → `Substation` | The substation holding equipment that joins voltage levels, normally a transformer |
| `LOCATED_IN` | `Equipment` → `Line` | The line a line segment belongs to; every piece of equipment has exactly one container across these three |
| `OF_EQUIPMENT` | `Terminal` → `Equipment` | The equipment a terminal belongs to; exactly one per terminal, and every piece of equipment has at least one terminal |
| `CONNECTED_TO` | `Terminal` → `Bus` | The bus a terminal lands on after switching; at most one per terminal, and a bus joins many terminals |
| `IN_VOLTAGE_LEVEL` | `Bus` → `VoltageLevel` | The voltage level a bus is part of; exactly one per bus, and an open switch can give a voltage level several buses |
| `LIMITS` | `Limit` → `Equipment` | The equipment a limit applies to; exactly one per limit |
| `MONITORED_AT` | `Limit` → `Terminal` | The terminal where a limit is checked, such as one end of a line; at most one per limit |
| `REGULATES_AT` | `Equipment` → `Terminal` | The terminal whose voltage a transformer's tap changer regulates to its target; at most one per transformer |
