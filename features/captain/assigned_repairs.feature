Feature: Captain completes assigned repairs

  Background:
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"

  Scenario: A captain records an assigned repair and the coach approves it
    Given a coach named "Sam"
    And "Mina" has reported "Loose seat" on "Kingfisher"
    When I sign in to review requests as "Sam"
    And I open the boat status page
    Then I see the maintenance request "Loose seat" under "Kingfisher"
    When I assign the maintenance duty for "Kingfisher" to "Mina"
    Then I see "Awaiting repair"
    When I sign out
    And I sign in as "Mina"
    And I complete the maintenance duty for "Kingfisher" with "Seat tightened and checked."
    And I open the boat status page
    Then I see "Seat tightened and checked."
    And I see "Repair completed, awaiting coach action"
    When I sign out
    And I sign in to review requests as "Sam"
    And I open the boat status page
    And I approve the repair for "Kingfisher"
    Then I see "Ready to use"

  Scenario: A captain continues a repair after the coach returns the completion record
    Given a coach named "Sam"
    And "Mina" has submitted "Seat adjusted." for the repair of "Kingfisher" assigned by "Sam"
    When I sign in to review requests as "Sam"
    And I open the boat status page
    And I send the repair for "Kingfisher" back with the note "Check that the seat moves freely."
    And I sign out
    And I sign in as "Mina"
    And I open the boat status page
    Then the maintenance duty for "Kingfisher" shows the returned record "Seat adjusted."
    And I see "Coach’s return note: Check that the seat moves freely."
    When I complete the maintenance duty for "Kingfisher" with "Seat fastened and tested again."
    And I open the boat status page
    Then I see "Seat fastened and tested again."
    And I see "Repair completed, awaiting coach action"
    And I see "Maintenance required"
