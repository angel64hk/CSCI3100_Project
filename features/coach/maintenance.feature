Feature: Coach assigns and reviews maintenance duties

  Scenario: A coach views boat status and assigns a reported fault to a captain
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a ready boat named "Kingfisher"
    And a coach named "Sam"
    When I sign in as crew member "Rae"
    And I report "Loose seat" on the boat status page
    And I sign out
    And I sign in to review requests as "Sam"
    And I open the boat status page
    Then I see "Maintenance required"
    And I see the maintenance request "Loose seat" under "Kingfisher"
    When I assign the maintenance duty for "Kingfisher" to "Mina"
    Then I see "Assigned to: Mina"
    And I see "Awaiting repair"

  Scenario: A coach reviews a repair, sends it back, and approves the corrected work
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a ready boat named "Kingfisher"
    And a coach named "Sam"
    When I sign in as crew member "Rae"
    And I report "Loose seat" on the boat status page
    And I sign out
    And I sign in to review requests as "Sam"
    And I open the boat status page
    And I assign the maintenance duty for "Kingfisher" to "Mina"
    And I sign out
    And I sign in as "Mina"
    And I complete the maintenance duty for "Kingfisher" with "Seat adjusted."
    And I sign out
    And I sign in to review requests as "Sam"
    And I open the boat status page
    Then I see "Seat adjusted."
    When I send the repair for "Kingfisher" back with the note "Secure the seat and test it again."
    Then I see "Maintenance required"
    And I see "Repair returned for further work"
    And I see "Coach’s return note: Secure the seat and test it again."
    When I sign out
    And I sign in as "Mina"
    And I complete the maintenance duty for "Kingfisher" with "Seat secured and tested."
    And I sign out
    And I sign in to review requests as "Sam"
    And I open the boat status page
    Then I see "Seat secured and tested."
    When I approve the repair for "Kingfisher"
    Then I see "Ready to use"
