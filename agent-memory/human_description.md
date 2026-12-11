# Agent Memory

Store what AI agents hear, learn and do as one connected graph, so they recall context, reuse past work and stay auditable.

## Overview

### Teams building AI agents

Teams building AI agents, such as assistants for operations, support or software delivery, need those agents to remember across conversations: who asked for what, what they were told, which instructions still stand and what they did last time.

Memory gets hard as agents take on longer and more varied work:

- **Context limits.** A conversation window holds only so much, so most of what an agent knows has to be recalled from storage, and recall has to find what is relevant to the task in hand.
- **Stale and conflicting beliefs.** What was true last month may since have been corrected, and two people may have told an agent different things. An agent that cannot tell current from superseded, or settled from contested, acts on bad information.
- **No audit trail.** When a run goes wrong, someone has to work out which request started it, which beliefs it relied on, where those beliefs came from and what it then acted on.

Many teams keep conversation history, extracted facts and execution traces in separate stores. Each answers questions about itself; none answers a question that crosses them.

### What it helps with

The reference ontology keeps all of an agent's memory in one graph, so questions that span what was said, what was learned and what was done have direct answers.

| Problem | How the reference ontology helps |
| ------- | -------------------------------- |
| Nobody knows where an agent got a belief, or who told it | Every fact links to the message it was extracted from, and through it to the person and the conversation |
| An agent's view of the world at a past moment cannot be reconstructed | Facts and preferences carry validity periods, and each replaced fact links to its replacement, so what was believed at any instant can be read back with its history |
| Runs acted on information that was already out of date | A run's steps record which facts they recalled, so a stale or contested belief leads straight to the runs it affected |
| People told an agent different things and both versions are in memory | Conflicting facts are linked, each with its source, so the conflict can be shown and resolved |
| Memory has drifted from the system of record | Learned facts are kept apart from the records they describe, so the two can be compared directly |
| Names heard in conversation may be things already on record | Names not yet resolved are kept with proposed matches to recorded entities, and the messages that use each name, for a person to review |
| After a failure, the useful context is about neighbouring systems, not just the one that failed | Dependencies between grounding entities let recall widen from one thing to what it relies on, with the runs and incidents around them |
| Some tools fail more than others, but nobody knows where | Each step records its tool, outcome and duration, and what it acted on, so reliability can be compared by tool and by kind of target |
| An agent should know who to ask or who to involve | People whose messages mention a thing, or what it depends on, can be ranked, with whether their team owns it |
| A new task resembles past work, but nothing says which | Past runs can be compared by the things they acted on, without needing text embeddings |

### How the memory layers connect

The reference ontology has three memory layers, short-term (what was said), long-term (what was learned) and reasoning (what was done), plus an example operations domain that gives the memory something to be about. Every pair of layers is joined directly:

| Layers | Link | What it answers |
| ------ | ---- | --------------- |
| Short-term and long-term | A fact is extracted from a message; a person holds preferences | Where a belief came from; whose instruction a preference is |
| Short-term and reasoning | A run is initiated by a message | Which request started a run, and who asked |
| Short-term and the operations domain | Messages mention components; people belong to teams | What a conversation was about; who knows about what |
| Long-term and reasoning | A run's steps recalled facts | Which beliefs a run acted on; which runs a stale belief affected |
| Long-term and the operations domain | Facts are about components; preferences apply to components | What memory says about a thing; which instructions apply to it |
| Reasoning and the operations domain | Steps touched components and incidents | What a run acted on |

## Ontology

The reference ontology holds ten entities in four layers. Short-term memory holds people, their conversations with assistants and the messages in them. Long-term memory holds facts and preferences, each with a validity period. Reasoning memory holds agent runs and their steps. An example operations domain, of software components, the teams that own them and incidents, is the record the memory is about. Nine relationships cross between layers; the rest sit within one.

### Entities

| Entity | What it represents |
| ------ | ------------------ |
| `User` | Short-term memory: a person who talks with an agent, holds conversations and preferences, and belongs to one team |
| `Conversation` | Short-term memory: one exchange between a person and an assistant, holding its messages in order; each is handled by one assistant, though several may share one memory |
| `Message` | Short-term memory: one turn of a conversation, from the person, the assistant, the system prompt or a tool; the evidence the other layers point back to |
| `ReasoningTrace` | Reasoning memory: one agent run on a task, from the request that started it to its outcome |
| `ReasoningStep` | Reasoning memory: one step of a run, recorded as a single tool call |
| `Fact` | Long-term memory: something an agent learned, as a subject, predicate and object with a confidence and a validity period; a belief, not the record |
| `Preference` | Long-term memory: an instruction a person gave about how to work, which holds until withdrawn or replaced |
| `Component` | Example operations domain: a piece of software, such as a service, website, database or cache; either a catalogued component, which is the record, or a name heard in conversation and not yet resolved |
| `Team` | Example operations domain: a team that owns components and that people belong to; the point of contact when a component fails |
| `Incident` | Example operations domain: an unplanned disruption of service that affected one or more components |

### Properties

| Entity | Property | Type | What it holds |
| ------ | -------- | ---- | ------------- |
| `User` | `identifier` | String | Stable identifier of the person, assigned by the application hosting the assistant and unchanged across conversations and assistants |
| `User` | `name` | String | Display name of the person |
| `Conversation` | `id` | String | Unique identifier of the conversation |
| `Conversation` | `title` | String | Short title, as the assistant or the application set it |
| `Conversation` | `agent` | String | Identifier of the assistant that handled the conversation, recording which assistant heard what; an open set |
| `Conversation` | `created_at` | Zoned datetime | When the conversation started |
| `Message` | `id` | String | Unique identifier of the message |
| `Message` | `role` | String | Who produced it: `user` (the person), `assistant`, `system` (the system prompt) or `tool` (tool output relayed into the conversation) |
| `Message` | `content` | String | Text of the message, verbatim |
| `Message` | `timestamp` | Zoned datetime | When the message was said |
| `Message` | `index` | Integer | Position in its conversation, counting from 0 |
| `ReasoningTrace` | `id` | String | Unique identifier of the run |
| `ReasoningTrace` | `task` | String | The task the run set out to do, in its own words |
| `ReasoningTrace` | `success` | Boolean | Whether the run achieved its task |
| `ReasoningTrace` | `error_kind` | String | Why an unsuccessful run failed, as a short category such as timeout, no results, user aborted, tool error or wrong target; an open set, empty when the run succeeded |
| `ReasoningTrace` | `started_at` | Zoned datetime | When the run started; never before the message that initiated it |
| `ReasoningStep` | `id` | String | Unique identifier of the step |
| `ReasoningStep` | `step_number` | Integer | Position of the step in its run, counting from 1 |
| `ReasoningStep` | `action` | String | What the step did, naming what it acted on |
| `ReasoningStep` | `tool_name` | String | Name of the tool the step called, as registered with the assistant |
| `ReasoningStep` | `status` | String | How the tool call ended: `pending` (not yet finished), `success`, `failure` (the tool ran and reported failure), `error` (the call raised an error), `timeout` or `cancelled` |
| `ReasoningStep` | `duration_ms` | Integer | Wall-clock duration of the tool call, in milliseconds |
| `Fact` | `id` | String | Unique identifier of the fact |
| `Fact` | `subject` | String | Name of what the statement is about, as stated |
| `Fact` | `predicate` | String | The relation asserted, as a short verb phrase such as depends on, owned by, runs on or primary region; an open set |
| `Fact` | `object` | String | The value or thing the subject is related to, as stated |
| `Fact` | `confidence` | Float | The extractor's confidence, from 0 to 1, that the statement was made in its source message; not the probability that it is true |
| `Fact` | `valid_from` | Zoned datetime | Start of the period the fact is treated as holding |
| `Fact` | `valid_until` | Zoned datetime | End of that period, set when the fact is superseded or expires and empty while it holds; a superseded fact's end equals its successor's start |
| `Preference` | `id` | String | Unique identifier of the preference |
| `Preference` | `category` | String | Kind of preference, such as paging, change management, communication or tooling; an open set |
| `Preference` | `preference` | String | The instruction, in plain words |
| `Preference` | `valid_from` | Zoned datetime | When the preference took effect |
| `Preference` | `valid_until` | Zoned datetime | When it was withdrawn or replaced; empty while it holds |
| `Component` | `componentId` | String | Identifier in Backstage entity-reference form (kind, namespace and name, lower case): the catalogue's namespace for a catalogued component, a separate namespace for a name heard in conversation |
| `Component` | `name` | String | The catalogue name, or for a name heard in conversation, the name as it was said |
| `Component` | `type` | String | Kind of software, such as service, website, worker, database, cache, queue or search index; an open set, empty for a name heard in conversation |
| `Component` | `criticality` | String | How much harm its failure would do, as rated by its owning team: `critical`, `high`, `medium` or `low`; empty for a name heard in conversation |
| `Component` | `source` | String | Where it comes from: `catalog` (the software catalogue) or `extracted` (heard in conversation and not yet resolved) |
| `Team` | `teamId` | String | Identifier in Backstage entity-reference form |
| `Team` | `name` | String | Name of the team |
| `Incident` | `incidentId` | String | Identifier in the incident tracker |
| `Incident` | `title` | String | Short title of the incident |
| `Incident` | `severity` | String | Severity set by the incident process, from `SEV1` (most severe) through `SEV2` and `SEV3` to `SEV4` (least) |
| `Incident` | `opened_at` | Zoned datetime | When the incident was opened |
| `Incident` | `resolved_at` | Zoned datetime | When it was resolved; empty while it is open |

### Relationships

| Relationship | Direction | What it means |
| ------------ | --------- | ------------- |
| `HAS_CONVERSATION` | `User` → `Conversation` | A conversation the person held with an assistant. Every conversation belongs to exactly one person; a person has one or more. |
| `HAS_MESSAGE` | `Conversation` → `Message` | One of the conversation's messages. Every message belongs to exactly one conversation; a conversation has one or more. |
| `INITIATED_BY` | `ReasoningTrace` → `Message` | Crosses reasoning and short-term memory: the message whose request started the run, and through it who asked. A run has at most one; a message may start any number of runs. |
| `HAS_STEP` | `ReasoningTrace` → `ReasoningStep` | One of the run's steps. Every step belongs to exactly one run. |
| `TOUCHED` | `ReasoningStep` → `Component` | Crosses reasoning memory and the operations domain: the step acted on the component, such as reading its logs, restarting it or deploying it. Many to many. |
| `TOUCHED` | `ReasoningStep` → `Incident` | Crosses reasoning memory and the operations domain: the step acted on the incident record, such as adding to its timeline. Many to many. |
| `RECALLED` | `ReasoningStep` → `Fact` | Crosses reasoning and long-term memory: the step read the fact from memory and acted on it. Many to many. An addition to the neo4j-agent-memory library's design, which does not record it. |
| `MENTIONS` | `Message` → `Component` | Crosses short-term memory and the operations domain: the message names the component. Many to many. |
| `EXTRACTED_FROM` | `Fact` → `Message` | Crosses long-term and short-term memory: the message the fact was learned from. Every fact has exactly one; a message may yield any number of facts. |
| `ABOUT` | `Fact` → `Component` | Crosses long-term memory and the operations domain: the component the fact describes. A fact is about at most one component. |
| `SUPERSEDED_BY` | `Fact` → `Fact` | The newer fact that replaced this one. A fact is replaced by at most one and replaces at most one, so versions form a chain. |
| `CONTRADICTS` | `Fact` → `Fact` | An earlier fact this one conflicts with, such as a second value where only one can hold. Many to many; the conflict is open while both hold. |
| `HAS_PREFERENCE` | `User` → `Preference` | Crosses short-term and long-term memory: the person who gave the preference. Every preference belongs to exactly one person. |
| `APPLIES_TO` | `Preference` → `Component` | Crosses long-term memory and the operations domain: the component the preference is about. At most one, or none when the preference covers the person's work in general. |
| `SAME_AS` | `Component` → `Component` | A proposal from entity resolution that two components are the same thing, usually a name heard in conversation pointing at the catalogued component it may be. Many to many. |
| `DEPENDS_ON` | `Component` → `Component` | The first component needs the second to function; a failure of the second can stop the first unless the dependency is a failover. Many to many. |
| `OWNED_BY` | `Component` → `Team` | The team accountable for the component: exactly one for a catalogued component, none for a name heard in conversation. |
| `MEMBER_OF` | `User` → `Team` | Crosses short-term memory and the operations domain: the team the person belongs to. Every person belongs to exactly one team. |
| `AFFECTED` | `Incident` → `Component` | A component the incident disrupted. Every incident affected one or more. |

### Relationship properties

| Relationship | Property | Type | What it holds |
| ------------ | -------- | ---- | ------------- |
| `SAME_AS` | `confidence` | Float | The entity resolver's match score, from 0 to 1 |
| `SAME_AS` | `status` | String | Review state of the proposal: `pending` (not yet reviewed), `confirmed`, `rejected` or `auto_consolidated` (merged automatically on a high match score) |
| `DEPENDS_ON` | `mode` | String | `primary` if the first component relies on the second in normal operation, `failover` if only as a standby it switches to when its primary is unavailable |
