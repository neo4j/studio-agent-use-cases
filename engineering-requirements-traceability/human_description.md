# Engineering Traceability: Requirements to Test and Change

Follow the digital thread of a product from the needs of its customers and regulators, through the requirements derived from them, to the designs and parts that answer them and the tests that prove them — and see what a change or a failure reaches. Requirements, tests and change requests follow the OSLC lifecycle vocabularies published by OASIS Open.

## Overview

### Systems engineering, PLM and quality

A vehicle, an aircraft system or a medical device starts as a set of stakeholder needs: meet a safety regulation, deliver a promised level of performance, last a set service life. Systems engineers break each need down into system, subsystem and component requirements. Designers answer those requirements with design elements, which are built from parts. Test engineers write test cases that show each requirement is met, and run them again and again as the design matures. Change requests arrive throughout: an enhancement to a need, a defect from a failed test.

Each of these lives in a different tool — a requirements manager, a PLM system, a test manager, an issue tracker — and each team sees its own slice. Certification and quality engineers have to show the whole chain holds together.

The hard questions are about connections rather than individual records:

- If this requirement changes, which designs, parts and tests must be looked at again?
- Which requirements have no passing test anywhere below them?
- Which customer or regulatory needs does this failed test put at risk, and through which requirements?
- Which failing tests has nobody raised a change request against?
- Which pending change requests reach the most of the product?
- If this part changes supplier or goes obsolete, which needs could it affect?
- Which design work traces to no requirement at all?

### What it helps with

The reference ontology connects requirements, designs, parts, tests and changes in one network, so questions that cross tools become single questions.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| A requirement change is approved and its reach is unknown | Following derivations down from the requirement, then across to the design elements, parts and test cases attached anywhere below it, lists everything to reassess, with the trace route to each |
| Verification gaps hide behind a parent that looks tested | Checking every requirement's whole derivation tree for a test whose latest result passed finds requirements with no evidence, even when the requirement above them has passing tests of its own |
| A test fails late in a programme | Climbing from the requirements the test validates to the stakeholder needs at the top shows which needs are at risk and the chain of requirements in between |
| Failures go untracked | Comparing each test case's latest result with the change requests raised against it finds failures with no open change request, including those whose change request was closed while the test still fails |
| Change boards cannot see which changes are biggest | Counting the requirements, design elements, parts and test cases below each open change request ranks them by reach |
| A part change crosses subsystem boundaries | Climbing from a part through every design element it realises finds the stakeholder needs it serves, including those in other subsystems |
| Design work drifts from the requirements | Design elements that satisfy no requirement are listed with their parts, and with the other designs that share those parts |

## Ontology

The reference ontology centres on requirements. Each requirement may derive from one or more higher requirements, up to the stakeholder requirements at the top. Design elements satisfy requirements and are realised by parts. Test cases validate requirements, and every run of a test case produces a test result. Change requests affect requirements, and test results point to the change requests raised against them. Requirements, test cases, test results and change requests, and the links between them, take their terms from the OSLC Requirements Management, Quality Management and Change Management vocabularies; design elements, parts and the link between them are added.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Requirement` | A statement of need the product must meet, at any level: a stakeholder requirement recording a customer, user or regulatory need, or a system, subsystem or component requirement derived from a higher one. OSLC's Requirement. |
| `DesignElement` | An element of the product's design or architecture, such as a mechanical assembly, an electronic circuit or a software component, intended to satisfy requirements and built from parts. Added for this reference ontology. |
| `Part` | A procured or manufactured component, identified by its part number and not broken down further here. One part may serve several designs. Added for this reference ontology. |
| `TestCase` | A defined verification activity — a test, an analysis, an inspection or a demonstration — that shows whether the requirements it validates are met. OSLC's TestCase. |
| `TestResult` | The outcome of one run of a test case. The latest result says whether the test passes now. OSLC's TestResult. |
| `ChangeRequest` | A request to change the product or its requirements, or a report of a problem to fix: an engineering change, a defect, a task. Open until it is closed or verified. OSLC's ChangeRequest. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Requirement` | `requirementId` | String | The requirement's identifier in the requirements management tool, unchanged when its text is revised |
| `Requirement` | `title` | String | Short name of the requirement |
| `Requirement` | `description` | String | The requirement statement itself, normally one "shall" sentence with the measurable criterion verification must show is met |
| `Requirement` | `level` | String | Level in the hierarchy: stakeholder, system, subsystem or component. Added for this reference ontology. |
| `DesignElement` | `designElementId` | String | The design element's identifier in the design or modelling tool, stable across revisions |
| `DesignElement` | `name` | String | Name of the design element as engineers know it |
| `DesignElement` | `discipline` | String | Engineering discipline that owns it, such as mechanical, electrical or software |
| `Part` | `partId` | String | The part number in the engineering catalog, stable across revisions |
| `Part` | `description` | String | Name or specification of the part as it would appear on a drawing or in a catalog |
| `Part` | `cost` | Float | Purchase cost of one unit, in the catalog's base currency; zero for a software part |
| `Part` | `weight` | Float | Mass of one unit in kilograms; zero for a software part |
| `TestCase` | `testCaseId` | String | The test case's identifier in the test or quality management tool |
| `TestCase` | `title` | String | Short name of the test case |
| `TestCase` | `method` | String | Verification method: test, analysis, inspection or demonstration. Added for this reference ontology. |
| `TestResult` | `testResultId` | String | The result's identifier in the test or quality management tool |
| `TestResult` | `status` | String | Verdict of the run: passed, failed, blocked, inconclusive or error. Only passed counts as evidence that a requirement is met |
| `TestResult` | `executedAt` | Date and time with zone | When the run finished; the latest result is the one with the greatest value |
| `ChangeRequest` | `changeRequestId` | String | The change request's identifier in the change management tool |
| `ChangeRequest` | `title` | String | Short summary of the change or problem |
| `ChangeRequest` | `kind` | String | Kind of change request: Defect, Enhancement, Task, ReviewTask or ChangeNotice |
| `ChangeRequest` | `state` | String | Lifecycle state: approved, reviewed, inprogress, fixed, verified or closed; empty when not yet triaged. Open means anything but closed or verified |
| `ChangeRequest` | `priority` | String | Relative importance: High, Medium, Low, or PriorityUnassigned when deliberately left unset |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `DERIVES_FROM` | `Requirement` → `Requirement` | The first requirement was derived from the second and contributes to meeting it. A requirement may have several parents and many derived requirements; a stakeholder requirement has no parent. The chain is expected to have no loops. |
| `SATISFIES` | `DesignElement` → `Requirement` | The design element is intended to meet the requirement. Many to many; a design element with none has no requirement behind it. |
| `REALISED_BY` | `DesignElement` → `Part` | The part realises the design element, physically or as released software. Many to many. Added for this reference ontology. |
| `VALIDATES` | `TestCase` → `Requirement` | The test case provides evidence for the requirement; its latest passed result counts toward the requirement being verified. Many to many. |
| `REPORTS_ON` | `TestResult` → `TestCase` | The result records a run of the test case. Every result reports on exactly one test case; a test case has many results, or none if never run. |
| `AFFECTS` | `ChangeRequest` → `Requirement` | The change request proposes to change, or otherwise affects, the requirement, and so everything derived from, satisfying or validating it. Many to many. |
| `AFFECTED_BY` | `TestResult` → `ChangeRequest` | A change request, typically a defect, was raised against the result. A result may carry several; a change request may be linked from several results. |
