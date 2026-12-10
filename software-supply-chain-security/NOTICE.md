# Source and license notice

The reference ontology in this package adapts vocabulary from three open standards for describing software components, their dependencies and their vulnerabilities:

- **CycloneDX** version 1.7, the bill-of-materials standard of the OWASP Foundation, published at <https://github.com/CycloneDX/specification> under the Apache License 2.0.
- **OSV schema** (Open Source Vulnerability format) version 1.9.3, from the OSV Schema Authors under the OpenSSF, published at <https://github.com/ossf/osv-schema> under the Apache License 2.0.
- **SPDX** (System Package Data Exchange) version 3.0.1, from the SPDX project, published at <https://github.com/spdx/spdx-3-model> under the Community Specification License 1.0. Only relationship type names were taken, as aliases.

## What was taken from each standard, and how it was changed

- **Taken from CycloneDX 1.7:** the component as the unit a bill of materials lists, identified by its package URL and version; the application a bill of materials describes; the dependency graph, in which a component depends on other components; the component scope values (required, optional, excluded); licence identification by SPDX licence identifier and name, with the declared and concluded acknowledgement values; the vulnerability rating's severity values (critical, high, medium, low, info, none, unknown) and numeric score; and the link from a vulnerability to the components it affects. `reference` fields link to the CycloneDX 1.7 JSON documentation for each concept.
- **Taken from the OSV schema 1.9.3:** the advisory identifier written as a database prefix and an entry id, with the `x_` prefix for a local database, which the synthetic advisory ids use; the advisory's summary and published time; an affected package identified by ecosystem, name and versionless package URL; the ecosystem names `npm`, `PyPI` and `Maven`; and the fixed version, from a range's `fixed` event. The field names and values are those of the schema file `validation/schema.json`; `reference` fields link to the OSV documentation site.
- **Taken from SPDX 3.0.1:** four relationship type names, used only as aliases on relationships: `hasAssociatedVulnerability` (on `AFFECTED_BY`), `hasDeclaredLicense` and `hasConcludedLicense` (on `LICENSED_UNDER`), and `hasOutput` (on `PRODUCED`). No SPDX class, property, definition or IRI was used.
- **Changed:** the documents' nested JSON structures became labelled nodes, relationships and typed properties. A component became two nodes, a release-independent package and a package version, joined by `VERSION_OF`. CycloneDX's component scope moved onto the `DEPENDS_ON` relationship, so that one version can be installed by one application and excluded by another, with a missing scope read as required. An application's direct dependencies and a version's own dependencies became one relationship type, `DEPENDS_ON`, in two entries. The licence acknowledgement became a property of `LICENSED_UNDER`, so a version can carry a declared and a concluded licence side by side. A vulnerability's rating was reduced to one severity and one score, and the affected range to one fixed version per affected package version. All descriptions were written for this package; none is copied from the standards.
- **Added (in none of the three standards in this form):** the maintainer account, its `MAINTAINS` relationship to a package and its multi-factor authentication flag; the build record with its platform, signed flag and finish time, and `PRODUCED`; a copyleft level on each licence (none, weak, strong, network); an application's criticality tier and business unit; and a version's release time.
- **Not taken:** most of each standard. From CycloneDX: services, formulation, compositions, annotations, hashes, external references, suppliers and authors, pedigree, evidence, licence expressions and licensing details, cryptographic and machine-learning properties, attestations, and most of the vulnerability object (sources, CWEs, analysis, recommendations, proof of concept, affected version ranges). From OSV: `modified`, `withdrawn`, `aliases`, `related`, `upstream`, `details`, `severity` vectors, `references`, `credits`, `database_specific` and `ecosystem_specific` data, and version ranges other than the fixed event. From SPDX: everything but the four relationship type names.

The result is a simplification for demonstration, not CycloneDX, OSV or SPDX itself, and it is not endorsed by the OWASP Foundation, the OpenSSF, the OSV Schema Authors, the Linux Foundation or the SPDX project. The sample data is synthetic and contains nothing from these standards beyond the vocabulary listed above.

## Copyright notices

The standards were read at these pinned revisions:

| Standard | Source and revision | Notice |
| -------- | ------------------- | ------ |
| CycloneDX 1.7 | `CycloneDX/specification`, tag `1.7`, commit `4b3f59453366e27c8073fd24e98bf21ef8892c8e` (21 October 2025) | `LICENSE`: Copyright OWASP Foundation. `README.md`: CycloneDX Specification is Copyright (c) OWASP Foundation. All Rights Reserved. Permission to modify and redistribute is granted under the terms of the Apache License 2.0. The repository has no `NOTICE` file at this tag. |
| OSV schema 1.9.3 | `ossf/osv-schema`, tag `v1.9.3`, commit `256a65fdbe5568298ccc66ebe785d8a411d4e96f` (30 November 2026) | Source files: Copyright 2021 OSV Schema Authors, licensed under the Apache License 2.0. The repository has no `NOTICE` file at this tag. Its charter also states that the project's documentation is made available under the Creative Commons Attribution 4.0 International License; this notice attributes the OSV Schema Authors and links the documentation at <https://ossf.github.io/osv-schema/>. |
| SPDX 3.0.1 | `spdx/spdx-3-model`, tag `3.0.1`, commit `a745f63e8643d5ae0f0851fcfa6836085308f80b` (12 December 2024) | Model files: `SPDX-License-Identifier: Community-Spec-1.0`. The licence text itself is Copyright 2020 Joint Development Foundation, licensed under the Creative Commons Attribution 4.0 International License. |

## Community Specification License 1.0: attribution and disclaimer

Attribution, as section 1.2 of the licence requires: the relationship type names listed above are taken from the System Package Data Exchange (SPDX) specification, version 3.0.1, developed by the SPDX project and retrieved from <https://github.com/spdx/spdx-3-model> at tag `3.0.1`.

Section 8.1 of the licence, as it applies to the SPDX specification:

> IN ALL OTHER RESPECTS ITS CONTRIBUTIONS ARE PROVIDED "AS IS." The entire risk as to implementing or otherwise using the Contribution or the Specification is assumed by the implementer and user. Except as stated herein, CONTRIBUTOR AND LICENSEE EXPRESSLY DISCLAIM ANY WARRANTIES (EXPRESS, IMPLIED, OR OTHERWISE), INCLUDING IMPLIED WARRANTIES OF MERCHANTABILITY, NON-INFRINGEMENT, FITNESS FOR A PARTICULAR PURPOSE, CONDITIONS OF QUALITY, OR TITLE, RELATED TO THE CONTRIBUTION OR THE SPECIFICATION.  IN NO EVENT WILL ANY PARTY BE LIABLE TO ANY OTHER PARTY FOR LOST PROFITS OR ANY FORM OF INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES OF ANY CHARACTER FROM ANY CAUSES OF ACTION OF ANY KIND WITH RESPECT TO THIS AGREEMENT, WHETHER BASED ON BREACH OF CONTRACT, TORT (INCLUDING NEGLIGENCE), OR OTHERWISE, AND WHETHER OR NOT THE OTHER PARTY HAS BEEN ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

The quoted text is from the Community Specification License 1.0, Copyright 2020 Joint Development Foundation, licensed under the Creative Commons Attribution 4.0 International License, <https://creativecommons.org/licenses/by/4.0/>.

## Apache License 2.0

The CycloneDX and OSV schema material is used under the following licence.

```text
                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS
```
