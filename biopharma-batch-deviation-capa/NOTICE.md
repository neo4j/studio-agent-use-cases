# Source and license notice

The reference ontology in this package is adapted from the **Biopharma ontologies of the Industrial Ontologies Foundry (IOF)**, release 202603, and the IOF Core terms they build on, published at <https://spec.industrialontologies.org/portal/release/202603/about.html> (source repository <https://github.com/iofoundry/ontology>) under the MIT License.

## What was taken from IOF, and how it was changed

- **Taken:** the concepts the reference ontology is organised around (batch run and its identification, recipe and the general, site, master and control recipe levels, recipe operation occurrence, piece of equipment, material and its roles as raw material, production consumable, process intermediate material and material product, enterprise resource planning code, the biopharma parameter classifications from process parameter to critical quality attribute and key performance indicator, lower-side and upper-side limit values, deviation event, deviation event classifier, deviation root-cause description, CAPA plan specification and CAPA effectiveness check), the relations prescribed by, has input, has specified output and has process parameter, and IOF's class labels for manufacturing process types and biopharma equipment classes, used as the values of `kind` where one fits. Element descriptions paraphrase IOF's definitions in the package's own words, and `reference` fields link to the IOF terms used.
- **Changed:** IOF's classes and relations, which rest on the Basic Formal Ontology (BFO), were flattened into eight labelled nodes, their relationships and typed properties. Class hierarchies for manufacturing process types, equipment classes, material roles, parameter classifications and recipe levels became `kind` properties carrying IOF's labels. Identification and code patterns became identifier properties. A measurement became one `HAS_PARAMETER` relationship carrying the measured value and an in-limit flag; limit value expressions became a lower and an upper limit on the attribute. The deviation classifier became a `type` property, the root-cause description a `ROOT_CAUSE` relationship from the deviation to the equipment, material lot or attribute it names, and the effectiveness check a boolean on the CAPA. Added, and not defined by IOF as such: impact links between attributes, the batch or step a deviation is raised on, the deviations a CAPA addresses and the steps and equipment it applies to, the steps of a batch and the equipment each step uses, batch disposition status, deviation severity, CAPA status and its open and close timestamps, recipe product and version, step sequence, and the unit of an attribute as a UCUM code.
- **Not taken:** much of IOF Biopharma — the manufacturing system organisation (site, area, process cell and unit hierarchy), recipe procedural levels below the operation, monitoring, sampling and control-strategy plans, procurement and storage records beyond the item code (certificates, expiry and first-use times), target, setpoint, proven acceptable, normal operating, alert, action and control limit ranges, and the deviation management processes (containment, investigation, impact assessment and their reports, and the split of a CAPA into corrective and preventive actions). IOF's deviation management module is marked Provisional in release 202603; the other modules used are marked Released.

The result is a simplification for demonstration, not IOF Biopharma itself, and it is not endorsed by the Industrial Ontologies Foundry or the Open Applications Group. The sample data is synthetic and contains nothing from IOF.

## Copyright notices

The IOF files this package drew on carry these notices, as of the source revision used: `iofoundry/ontology` branch `releases/202603` at commit `0c5af080dba16489db1b5c7a432a34222524c6e9`.

| IOF file | Maturity | Notice |
| -------- | -------- | ------ |
| `core/Core.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/Recipe.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/RecipeProceduralOccurrenceClassificationUtility.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaEquipment.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaManufacturingExecution.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaMaterial.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaMaterialProcurementAndStorage.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaParameter.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/TargetsLimitsRanges.rdf` | Released | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |
| `biopharma/BiopharmaDeviationManagement.rdf` | Provisional | Copyright (c) 2022, 2023, 2024, 2025, 2026 Open Applications Group |

Each of these files declares the MIT License (<http://opensource.org/licenses/MIT>). The repository's license file carries: Copyright (c) 2022 Industrial Ontologies Foundry.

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
