# Identity and Access: Effective Access and Separation of Duties

A reference ontology for identity governance that resolves users, nested groups, roles and permissions across identity providers and applications into what each person can actually do, why they can do it, and where their access breaks a separation-of-duties rule.

## Overview

### Identity governance

Identity governance and administration (IGA) teams decide who gets access to what, prove to auditors that the decisions were right, and take access away when people move or leave. They work alongside IAM engineers, who run the directories and identity providers, and internal audit, which tests that controls such as separation of duties actually hold.

Access is rarely granted to a person directly. It is granted to a group or a role, groups sit inside other groups, and the same person may belong to groups in a corporate directory, a cloud identity provider and several applications at once. Over years, project groups outlive their projects, teams nest each other's groups for convenience, and leavers keep memberships nobody remembered.

What makes the work hard:

- **Effective access is hidden.** No single directory screen shows everything a person can do once every nested group and role is followed to the end.
- **Access has more than one route.** Removing a person from one group often changes nothing, because the same permission reaches them another way.
- **Conflicts span systems.** A separation-of-duties breach, such as one person able to both create and approve a payment, usually arises from two grants that look harmless on their own.

### What it helps with

The reference ontology follows the user, group, role and entitlement concepts of SCIM 2.0 (RFC 7643), the IETF standard for exchanging identity data between systems, and adds the resources, applications, sensitivity levels, account status and separation-of-duties rules that governance needs.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| What can this person actually do? | Follows direct role assignments and every level of group nesting through to the permissions and resources a person holds, with the sensitivity of each resource |
| Why does this person have this access? | Shows every route by which a person holds one permission — direct, through one group, or through a chain of nested groups — so a reviewer can see which route to cut |
| Which leavers still have access? | Finds disabled or departed accounts that still hold confidential or restricted access through any route |
| Who will a role change affect? | Walks back from a role through its assignments and nested groups to every person who holds it, before a permission is added or removed |
| Who breaks a separation-of-duties rule? | Finds people who hold both permissions of a forbidden pair, by any route, within the legal entity where the rule applies |
| Where does group nesting loop? | Finds groups that end up inside themselves, which silently give every member the access of every group in the loop |

## Ontology

The reference ontology centres on the chain from a person to what they can touch: a user belongs to groups, groups belong to other groups, a role is assigned to a user or a group, a role grants permissions, and each permission is one action on one resource inside an application. Separation-of-duties rules sit beside the chain, naming the permissions they constrain and the pairs no one person may hold together.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `User` | An account a person signs in with, as an identity provider or directory records it; the subject whose effective access is analysed |
| `Group` | A named set of users, other groups, or both, kept in a directory, identity provider or application and used to grant access to all its members at once; groups can nest |
| `Role` | A named bundle of permissions assigned as a unit to a user or a group, covering application roles and business roles |
| `Permission` | The right to perform one action on one resource, such as approving vendor payments for one legal entity; the unit in which access is reviewed and conflicts are stated |
| `Resource` | Anything access is granted to inside an application — a data set, a transaction type, a database, a code repository, an environment — with its sensitivity |
| `Application` | A business application or platform whose resources access is granted to |
| `SoDRule` | A separation-of-duties rule: a named policy that no one person may hold certain permissions together |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `User` | `userId` | STRING | Stable identifier assigned by the identity provider; never reused or changed on rename |
| `User` | `userName` | STRING | The sign-in name, unique within its identity provider; required |
| `User` | `displayName` | STRING | The name to show for the user |
| `User` | `userType` | STRING | How the person relates to the organisation, such as employee or contractor, in the organisation's own terms |
| `User` | `department` | STRING | The department the person works in; descriptive only, since access comes from groups and roles |
| `User` | `status` | STRING | Account lifecycle state: `active`, `disabled` (sign-in blocked, person still with the organisation) or `departed` (person has left); a disabled or departed user should hold no access |
| `Group` | `groupId` | STRING | Stable identifier assigned by the system that keeps the group |
| `Group` | `displayName` | STRING | The group's name, not guaranteed unique across systems; required |
| `Group` | `source` | STRING | The system where the group is defined and its membership managed — the corporate directory, a cloud identity provider or one application |
| `Role` | `roleId` | STRING | Stable identifier of the role in the system that defines it |
| `Role` | `name` | STRING | The role's name; required |
| `Permission` | `permissionId` | STRING | Stable identifier of the permission |
| `Permission` | `name` | STRING | The permission's name, conventionally the resource and the action; required |
| `Permission` | `action` | STRING | The operation allowed on the resource, such as read, update, create, approve, post, admin, merge or deploy |
| `Resource` | `resourceId` | STRING | Stable identifier of the resource |
| `Resource` | `name` | STRING | The resource's name; required |
| `Resource` | `resourceType` | STRING | The kind of resource, such as a data set, transaction, database, repository or environment |
| `Resource` | `sensitivity` | STRING | Information classification, from least to most sensitive: `public`, `internal`, `confidential`, `restricted` |
| `Resource` | `legalEntity` | STRING | Company code of the legal entity whose records the resource holds; empty when the resource is not scoped to one entity |
| `Application` | `applicationId` | STRING | Identifier of the application in the portfolio or governance catalogue |
| `Application` | `name` | STRING | The application's business name; required |
| `SoDRule` | `ruleId` | STRING | Stable identifier of the rule |
| `SoDRule` | `name` | STRING | A statement of the conflict the rule forbids; required |
| `SoDRule` | `severity` | STRING | How serious a breach is, for ranking remediation: `low`, `medium`, `high` or `critical` |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `MEMBER_OF` | `User` → `Group` | The user is a direct member of the group. Membership gained through nesting is derived by following further `MEMBER_OF` links. A user may belong to many groups or none |
| `MEMBER_OF` | `Group` → `Group` | The inner group is nested in the outer one, so its members also receive what the outer group is assigned. Nesting should never loop back to its start |
| `ASSIGNED` | `User` → `Role` | The role is assigned to the user directly, outside any group — typically an exception or a temporary grant |
| `ASSIGNED` | `Group` → `Role` | The role is assigned to the group, so every member, direct or through nesting, holds its permissions |
| `GRANTS` | `Role` → `Permission` | The role includes the permission. A permission may be granted by many roles, or by none |
| `ON` | `Permission` → `Resource` | The resource the permission acts on. Every permission is on exactly one resource |
| `BELONGS_TO` | `Resource` → `Application` | The application that holds the resource. Every resource belongs to exactly one application |
| `COVERS` | `SoDRule` → `Permission` | A permission the rule constrains. Every rule covers at least two permissions |
| `CONFLICTS_WITH` | `Permission` → `Permission` | Two permissions one person must not hold together. Recorded once per pair, usually from the permission that starts a transaction to the one that approves it, and read in either direction; where a rule applies within one legal entity, only permissions of the same entity are linked |
