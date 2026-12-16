# Source and license notice

The reference ontology in this package is adapted from **B2MML (Business To Manufacturing Markup Language), version 0700**, MESA International's XML schemas implementing the ANSI/ISA-95 Enterprise-Control System Integration standards (IEC 62264), published at <https://github.com/MESAInternational/B2MML-BatchML> under the licence reproduced below.

The Business To Manufacturing Markup Language (B2MML) is used courtesy of MESA International.

## What was taken from B2MML, and how it was changed

- **Taken:** element and type names, and the structure connecting them, from the B2MML schemas: the operations request (ID, Description, StartTime, EndTime, OperationsType, Priority, RequestState, SegmentRequirement); the segment requirement of an operations request (ID, EarliestStartTime, LatestEndTime, ProcessSegmentID, SegmentState, PersonnelRequirement, EquipmentRequirement, MaterialRequirement); the process segment (ID, Description, OperationsType, PersonnelSegmentSpecification, EquipmentSegmentSpecification); equipment (ID, Description, EquipmentLevel, EquipmentClassID) and the equipment class (ID, Description); the person (ID, PersonName, PersonnelClassID) and the personnel class; the material definition (ID, Description); and, on a material requirement, MaterialUse, Quantity and UnitOfMeasure. The value lists of B2MML's request state, operations type, equipment level and material use types are taken as the allowed values of the matching properties. Descriptions were written for this package, and `reference` fields link to the element and type definitions in the schema files listed below.
- **Changed:** the XML types were flattened into labelled nodes, relationships and typed properties. A segment requirement's equipment, personnel and material requirements became `REQUIRES` relationships to the assigned unit, person or material, with the material's quantity, unit of measure and use carried on the relationship. A process segment's equipment and personnel specifications became `NEEDS` relationships to a class, and the class identifiers on equipment and people became `MEMBER_OF` relationships. Equipment classes and personnel classes were merged under one `ResourceClass` label told apart by a `kind` property. ProcessSegmentID became the `RUNS` relationship. B2MML's duration (an XML Schema duration) became `durationMinutes`, a whole number of minutes, and priority is read as a whole number with 1 the most urgent. Added, and not defined by B2MML in this form: `DEPENDS_ON` between the segment requirements of one operations request, as a finish-to-start dependency; `durationMinutes`; and `kind` on `ResourceClass`.
- **Not taken:** the operations schedule wrapper; hierarchy scope; versions and published and effective dates; segment and process segment parameters; physical assets and physical asset requirements; material classes, lots and sub-lots; spatial definitions and operational locations; equipment, personnel and material properties; test specifications; nested child requirements and child segments; process segment dependencies and their dependency codes, replaced by `DEPENDS_ON` between segment requirements; operations definitions and operations segments; operations capability; operations performance and segment responses; and the BatchML schemas.

No text from the ISA-95 standard documents was used. The result is a simplification for demonstration, not B2MML itself, and it is not endorsed by MESA International or by ISA. The sample data is synthetic and contains nothing from B2MML.

## Copyright notices

The B2MML files this package drew on carry these notices, as of the source revision used: `MESAInternational/B2MML-BatchML` tag `V7.00.00` (commit `6b051863c3e249a1c0d3db464d472795dcf854d9`).

| B2MML file | Notice |
| ---------- | ------ |
| `LICENSE` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-OperationsSchedule.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-ProcessSegment.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-Equipment.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-Personnel.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-Material.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |
| `Schema/B2MML-Common.xsd` | Copyright 2020 MESA International, Version 0700. All Rights Reserved. http://www.mesa.org |

Each schema file carries the licence below in its header, and states that it is based upon ANSI/ISA-95.00.02-2018 (Enterprise-Control System Integration Part 2: Object Model Attributes) and ANSI/ISA-95.00.05-2018 (Part 5: Business to Manufacturing Transactions).

## B2MML licence

Copyright 2020 MESA International, Version 0700
All Rights Reserved. http://www.mesa.org

This MESA International work (including specifications, documents,
software, and related items) referred to as the Business To
Manufacturing Markup Language (B2MML) is provided by the copyright
holders under the following license.

Permission to use, copy, modify, or redistribute this Work and its
documentation, with or without modification, for any purpose and
without fee or royalty is hereby granted provided MESA International
is acknowledged as the originator of this Work using the
following statement:

"The Business To Manufacturing Markup Language (B2MML) is used
courtesy of MESA International."

In no event shall MESA International, its members, or any
third party be liable for any costs, expenses, losses, damages or
injuries incurred by use of the Work or as a result of this
agreement.
