Feature: Crew and captains view boat status and report faults

  Scenario Outline: A <role> reports a boat fault
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a ready boat named "Kingfisher"
    When I sign in to the workspace as "<role>" named "<name>"
    Then my home page shows "Shaw College" as my college
    When I open the boat status page
    Then I see "Ready to use"
    When I report "Damaged foot stretcher" on the boat status page
    Then I see "Maintenance required"
    And I see the maintenance request "Damaged foot stretcher" under "Kingfisher"
    And I see "Reported by: <name>"
    And I see "Awaiting coach action"

    Examples:
      | role    | name |
      | crew    | Rae  |
      | captain | Mina |

  Scenario Outline: A <role> views all boats and filters them by status
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a ready boat named "Kingfisher"
    And a ready boat named "Osprey"
    And "Mina" has reported "Loose seat" on "Osprey"
    When I sign in to the workspace as "<role>" named "<name>"
    And I open the boat status page
    Then the status of "Kingfisher" is "Ready to use"
    And the status of "Osprey" is "Maintenance required"
    When I filter boats by "Maintenance required"
    Then the status of "Osprey" is "Maintenance required"
    And I do not see "Kingfisher"
    When I filter boats by "Ready to use"
    Then the status of "Kingfisher" is "Ready to use"
    And I do not see "Osprey"
    When I filter boats by "All boats"
    Then the status of "Kingfisher" is "Ready to use"
    And the status of "Osprey" is "Maintenance required"

    Examples:
      | role    | name |
      | crew    | Rae  |
      | captain | Mina |
