# Source and license notice

The reference ontology in this package is adapted from the **Industrial Ontology Foundry (IOF) Core Ontology, Supply Chain Ontology and Certification Ontology, release 202603**, published by the Industrial Ontology Foundry at <https://spec.industrialontologies.org/portal/release/202603/supplychain.html> and <https://github.com/iofoundry/ontology> under the MIT License.

## What was taken from IOF, and how it was changed

- **Taken:** the concepts the reference ontology is organised around, and their definitions as the basis for this package's own descriptions:
  - from the Core Ontology: organization and organization identifier; the agent roles manufacturer, supplier and service provider; material product, assembly, material component and raw material; design specification and requirement specification; the "component part of at some time" relation between items and the "prescribed by" relation between an item and its specification;
  - from the Supply Chain Ontology: facility, with factory, storage facility and distribution center; geospatial site and geospatial location; global location number; material trade item; shipment, ship-from location and ship-to location; the "holds" relation for custody; the agent roles carrier, freight forwarder, distributor, wholesaler and retailer;
  - from the Certification Ontology: certificate, certifying body, "has certificate" and "certificate granted by".

  Element descriptions paraphrase IOF's definitions in plain language, and `reference` fields in `ONTOLOGY.json` link to the IOF concepts used.
- **Changed:**
  - IOF's OWL classes and object properties, built on the Basic Formal Ontology, were flattened into labelled nodes, relationships and typed properties.
  - IOF expresses supply through processes — planned and manufacturing processes with participants, inputs and outputs, and roles such as supplier and customer. That was flattened to a standing `SUPPLIES` relationship from an organisation to the item it supplies, and a `PRODUCES` relationship from a facility to the items made there. Shipments are kept as nodes, as the event layer that records what actually moved between facilities.
  - Agent roles, facility types, item types and specification types became values of a `kind` property on one label each (`Organization`, `Facility`, `Item`, `Specification`), not separate labels. Design and requirement specifications share one label.
  - An organisation's operation of a facility became an `OPERATES` relationship. A design specification's demand that suppliers be certified became a `REQUIRES` relationship between specifications, and a certificate's subject a `CERTIFIES_AGAINST` relationship to a requirement specification; IOF expresses neither as a direct relation.
  - Geospatial sites became `Location` nodes in a containment hierarchy (`PART_OF`), and a facility's geospatial location a `LOCATED_AT` relationship.
  - Properties were added that IOF does not define as such: `tier` and `share` on `SUPPLIES`; `validFrom` and `validUntil` on `Certificate`; `isSanctioned` and `kind` on `Location`; `unitOfMeasure` and `productFamily` on `Item`; `shippedDate` and `deliveredDate` on `Shipment`; and `quantity` on `COMPONENT_OF` and `CARRIES`.
- **Not taken:** most of the three ontologies — the Basic Formal Ontology upper layer and IOF's process, role, function and capability constructs; plans, plan specifications and objectives; the supply chain's order, purchase and sales processes, transport and logistics processes, and the inventory and lot constructs; persons and groups of persons; the attesting process, attesting agents and certificate-granting process of the Certification Ontology; and every module outside Core, Supply Chain and Certification.

The result is a simplification for demonstration, not IOF itself, and it is not endorsed by the Industrial Ontology Foundry or the Open Applications Group. The sample data is synthetic and contains nothing from IOF.

## Copyright notices

The IOF files this package drew on carry these notices, as of release 202603 (`iofoundry/ontology`, branch `releases/202603`):

| IOF file | Version IRI | Notice |
| -------- | ----------- | ------ |
| `core/Core.rdf` | `https://spec.industrialontologies.org/ontology/202603/core/Core/` | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `supplychain/SupplyChain.rdf` | `https://spec.industrialontologies.org/ontology/202603/supplychain/SupplyChain/` | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `certification/Certification.rdf` | `https://spec.industrialontologies.org/ontology/202603/certification/Certification/` | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |

Each file declares the MIT License (`http://opensource.org/licenses/MIT`). The repository's `LICENSE` file, reproduced below, carries: Copyright (c) 2022 Industrial Ontologies Foundry.

## MIT License

Copyright (c) 2022 Industrial Ontologies Foundry

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
