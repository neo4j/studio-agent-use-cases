# Source and license notice

The reference ontology and the public part of the sample data in this package are adapted from two knowledge bases published by **The MITRE Corporation**:

- **MITRE ATT&CK® Enterprise, version 20.1**, from <https://github.com/mitre-attack/attack-stix-data> (tag `v20.1`, `enterprise-attack/enterprise-attack-20.1.json`), used under the ATT&CK Terms of Use reproduced below.
- **MITRE D3FEND™, version 1.6.0**, from <https://github.com/d3fend/d3fend-ontology> (tag `1.6.0`, `src/ontology/d3fend-protege.ttl`), released under the MIT License reproduced below and subject to D3FEND's terms of use.

## What was taken from ATT&CK and D3FEND, and how it was changed

- **Taken:** from ATT&CK, the concepts the reference ontology is organised around — tactic, technique and sub-technique, group, campaign, software (malware and tool), mitigation and detection strategy — with their identifiers, names, aliases, platforms, the sub-technique flag, tactic short names, campaign first- and last-seen dates, and the platforms and data component names of each detection strategy's analytics; and the `uses`, `subtechnique-of`, `mitigates`, `detects` and `attributed-to` relationships between them. From D3FEND, defensive techniques with their identifiers, names and defensive tactic; digital artifacts and their subclass hierarchy; the relations by which offensive techniques and defensive techniques act on artifacts, with D3FEND's verb for each; the direct `restricts` relation; and the `related` links from ATT&CK mitigations to defensive techniques. Element descriptions paraphrase the ATT&CK and D3FEND definitions, and `reference` fields link to MITRE's published ATT&CK object definitions (the `attack-data-model` pages) and to the D3FEND IRIs used. The bundled sample data reproduces this content, unedited apart from the changes below.
- **Changed:** ATT&CK's STIX objects and D3FEND's ontology classes were flattened into labelled nodes, relationships and typed properties. ATT&CK techniques and D3FEND's offensive-technique classes became one `Technique` node, and ATT&CK and D3FEND mitigations one `Mitigation` node, joined on the ATT&CK identifier. STIX lists (platforms, aliases, data component names) became strings separated by `|`; a detection strategy's platforms and data components are the union of its analytics'. ATT&CK kill-chain phases became an `ACHIEVES` relationship to the tactic, and first- and last-seen dates zoned date-times. D3FEND's many action properties became a single `ACTS_ON` relationship carrying the verb as `action`; artifact subclassing became `SUBTYPE_OF`; each defensive technique's tactic, inherited down D3FEND's technique hierarchy, became a property; the mitigation `related` links became `MAPS_TO`. One D3FEND identifier with a leading space in the source was trimmed. Four things were added that neither standard defines: a priority flag on groups, a deployed flag on detection strategies, and the organisation's security controls with their mapping to defensive techniques — all synthetic in the sample data.
- **Not taken:** ATT&CK Mobile and ICS; revoked and deprecated objects; ATT&CK's descriptions, procedure examples, citations and external references; analytics, data components, data sources and log sources as entities of their own; matrices, identities and marking definitions. From D3FEND: the defensive-technique hierarchy, defensive tactics as entities, offensive-technique classes outside ATT&CK Enterprise, D3FEND's own offensive-technique hierarchy (ATT&CK's sub-technique links are used instead), artifacts no Enterprise technique or defensive technique acts on (other than as broader types), weaknesses, sensors, platforms, product mappings, references, and every mapping to SPARTA or ATLAS content, which carry their own terms.

The result is a simplification for demonstration, not ATT&CK or D3FEND themselves, and it is not endorsed by The MITRE Corporation or the NSA. The organisation's controls, detection deployment and priority groups in the sample data are synthetic and contain nothing from either source.

## Copyright notices

The source files this package drew on carry these notices, as of the versions above.

| Source | Notice |
| ------ | ------ |
| ATT&CK, `LICENSE.txt` at tag `v20.1` | © 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation. |
| D3FEND, `LICENSE.md` at tag `1.6.0` | Copyright (c) 2022 The MITRE Corporation |
| D3FEND, ontology header of `d3fend-protege.ttl` at tag `1.6.0` | Use of the D3FEND Knowledge Graph, and the associated references from this ontology are subject to the Terms of Use. D3FEND is funded by the National Security Agency (NSA) Cybersecurity Directorate and managed by the National Security Engineering Center (NSEC) which is operated by The MITRE Corporation. D3FEND™ and the D3FEND logo are trademarks of The MITRE Corporation. This software was produced for the U.S. Government under Basic Contract No. W56KGU-18-D0004, and is subject to the Rights in Noncommercial Computer Software and Noncommercial Computer Software Documentation Clause 252.227-7014 (FEB 2012) Copyright 2022 The MITRE Corporation. |

ATT&CK® is a registered trademark of The MITRE Corporation.

## ATT&CK Terms of Use

From `LICENSE.txt` at tag `v20.1` of `mitre-attack/attack-stix-data`; the full terms are at <https://attack.mitre.org/resources/legal-and-branding/terms-of-use/>.

The MITRE Corporation (MITRE) hereby grants you a non-exclusive, royalty-free license to use ATT&CK® for research,
development, and commercial purposes. Any copy you make for such purposes is authorized provided that you reproduce
MITRE's copyright designation and this license in any such copy.

"© 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation."

Disclaimers

MITRE does not claim ATT&CK enumerates all possibilities for the types of actions and behaviors documented as part
of its adversary model and framework of techniques. Using the information contained within ATT&CK to address or cover
full categories of techniques will not guarantee full defensive coverage as there may be undisclosed techniques or
variations on existing techniques not documented by ATT&CK.

ALL DOCUMENTS AND THE INFORMATION CONTAINED THEREIN ARE PROVIDED ON AN "AS IS" BASIS AND THE CONTRIBUTOR, THE
ORGANIZATION HE/SHE REPRESENTS OR IS SPONSORED BY (IF ANY), THE MITRE CORPORATION, ITS BOARD OF TRUSTEES, OFFICERS,
AGENTS, AND EMPLOYEES, DISCLAIM ALL WARRANTIES, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTY THAT
THE USE OF THE INFORMATION THEREIN WILL NOT INFRINGE ANY RIGHTS OR ANY IMPLIED WARRANTIES OF MERCHANTABILITY OR
FITNESS FOR A PARTICULAR PURPOSE.

## MIT License (D3FEND)

From `LICENSE.md` at tag `1.6.0` of `d3fend/d3fend-ontology`.

MIT License

Copyright (c) 2022 The MITRE Corporation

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
