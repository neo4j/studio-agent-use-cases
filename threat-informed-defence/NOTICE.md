# Source and license notice

The reference ontology and the public part of the sample data in this package are adapted from a knowledge base published by **The MITRE Corporation**:

- **MITRE ATT&CK® Enterprise, version 20.1**, from <https://github.com/mitre-attack/attack-stix-data> (tag `v20.1`, `enterprise-attack/enterprise-attack-20.1.json`), used under the ATT&CK Terms of Use reproduced below.

## What was taken from ATT&CK, and how it was changed

- **Taken:** the concepts the reference ontology is organised around — tactic, technique and sub-technique, group, campaign, software (malware and tool), mitigation and detection strategy — with their identifiers, names, aliases, platforms, the sub-technique flag, tactic short names, campaign first- and last-seen dates, and the platforms and data component names of each detection strategy's analytics; and the `uses`, `subtechnique-of`, `mitigates`, `detects` and `attributed-to` relationships between them. Element descriptions paraphrase ATT&CK's definitions, and `reference` fields link to MITRE's published ATT&CK object definitions (the `attack-data-model` pages). The bundled sample data reproduces this content, unedited apart from the changes below.
- **Changed:** ATT&CK's STIX objects were flattened into labelled nodes, relationships and typed properties. STIX lists (platforms, aliases, data component names) became strings separated by `|`; a detection strategy's platforms and data components are the union of its analytics'. A technique's kill-chain phases became an `ACHIEVES` relationship to the tactic, and campaign first- and last-seen dates zoned date-times. Four things were added that ATT&CK does not define: a priority flag on groups, a deployed flag on detection strategies, and the organisation's security controls with an `IMPLEMENTS` relationship to the ATT&CK mitigations they put into practice — all synthetic in the sample data.
- **Not taken:** ATT&CK Mobile and ICS; revoked and deprecated objects; ATT&CK's descriptions, procedure examples, citations and external references; analytics, data components, data sources and log sources as entities of their own; assets and the `targets` relationship; matrices, identities and marking definitions. MITRE D3FEND was considered and excluded: its repository licence and the terms in its ontology file disagree, so its licence is not certain enough to adapt and redistribute it here. Nothing from D3FEND is used.

The result is a simplification for demonstration, not ATT&CK itself, and it is not endorsed by The MITRE Corporation. The organisation's controls, detection deployment and priority groups in the sample data are synthetic and contain nothing from ATT&CK.

## Copyright notice

The source file this package drew on carries this notice, as of the version above.

| Source | Notice |
| ------ | ------ |
| ATT&CK, `LICENSE.txt` at tag `v20.1` | © 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation. |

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
