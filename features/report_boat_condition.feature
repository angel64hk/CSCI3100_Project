Feature: Report a boat that requires maintenance
  Scenario: Crew report a fault and a captain sees the boat is unavailable
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a ready boat named "Kingfisher"
    When I sign in as "Rae"
    And I report "Damaged foot stretcher" on the boat status page
    Then I see "Maintenance required"
    When I sign out
    And I sign in as "Mina"
    And I open the boat status page
    Then I see "Maintenance required"
    When I open the maintenance reports for "Kingfisher"
    Then I see "Damaged foot stretcher"
    And I see "Rae"
    When I open the booking form
    Then I see "No boats are ready for booking."
