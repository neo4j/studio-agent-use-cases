# Digital Forensics: Evidence Provenance and Chain of Custody

Show how every exhibit was derived from the device it came from, who handled it with which tool version, under what authority, and where the chain of custody breaks — built on the CASE cyber-investigation ontology and the Unified Cyber Ontology (UCO).

## Overview

### Digital forensics and investigations

A digital exhibit rarely comes straight off a seized device. A phone or laptop is seized under a warrant, handed between officers and examiners, imaged in a laboratory, and the image is checked against its hash. Files are then carved from unallocated space, databases and logs are parsed into readable records, and an examiner combines the results into a report. Each step is carried out by a named person with a particular version of a particular tool, and each should be written up in a custody record.

Law-enforcement cyber units, corporate incident response teams and e-discovery practitioners all work this way, and all must be able to explain it later to a court, a regulator or opposing counsel.

The hard questions are about the chain, not the individual records:

- Which actions, people and tools lie between the seized device and this exhibit?
- Was every step on that route recorded, and was every one taken while a warrant, court order or consent was in force?
- If a seizure is ruled unlawful, or an image found corrupt, which exhibits were derived from it?
- When a tool version is found faulty, which exhibits did it touch, directly or through later steps, and need re-examination?

Case-management and laboratory systems hold the pieces — the actions, the custody log, the warrants, the tool inventory — but the answers appear only when those pieces are followed as a connected chain. CASE, an open community standard built on UCO, was created to describe exactly that chain so it can be exchanged between tools and agencies.

### What it helps with

The reference ontology links every item to the action that produced it and every action to its inputs, people, tools, records and authorities, so questions that span many steps become single questions.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| An examiner must explain in a statement or in court how an exhibit was produced | Walking back from the exhibit's items through each producing action and its inputs reaches the seized item, with the person and tool version behind every step |
| A defence challenge asks whether the chain of custody is complete | Every action on every exhibit's route is checked for a custody record and for an authority in force at the time, and each gap is listed with the exhibits it affects |
| A late acquisition or an unlawful seizure puts derived evidence at risk | Following derivation forwards from one item lists every exhibit that descends from it, and how many steps away |
| A forensic tool release is found to have a defect | Starting from that tool version, the exhibits its actions produced, and everything derived from them, are listed as direct or downstream exposure |
| A case review needs the custody history of one device | Every action that produced or handled the item is listed in time order, with who did it, which tools, the record made and whether an authority covered it |
| A laboratory needs to know which tool versions are in use and where | Each tool version is counted by actions, investigations and items produced |

## Ontology

The reference ontology centres on investigative actions. Each action belongs to one investigation, is performed by one person, may use tool versions, takes items as input and may produce new items; linking each item to the action that produced it, and that action to its inputs, forms the derivation chain from a seized device to every exhibit. Each action has a custody record, which documents the items involved and carries an exhibit number when they are presented as an exhibit.

Investigations hold the authorities, with their time windows, under which actions may be taken, and the people involved and their roles.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `Investigation` | A forensic inquiry into an alleged offence, a security incident or a reported concern, grouping its actions, authorities and people. CASE's Investigation. |
| `Authorization` | A legal or organisational permission to take investigative actions — a search warrant, court order, consent or internal sign-off — in force between a start and an end time. CASE's Authorization. |
| `InvestigativeAction` | One step taken on evidence: seizing, handing over, imaging, hash-checking, carving, parsing or analysing. CASE's InvestigativeAction, a UCO Action. |
| `Evidence` | An item handled in an investigation: a seized device or storage medium, an image of it, or a file, record or report derived from it. Its kind is one of UCO's observable-object classes. |
| `ProvenanceRecord` | The custody record made for one action, documenting the items it produced or handled; it is an exhibit when it carries an exhibit number. CASE's ProvenanceRecord. |
| `Tool` | One released version of a forensic software tool, such as a disk imager, mobile extractor, hash verifier, file carver or artefact parser. UCO's Tool. |
| `Person` | A natural person who takes part in investigations as investigator, examiner, attorney or subject. UCO's Person. |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `Investigation` | `investigationId` | String | Unique identifier of the investigation, stable for its whole life |
| `Investigation` | `name` | String | Name given to the investigation, such as an operation name or case title |
| `Investigation` | `investigationForm` | String | What sort of inquiry it is: a case, an incident or suspicious activity, or another form |
| `Investigation` | `investigationStatus` | String | Where it stands, usually open or closed |
| `Investigation` | `focus` | String | The alleged offence or incident type it concerns |
| `Investigation` | `startTime` | Date and time | When it was opened |
| `Investigation` | `endTime` | Date and time | When it was closed; empty while open |
| `Authorization` | `authorizationId` | String | Unique identifier of the authorisation record |
| `Authorization` | `authorizationIdentifier` | String | The reference the issuing body gives it, such as a warrant number |
| `Authorization` | `authorizationType` | String | Kind of authority, such as search warrant, court order, production order, consent or management authorisation |
| `Authorization` | `startTime` | Date and time | When it comes into force |
| `Authorization` | `endTime` | Date and time | When it lapses; empty when it has no fixed end |
| `InvestigativeAction` | `actionId` | String | Unique identifier of the action |
| `InvestigativeAction` | `actionType` | String | What the action did: seize, transfer, acquire, verify, carve, parse or analyse, or another verb |
| `InvestigativeAction` | `actionStatus` | String | Outcome, such as success or failure |
| `InvestigativeAction` | `startTime` | Date and time | When it began; the moment compared with authorisation windows |
| `InvestigativeAction` | `endTime` | Date and time | When it finished |
| `Evidence` | `evidenceId` | String | Unique identifier of the item |
| `Evidence` | `name` | String | Short readable label, such as a device description or file name |
| `Evidence` | `kind` | String | The item's type, as the name of a UCO observable-object class, such as laptop, smartphone, storage medium, image or recovered object |
| `Evidence` | `serialNumber` | String | Manufacturer's serial number of a physical device; empty for derived items |
| `Evidence` | `hashMethod` | String | The hash algorithm used, such as SHA-256 or MD5; empty when no hash was taken |
| `Evidence` | `hashValue` | String | The hash of the item's content in hexadecimal; a later hash that differs shows the content changed |
| `Evidence` | `sizeInBytes` | Integer | Size of the content in bytes; empty for physical devices |
| `ProvenanceRecord` | `provenanceRecordId` | String | Unique identifier of the record |
| `ProvenanceRecord` | `exhibitNumber` | String | Number under which the items are presented as an exhibit, unique within the investigation; empty on records that are not exhibits |
| `ProvenanceRecord` | `rootExhibitNumber` | String | Exhibit number of the original seized item the documented items descend from; empty on the seized item's own record and where items descend from several seized items |
| `Tool` | `toolId` | String | Unique identifier of the tool version |
| `Tool` | `name` | String | Product name, shared by all versions |
| `Tool` | `version` | String | Version string as the vendor publishes it |
| `Tool` | `toolType` | String | What the tool does, such as disk imager, file carver or artefact parser |
| `Tool` | `kind` | String | UCO's tool class: a general tool, an analytic tool, a configured tool, a defensive tool or a malicious tool |
| `Person` | `personId` | String | Unique identifier of the person |
| `Person` | `name` | String | Full name; not unique |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `AUTHORIZED_BY` | `Investigation` → `Authorization` | An authority issued for the investigation. Each authority belongs to exactly one investigation; an investigation may hold several or none. |
| `INVOLVES` | `Investigation` → `Person` | A person taking part in the investigation, with their role. A person may take part in many investigations. |
| `INCLUDES` | `Investigation` → `InvestigativeAction` | An action taken under the investigation. Each action belongs to exactly one investigation. |
| `PERFORMED_BY` | `InvestigativeAction` → `Person` | The person who carried out the action. Every action has exactly one. |
| `USED` | `InvestigativeAction` → `Tool` | A tool version the action ran. An action may use several or none. |
| `ACTED_ON` | `InvestigativeAction` → `Evidence` | An item the action took as input, such as the device imaged or the item handed over. A seizure acts on nothing. |
| `PRODUCED` | `InvestigativeAction` → `Evidence` | An item the action created or brought into custody. Each item is produced by at most one action; a hand-over or hash check produces nothing. |
| `RECORDED_IN` | `InvestigativeAction` → `ProvenanceRecord` | The custody record made for the action. Each record covers exactly one action; an action without one is a gap in the chain of custody. |
| `DOCUMENTS` | `ProvenanceRecord` → `Evidence` | An item the record covers. Every record covers at least one item; an item appears in a record for each action that produced or handled it. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `INVOLVES` | `role` | String | The part the person plays: investigator, examiner, attorney or subject, or another role |
