# Production Operations: Critical Path and Resource Dependency

Follow a manufacturing schedule as a network of orders, steps, equipment, people and materials, to see which chain of steps decides when an order can finish and what a delay or a piece of equipment going out of service holds up.

## Overview

### Manufacturing operations

Between the business plan and the machines on the plant floor sits manufacturing operations management: turning orders into a schedule, dispatching work to mixers, filling lines and laboratories, and keeping it moving when something breaks. Manufacturing execution system (MES) teams, production planners and plant engineers do this work, and the international standard for describing it is ISA-95 (IEC 62264, Enterprise-Control System Integration). B2MML, MESA International's XML exchange format for ISA-95, is how many ERP and MES systems pass schedules to each other.

In ISA-95 terms, an operations schedule lists **operations requests** — production orders, maintenance jobs, quality and inventory tasks — each broken into **segment requirements**: the individual steps, each a run of a reusable **process segment** such as dispensing, mixing, filling or testing. Each step is booked on specific equipment and people and uses specific materials, and equipment and personnel **classes** say which units and which people are qualified for which steps.

What makes the work hard is that everything is shared. A step can only start when the steps before it have finished; one high-shear mixer may serve emulsions for half the plant's products; one certified operator may be the only person allowed to handle an allergen. A spreadsheet of orders shows none of this. When a unit goes down, the question is not just which step stops, but which orders slip, by how much, and whether the work can move somewhere else.

### What it helps with

The reference ontology connects orders to their steps, their steps to each other, and every step to the resources it holds, so the following questions have direct answers.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| Which steps decide how soon this order can finish? | Following the step-to-step dependencies through an order and summing durations along each chain gives the critical path, how close the other chains come to it, and how much slack the order's window leaves. |
| A mixer is going out of service. Which orders does that hold up? | Starting from the unit, the open steps booked on it during the outage lead along the dependencies to everything downstream in each order, with how late each step can start before its order misses its due time. |
| Can the work move to another unit? | Equipment classes say which other units can run the same step; the ones with no overlapping booked work are candidates to take it over. |
| Which capabilities rest on one machine or one person? | Classes that a step needs but that have a single member are single points of failure, ranked by how much open work depends on them. |
| Where do two steps compete for the same unit? | Comparing the time windows of steps booked on the same unit shows pairs that overlap, and which of them cannot both fit in their windows in either order. |
| What materials does the coming week's work need? | Summing material requirements of open steps over a window gives what to stage, how many orders need each material, and when it is first needed. |

## Ontology

The reference ontology centres on the segment requirement: one step of one order. Each belongs to an operations request, runs a process segment, may wait for other steps of the same request, and requires specific equipment, people and materials. Process segments name the equipment and personnel classes they need, and equipment and people are members of those classes. Names follow B2MML, with three additions: dependencies between the steps of one order, step durations in whole minutes, and a single resource class covering both equipment and personnel classes.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `OperationsRequest` | A request to carry out one piece of operations work within a time window — a production order, maintenance job, quality task or inventory task — broken into steps. |
| `SegmentRequirement` | One step of a request: a run of one process segment, with the window it must fit in, its duration, and the equipment, people and materials it uses. |
| `ProcessSegment` | A reusable step of the plant's operations, defined once and run many times, stating which classes of equipment and personnel any run of it needs. |
| `Equipment` | A specific piece of plant equipment that steps are scheduled on, such as a vessel, mixer, filling line, laboratory analyser or forklift. |
| `Person` | A member of the plant's staff who can be assigned to steps. |
| `Material` | A material definition — raw material, packaging, intermediate bulk, finished product or cleaning agent — identifying the kind of material, not a lot of it. |
| `ResourceClass` | A class of interchangeable resources: an equipment class such as all 2000 L mixers, or a personnel class such as allergen-certified dispensing operators. Any member of a class a step needs is qualified to run it. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `OperationsRequest` | `requestId` | String | Identifier of the request, unique across the schedule. |
| `OperationsRequest` | `description` | String | What is requested: for production, typically the product and quantity. |
| `OperationsRequest` | `operationsType` | String | Kind of work: Production, Maintenance, Quality, Inventory, Mixed or Other. |
| `OperationsRequest` | `priority` | Integer | Scheduling priority; 1 is the most urgent and larger numbers are less urgent. |
| `OperationsRequest` | `requestState` | String | Lifecycle state: Forecast, Released, Ready, Waiting, Running, Held, Suspended, Completed, Closed, Aborted, Cancelled or Other. |
| `OperationsRequest` | `startTime` | Date-time with time zone | Start of the window in which the work is to be done. |
| `OperationsRequest` | `endTime` | Date-time with time zone | Time by which the work is due to be finished. |
| `SegmentRequirement` | `segmentRequirementId` | String | Identifier of the step, unique across all requests. |
| `SegmentRequirement` | `earliestStartTime` | Date-time with time zone | Earliest time the step may start. Required. |
| `SegmentRequirement` | `latestEndTime` | Date-time with time zone | Latest time by which the step must finish. Required. |
| `SegmentRequirement` | `durationMinutes` | Integer | Planned working time in whole minutes, not counting waits. Required. |
| `SegmentRequirement` | `segmentState` | String | Execution state, with the same values as a request's state. Completed, Closed, Cancelled and Aborted steps no longer need their resources. |
| `ProcessSegment` | `processSegmentId` | String | Identifier of the process segment. |
| `ProcessSegment` | `description` | String | What the step does. |
| `ProcessSegment` | `operationsType` | String | Kind of work the step belongs to, with the same values as a request's. |
| `Equipment` | `equipmentId` | String | Identifier of the piece of equipment, usually its tag. |
| `Equipment` | `description` | String | Short description of the equipment. |
| `Equipment` | `equipmentLevel` | String | Level in the ISA-95 equipment hierarchy: Enterprise, Site, Area, ProcessCell, Unit, ProductionLine, ProductionUnit, WorkCell, StorageZone, StorageUnit, WorkCenter, WorkUnit, EquipmentModule, ControlModule or Other. |
| `Person` | `personId` | String | Identifier of the person in personnel records. |
| `Person` | `name` | String | The person's name. |
| `Material` | `materialId` | String | Identifier of the material definition. |
| `Material` | `description` | String | Name or short description of the material. |
| `ResourceClass` | `resourceClassId` | String | Identifier of the equipment or personnel class. |
| `ResourceClass` | `description` | String | What members of the class are or can do. |
| `ResourceClass` | `kind` | String | Whether the class groups equipment (EquipmentClass) or people (PersonnelClass). |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `HAS_SEGMENT_REQUIREMENT` | `OperationsRequest` → `SegmentRequirement` | A step the request needs carried out. Every request has at least one step; every step belongs to exactly one request. |
| `RUNS` | `SegmentRequirement` → `ProcessSegment` | The process segment the step is a run of. Every step runs exactly one; a process segment may be run by many steps or none. |
| `DEPENDS_ON` | `SegmentRequirement` → `SegmentRequirement` | Finish-to-start dependency within one request: the first step cannot start until the second has finished. A step may wait for several and be waited for by several; the dependencies of a request never loop. |
| `NEEDS` | `ProcessSegment` → `ResourceClass` | Every run of the process segment needs a member of the class. A process segment may need several classes; a class may be needed by many or none. |
| `MEMBER_OF` | `Equipment` → `ResourceClass` | The equipment belongs to an equipment class and can run any step that needs it. Equipment may belong to several classes, or none. |
| `MEMBER_OF` | `Person` → `ResourceClass` | The person belongs to a personnel class and is qualified for any step that needs it. A person may belong to several classes, or none. |
| `REQUIRES` | `SegmentRequirement` → `Equipment` | The specific equipment the step is booked on for its whole window. A step may need several units or none; a unit may be booked by many steps. |
| `REQUIRES` | `SegmentRequirement` → `Person` | The specific person assigned to the step for its whole window. A step may need several people; a person may be assigned to many steps. |
| `REQUIRES` | `SegmentRequirement` → `Material` | A material the step uses or yields, with how much and how. A step may need many materials or none; a material may be needed by many steps. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `REQUIRES` (to `Material`) | `quantity` | Float | Amount of the material for the step as a whole, in the stated unit. |
| `REQUIRES` (to `Material`) | `unitOfMeasure` | String | Unit the quantity is stated in, such as kg, L or ea (each). |
| `REQUIRES` (to `Material`) | `materialUse` | String | How the step uses the material: consumed as an input, used as a consumable, produced as an output (including by-products, co-products and yield), taken as a destructive, returned or retained sample, inventoried, or other. |
