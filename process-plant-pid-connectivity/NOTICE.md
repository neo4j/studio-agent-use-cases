# Source and license notice

The reference ontology in this package is adapted from the **DEXPI Specification 2.0.1**, the information model for exchanging piping and instrumentation diagrams (P&IDs) between engineering tools, provided by the DEXPI Initiative (DEXPI e.V.) at <https://dexpi.org/> and in the repository <https://gitlab.com/dexpi/Specification>, under the Creative Commons Attribution 4.0 International License (CC BY 4.0).

## What was taken from DEXPI, and how it was changed

- **Taken:** the concepts the reference ontology is organised around and their DEXPI class and attribute names: process equipment and its tag name and description; the nozzle and its sub-tag name; piping components; the piping network segment with its segment number, fluid code, nominal diameter, piping class code and flow direction; the piping network system's line number; the piping connection; pipe off-page connectors and their reference by drawing number and connector number; process instrumentation functions with their number, category, functions and location; the instrumentation loop function and its number; plant structure items and their identification code and name; and drawing metadata (drawing number, drawing name, revision number). The allowed values of the class properties are DEXPI's concrete class names: 99 process equipment classes, 56 piping component classes and the two off-page connector classes for flow in and flow out, four nozzle classes, five instrumentation function classes and eight plant structure classes; the flow direction and location values are DEXPI enumeration literals. Every `reference` field links to the DEXPI 2.0.1 HTML specification page for the concept used. Element descriptions are written for this package and do not reproduce the specification's text.
- **Changed:** DEXPI's class model was flattened into labelled nodes, relationships and string properties. Class hierarchies became a `kind` property holding the concrete class name. The piping network system was folded into a line number on each segment. Piping connections, which DEXPI makes between the piping nodes of each item, became one `FLOWS_TO` relationship between the items. Off-page connectors were folded into the piping component node, and a `FLOWS_TO` relationship was added from each flow-out connector to the flow-in connector that continues the line, where DEXPI records only a connector reference by number. A signal-generating function's sensing location became `MEASURES_WITH` (an in-line component) or `LOCATED_ON` (a nozzle or segment); the operated valve reference became `OPERATES`; signal-generating and actuating functions join their loop directly rather than through the instrumentation function that composes them. Drawing placement (`SHOWN_ON`), the plant section a drawing covers (`COVERS`) and assignment to plant structure (`LOCATED_IN`, `PART_OF`) became relationships. Nominal diameters became text in the form "DN" plus millimetres, and identifiers were added to every node for import. Tag, function and line numbering conventions follow common practice, not DEXPI.
- **Not taken:** the diagram graphics (shapes, positions, labels, line styles) and the exchange format; physical quantities with units, design and operating conditions, and materials; equipment internals and sub-structure; signal lines, signal connections and the actuating and sensing systems beyond the link to the measured or operated item; the DEXPI process model; custom attributes; and the many attributes of each class not listed above.

The result is a simplification for demonstration, not the DEXPI Specification itself, and it is not endorsed by the DEXPI Initiative or DEXPI e.V. The sample data is synthetic and contains nothing from DEXPI.

## Copyright notices

The DEXPI files this package drew on carry these notices, as of the source revision used: `dexpi/Specification` tag `V2.0.1`, commit `eef0f0c6e8edfe84582e7a45d109c396bdc544f8` (30 September 2026).

| Source | Notice |
| ------ | ------ |
| `src/documentation/index.rst` (licence statement) | This specification is provided by the DEXPI Initiative under the terms of the Creative Commons Attribution 4.0 International License (CC BY 4.0). |
| `src/documentation/conf.py` (documentation build) | Copyright 2026, DEXPI; author DEXPI e.V. |
| <https://dexpi.org/specification/2.0.1/html/> (published HTML specification) | © Copyright 2026, DEXPI. |

## Creative Commons Attribution 4.0 International

- **Title:** DEXPI Specification 2.0.1
- **Author:** DEXPI e.V. (the DEXPI Initiative)
- **Source:** <https://dexpi.org/specification/2.0.1/html/> and <https://gitlab.com/dexpi/Specification>, tag `V2.0.1`
- **Licence:** Creative Commons Attribution 4.0 International (CC BY 4.0), <https://creativecommons.org/licenses/by/4.0/>; legal code at <https://creativecommons.org/licenses/by/4.0/legalcode>
- **Changes:** this is an adapted work. Selected classes, attributes and associations of the specification were simplified into a property-graph reference ontology, with relationships added, renamed and flattened as described under "Changed" above, and with new descriptions written for this package. The adaptation was made for Neo4j solution packages and is not endorsed by the licensor.
