FILTERING AND SORTING

  The "datasource query" command supports advanced filtering and
  multi-key sorting. Filters narrow results to pages matching specific
  conditions. Sorts control the order of results.

QUICK START

  Filter pages where Status equals "Done":

    ntn datasource query my-source --where 'Status:eq:Done'

  Sort by name alphabetically:

    ntn datasource query my-source --sort 'Name:asc'

  Combine both:

    ntn datasource query my-source \
      --where 'Status:neq:Done' --sort 'Due:asc'

THE --where FLAG

  Syntax: --where 'PROPERTY:OPERATOR' or --where 'PROPERTY:OPERATOR:VALUE'

  The property name must match a column in the data source exactly
  (case-sensitive). The CLI fetches the schema automatically and
  selects the correct filter type based on the property's type.

  The flag is repeatable. Each --where adds another condition:

    ntn datasource query my-source \
      --where 'Priority:eq:High' \
      --where 'Status:neq:Done'

OPERATORS BY PROPERTY TYPE

  The available operators depend on the property type. An unrecognized
  operator token (e.g. "equals" instead of "eq", or "is_not_empty"
  instead of "not_empty") is rejected with the full list of valid
  tokens. An operator that is recognized but not valid for the target
  property type produces a clear per-type error message.

  Text properties (title, rich_text, url, email, phone_number):

    eq:VALUE            Exact match
    neq:VALUE           Not equal
    contains:VALUE      Substring match
    not_contains:VALUE  Substring exclusion
    starts_with:VALUE   Prefix match
    ends_with:VALUE     Suffix match
    empty               Has no value
    not_empty           Has a value

    Examples:
      --where 'Name:contains:meeting'
      --where 'Name:starts_with:Q1'
      --where 'Email:not_empty'

  Number properties:

    eq:VALUE            Equal
    neq:VALUE           Not equal
    gt:VALUE            Greater than
    gte:VALUE           Greater than or equal
    lt:VALUE            Less than
    lte:VALUE           Less than or equal
    empty               Has no value
    not_empty           Has a value

    Examples:
      --where 'Score:gt:80'
      --where 'Score:lte:100'
      --where 'Budget:eq:42.5'

  Select and status properties:

    eq:VALUE            Equals the option name
    neq:VALUE           Does not equal the option name
    empty               No option selected
    not_empty           Any option selected

    Examples:
      --where 'Priority:eq:High'
      --where 'Status:neq:Done'
      --where 'Category:empty'

  Multi-select properties:

    contains:VALUE      Includes the option
    not_contains:VALUE  Does not include the option
    empty               No options selected
    not_empty           At least one option selected

    Examples:
      --where 'Tags:contains:urgent'
      --where 'Tags:not_contains:archived'

  Date properties (date, created_time, last_edited_time):

    eq:VALUE            Equals date (ISO 8601)
    before:VALUE        Before date
    after:VALUE         After date
    on_or_before:VALUE  On or before date
    on_or_after:VALUE   On or after date
    empty               Has no date
    not_empty           Has a date
    past_week           Within the past week
    past_month          Within the past month
    past_year           Within the past year
    this_week           Within the current week
    next_week           Within the next week
    next_month          Within the next month
    next_year           Within the next year

    Date values use ISO 8601 format: YYYY-MM-DD or
    YYYY-MM-DDTHH:MM:SSZ.

    Examples:
      --where 'Due:before:2026-04-01'
      --where 'Due:on_or_after:2026-01-01'
      --where 'Due:past_week'
      --where 'Due:this_week'

  Checkbox properties:

    eq:true             Checked
    eq:false            Unchecked
    neq:true            Not checked (same as eq:false)
    neq:false           Checked (same as eq:true)

    Examples:
      --where 'Active:eq:true'
      --where 'Archived:eq:false'

  People properties (people, created_by, last_edited_by):

    contains:UUID       Contains the user (by user UUID)
    not_contains:UUID   Does not contain the user
    empty               No people assigned
    not_empty           At least one person assigned

    Examples:
      --where 'Assignee:not_empty'
      --where 'Assignee:contains:a1b2c3d4-...'

  Relation properties:

    contains:UUID       Contains the related page
    not_contains:UUID   Does not contain the related page
    empty               No relations
    not_empty           At least one relation

  Files properties:

    empty               No files attached
    not_empty           Has files attached

  Unique ID properties:

    eq:NUMBER           Equals
    neq:NUMBER          Not equal
    gt:NUMBER           Greater than
    gte:NUMBER          Greater than or equal
    lt:NUMBER           Less than
    lte:NUMBER          Less than or equal

    Examples:
      --where 'TaskId:gt:100'
      --where 'TaskId:eq:42'

COMPOUND LOGIC (AND / OR)

  By default, multiple filters are combined with AND logic: a page
  must match ALL conditions to appear in results.

    ntn datasource query my-source \
      --where 'Priority:eq:High' --where 'Status:neq:Done'

  This returns pages where Priority is High AND Status is not Done.

  Use --filter-logic or to switch to OR logic: a page matches if
  ANY condition is true.

    ntn datasource query my-source \
      --where 'Status:eq:Done' --where 'Status:eq:Archived' \
      --filter-logic or

  This returns pages where Status is Done OR Archived.

  The logic applies to all filters, including legacy --filter and
  --filter-status flags when mixed with --where:

    ntn datasource query my-source \
      --filter-status "In Progress" --where 'Priority:eq:High'

GROUPED FILTERS FROM JSON

  Use --filter-json FILE for nested AND/OR groups or modeled conditions
  beyond --where, including formulas and rollups. The UTF-8 file contains
  the filter object itself, without a top-level "filter" wrapper or query
  fields. For Status is Proposed AND (A is checked OR B is checked), save:

    {
      "and": [
        {"property": "Status", "status": {"equals": "Proposed"}},
        {"or": [
          {"property": "A", "checkbox": {"equals": true}},
          {"property": "B", "checkbox": {"equals": true}}
        ]}
      ]
    }

  Then query with a file, or read the same JSON from stdin using -:

    ntn datasource query my-source --filter-json filter.json --json
    cat filter.json | ntn datasource query my-source --filter-json - --json
    ntn datasource query my-source --filter-json filter.json --sort 'Name:asc' --limit 2

  Property names or IDs and values are JSON strings; commas, colons,
  and spaces need no special CLI delimiter escaping. At most two compound
  levels are allowed: an outer and/or with inner and/or groups and leaves.
  Empty groups, malformed or unsupported conditions, and fields that
  would be discarded are rejected locally with a JSON path such as
  $.and[1].or[0].checkbox. Raw filters are not checked against the schema
  locally; the server validates property names/IDs and types.

  --filter-json cannot be combined with --where, --filter, --filter-status,
  or an explicitly supplied --filter-logic (including and). Sorting,
  --limit, human/JSON output, and database aliases remain available.

  Unlimited queries without explicit sorts can safely continue through
  result windows with an outer AND containing an OR. A top-level OR or
  explicit sort uses cursor pagination; if Notion reports an incomplete
  unlimited query, ntn exits nonzero instead of printing partial results.
  Use --limit for an intentionally bounded result.


SORTING

  Use --sort to control result order. The format is PROPERTY:asc
  or PROPERTY:desc.

    ntn datasource query my-source --sort 'Name:asc'
    ntn datasource query my-source --sort 'Due:desc'

  The flag is repeatable. The first --sort is the primary sort key,
  the second is the tiebreaker, and so on:

    ntn datasource query my-source \
      --sort 'Priority:desc' --sort 'Name:asc'

  This sorts by Priority descending first, then by Name ascending
  for pages with the same priority.

  Timestamp sorts use the reserved names "created_time" and
  "last_edited_time":

    ntn datasource query my-source --sort 'created_time:desc'
    ntn datasource query my-source --sort 'last_edited_time:asc'

LIMITING RESULTS

  Use --limit N to cap the number of results returned. Most useful
  in combination with --sort to peek at recent activity without
  pulling the whole data source:

    ntn datasource query my-ds --sort 'Created at:desc' --limit 5

  The flag is optional. When omitted, all matching rows are returned
  via auto-pagination. The cap applies after filtering and sorting,
  so --limit 5 with --sort 'Created at:desc' returns the 5 newest
  rows, not 5 arbitrary rows.

  N must be a positive integer. --limit 0 and negative values are
  rejected at parse time.

LEGACY FILTER FLAGS

  The original --filter-status and --filter flags still work and
  can be used alongside --where and --sort:

    --filter-status VALUE       Filter by Status property (select equals)
    --filter PROPERTY=VALUE     Filter by any select property (repeatable)

    ntn datasource query my-source --filter-status "Done"
    ntn datasource query my-source --filter Priority=High

  These are convenience shortcuts. The --where flag can express the
  same conditions and more:

    --filter-status "Done"      is equivalent to  --where 'Status:eq:Done'
    --filter Priority=High      is equivalent to  --where 'Priority:eq:High'

ERROR HANDLING

  If a property name does not exist, the error message lists all
  available properties:

    Error: Unknown property 'Foo'. Available properties: Name, Priority, Status

  If an operator is not valid for the property type:

    Error: Operator 'contains' is not valid for checkbox properties (use eq or neq with true/false)

  If a required value is missing or an unexpected value is provided,
  a descriptive error explains what was expected.
