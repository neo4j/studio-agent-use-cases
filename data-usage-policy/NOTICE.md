# Source and license notice

The reference ontology in this package is adapted from **ODRL 2.2**, the Open Digital Rights Language, published by the World Wide Web Consortium (W3C) as two Recommendations of 15 February 2018 — the ODRL Information Model 2.2 (<https://www.w3.org/TR/2018/REC-odrl-model-20180215/>) and ODRL Vocabulary & Expression 2.2 (<https://www.w3.org/TR/2018/REC-odrl-vocab-20180215/>) — under the W3C Software and Document License (2015 version), reproduced in full below.

## What was taken from ODRL, and how it was changed

- **Taken:** the concepts the reference ontology is organised around — policy and its subclasses (set, offer, agreement, and the common-vocabulary assertion, privacy, request and ticket); rule and its subclasses permission, prohibition and duty; obligation as a duty held by a policy; asset and asset collection; party and party collection; the target, assigner and assignee relations; part-of for asset and party collections; policy inheritance; the conflict strategies perm, prohibit and invalid; duty as a pre-condition of a permission, remedy of a prohibition and consequence of a duty; constraint with its left operand, operator, right operand and unit, used as a rule condition or as a refinement; the core operators; and the action and left-operand term names used as values. Every `reference` in the reference ontology is a section or term anchor in one of the two Recommendations.
- **Changed:** ODRL's classes and properties were flattened into labelled nodes, relationships and typed properties, with one label per node and each subclass held in a `kind` property; the `uid` of each policy, rule, asset, party and constraint became that label's identifier property; the `permission`, `prohibition` and `obligation` properties became a single `HAS_RULE` relationship; `partOf` became `PART_OF` for assets and `MEMBER_OF` for parties; `refinement` became a `HAS_REFINEMENT` relationship whose `appliesTo` property records whether it narrows the action, the target collection or the assignee collection; right operands are held as text; a rule's own assignee is taken to override a policy-level assignee, where ODRL's compact-policy expansion would add both; inherited rules are reached by walking `INHERITS_FROM` rather than copied into each policy; `name`, `assetType` and `partyType` were added for data-governance use, and are not ODRL properties. All descriptions are written for this package.
- **Not taken:** ODRL profiles and the `profile` property; policy metadata; logical constraints and their operands; `rightOperandReference`, `dataType` and `status`; the `source` property and rule-specific collections; policy-level targets and actions and rule-level assigners; the `hasPolicy`, `assigneeOf` and `assignerOf` properties; the `output` relation and the common-vocabulary party functions; the `includedIn` and `implies` action hierarchy; the JSON-LD serialisation; and ODRL's validation and evaluation processing.

The result is a simplification for demonstration, not ODRL itself, and it is not endorsed by W3C. The sample data is synthetic and contains nothing from the Recommendations beyond ODRL term names used as values.

## Copyright notices

Notice of changes:

This software or document includes material copied from or derived from ODRL Information Model 2.2 (https://www.w3.org/TR/2018/REC-odrl-model-20180215/) and ODRL Vocabulary & Expression 2.2 (https://www.w3.org/TR/2018/REC-odrl-vocab-20180215/). Copyright © 2018 W3C® (MIT, ERCIM, Keio, Beihang).

Both Recommendations carry this notice:

> [Copyright](https://www.w3.org/Consortium/Legal/ipr-notice#Copyright) © 2018 [W3C](https://www.w3.org/)® ([MIT](https://www.csail.mit.edu/), [ERCIM](https://www.ercim.eu/), [Keio](https://www.keio.ac.jp/), [Beihang](http://ev.buaa.edu.cn/)). W3C [liability](https://www.w3.org/Consortium/Legal/ipr-notice#Legal_Disclaimer), [trademark](https://www.w3.org/Consortium/Legal/ipr-notice#W3C_Trademarks) and [permissive document license](https://www.w3.org/Consortium/Legal/2015/copyright-software-and-document) rules apply.

## W3C Software and Document Notice and License

The license the Recommendations link to, <https://www.w3.org/Consortium/Legal/2015/copyright-software-and-document>, published as <https://www.w3.org/copyright/software-license-2015/>:

This work is being provided by the copyright holders under the following license.

### License

By obtaining and/or copying this work, you (the licensee) agree that you have read, understood, and will comply with the following terms and conditions.

Permission to copy, modify, and distribute this work, with or without modification, for any purpose and without fee or royalty is hereby granted, provided that you include the following on ALL copies of the work or portions thereof, including modifications:

- The full text of this NOTICE in a location viewable to users of the redistributed or derivative work.
- Any pre-existing intellectual property disclaimers, notices, or terms and conditions. If none exist, the W3C Software and Document Short Notice should be included.
- Notice of any changes or modifications, through a copyright statement on the new code or document such as "This software or document includes material copied from or derived from [title and URI of the W3C document]. Copyright © [YEAR] W3C® (MIT, ERCIM, Keio, Beihang)."

### Disclaimers

THIS WORK IS PROVIDED "AS IS," AND COPYRIGHT HOLDERS MAKE NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO, WARRANTIES OF MERCHANTABILITY OR FITNESS FOR ANY PARTICULAR PURPOSE OR THAT THE USE OF THE SOFTWARE OR DOCUMENT WILL NOT INFRINGE ANY THIRD PARTY PATENTS, COPYRIGHTS, TRADEMARKS OR OTHER RIGHTS.

COPYRIGHT HOLDERS WILL NOT BE LIABLE FOR ANY DIRECT, INDIRECT, SPECIAL OR CONSEQUENTIAL DAMAGES ARISING OUT OF ANY USE OF THE SOFTWARE OR DOCUMENT.

The name and trademarks of copyright holders may NOT be used in advertising or publicity pertaining to the work without specific, written prior permission. Title to copyright in this work will at all times remain with copyright holders.
