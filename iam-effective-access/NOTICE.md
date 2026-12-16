# Source and license notice

The reference ontology in this package draws on two sources:

- **SCIM 2.0 core schema**, published by the IETF as RFC 7643, *System for Cross-domain Identity Management: Core Schema* (September 2015), at <https://www.rfc-editor.org/rfc/rfc7643>. The parts used are names from the schema representations in its Section 8.7.1, which are Code Components under the IETF Trust Legal Provisions (version 5.0, effective 25 March 2015, in effect when the RFC was published) and licensed under the Revised BSD License reproduced below. The RFC's prose is not licensed for adaptation, and none of it is used.
- **Cartography**, a Cloud Native Computing Foundation project, at <https://github.com/cartography-cncf/cartography>, release `0.145.0`, published under the Apache License, Version 2.0. Only the names of some of its node labels and relationship types are used, as aliases.

## What was taken from SCIM (RFC 7643), and how it was changed

- **Taken:** names from the JSON schema representations of the User resource, the Group resource and the Enterprise User extension (RFC 7643, Section 8.7.1): the resource names User and Group; the attribute names `id`, `userName`, `displayName`, `userType` and `active` on a user, with its multi-valued `groups`, `roles` and `entitlements`; `displayName` and `members` on a group, where a member may be a user or another group; and `department` from the Enterprise User extension. These became the `User` and `Group` labels, their `userId`, `groupId`, `userName`, `displayName`, `userType` and `department` properties, `MEMBER_OF` from a user or a group to a group, and the `Role` and `Permission` labels. `reference` fields link to the RFC sections that define each name.
- **Changed:** SCIM's JSON resources became labelled nodes with typed properties. The shared `id` attribute became a key per label (`userId`, `groupId`). Group membership, which SCIM records as a group's `members` and a user's derived `groups`, became one direction only, a `MEMBER_OF` relationship from member to group, holding direct membership only. A user's `roles` and `entitlements`, which SCIM carries as lists of values on the user, became `Role` and `Permission` nodes, joined by `ASSIGNED` (from a user or a group to a role) and `GRANTS` (from a role to a permission). The boolean `active` was replaced by a three-state `status` (active, disabled, departed). Every description was written for this package from the names and the structure; none paraphrases the RFC's text.
- **Added, not from SCIM:** the `Resource`, `Application` and `SoDRule` labels; the `source` of a group; the `action` of a permission; the `resourceType`, `sensitivity` and `legalEntity` of a resource; the `severity` of a rule; and the `ON`, `BELONGS_TO`, `COVERS` and `CONFLICTS_WITH` relationships.
- **Not taken:** the rest of the User schema (the structured `name`, `nickName`, `profileUrl`, `title`, `preferredLanguage`, `locale`, `timezone`, `password`, `emails`, `phoneNumbers`, `ims`, `photos`, `addresses` and `x509Certificates`); the rest of the Enterprise User extension (`employeeNumber`, `costCenter`, `organization`, `division` and `manager`); the common attributes `externalId` and `meta`; the attribute characteristics (mutability, returned, uniqueness, case sensitivity); the ServiceProviderConfig, ResourceType and Schema resources; and the SCIM protocol, which RFC 7644 defines.

The result is a simplification for demonstration, not SCIM itself, and it is not endorsed by the IETF, the IETF Trust or the RFC's authors. The sample data is synthetic and contains nothing from the RFC.

## What was taken from Cartography, and how it was changed

- **Taken:** names only, used as `aliases` so that an agent can recognise a database built by Cartography. Node labels: `UserAccount`, `UserGroup`, `PermissionRole` and `ThirdPartyApp` from its ontology module; `OktaUser`, `OktaGroup` and `OktaApplication`; `EntraUser`, `EntraGroup`, `EntraApplication` and `EntraRoleDefinition`; `KeycloakUser`, `KeycloakGroup` and `KeycloakRole`; `AWSUser`, `AWSGroup` and `AWSRole`. Relationship types: `MEMBER_OF_OKTA_GROUP`, `MEMBER_AWS_GROUP`, `SUBGROUP_OF` and `HAS_ROLE`.
- **Changed:** each name is attached as an alias to the label or relationship of this package that plays the same part; Cartography's own properties, directions and identifiers are not carried over.
- **Not taken:** Cartography's node and relationship definitions beyond their names, its properties, schema documentation, code and sync jobs.

The result is not endorsed by the Cartography project or the Cloud Native Computing Foundation.

The Neo4j effective access analysis use-case page (<https://neo4j.com/developer/industry-use-cases/agnostic/iam/access-and-authorization/effective-access-analysis/>) is a reference: some `reference` fields link to its data-model section, and a few aliases (`Identity`, `Entitlement`, `GRANTS_ROLE`, `ASSIGNED_ROLE`, `APPLIES_TO`) are names it uses. No text was copied from it.

## Copyright notices

### SCIM (RFC 7643)

The RFC was read from <https://www.rfc-editor.org/rfc/rfc7643.txt>. Its notice reads:

```text
Copyright (c) 2015 IETF Trust and the persons identified as the
document authors.  All rights reserved.
```

The Code Components used are attributed to IETF RFC 7643 as Section 4.d of the Trust Legal Provisions requests, and carry the licence below as Section 4.e requires. The RFC's own notice calls that licence the Simplified BSD License; the IETF Trust has since corrected the name to the Revised BSD License, and the text is unchanged.

### Cartography

The Cartography material was read from `cartography-cncf/cartography` at tag `0.145.0` (commit `3a2d79a4e3811b871cf3619c38da08c7c9a04b9a`): the `LICENSE` file, `README.md`, the documentation indexes for its ontology, Okta, Microsoft and Keycloak modules, and the Python files that define its ontology labels and its Okta, Microsoft Entra, Keycloak and AWS IAM nodes. The repository has no `NOTICE` file at that tag. Its `LICENSE` file carries:

```text
Copyright 2024 The Linux Foundation
```

## Revised BSD License (IETF Trust Legal Provisions, Section 4.c)

Applies to the Code Components taken from RFC 7643.

```text
Copyright (c) 2015 IETF Trust and the persons identified as authors of the
code. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

- Redistributions of source code must retain the above copyright notice,
  this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright notice,
  this list of conditions and the following disclaimer in the documentation
  and/or other materials provided with the distribution.

- Neither the name of Internet Society, IETF or IETF Trust, nor the names of
  specific contributors, may be used to endorse or promote products derived
  from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Apache License, Version 2.0

Applies to the names taken from Cartography. The full text of the licence, as distributed in the Cartography repository at the revision above:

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

   APPENDIX: How to apply the Apache License to your work.

      To apply the Apache License to your work, attach the following
      boilerplate notice, with the fields enclosed by brackets "{}"
      replaced with your own identifying information. (Don't include
      the brackets!)  The text should be enclosed in the appropriate
      comment syntax for the file format. We also recommend that a
      file or class name and description of purpose be included on the
      same "printed page" as the copyright notice for easier
      identification within third-party archives.

   Copyright 2024 The Linux Foundation

   Licensed under the Apache License, Version 2.0 (the "License");
   you may not use this file except in compliance with the License.
   You may obtain a copy of the License at

       http://www.apache.org/licenses/LICENSE-2.0

   Unless required by applicable law or agreed to in writing, software
   distributed under the License is distributed on an "AS IS" BASIS,
   WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
   See the License for the specific language governing permissions and
   limitations under the License.
```
