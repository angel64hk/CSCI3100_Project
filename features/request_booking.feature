Feature: Request a rowing boat
  Background:
    Given Harbour College has crew members "Mina" and "Kai"
    And a ready boat named "Kingfisher"

  Scenario: A crew member requests a boat with a teammate
    When I sign in as "Mina"
    And I request "Kingfisher" from "10:00" to "11:00" with "Kai"
    Then my requests show "Kingfisher" as "Pending"
    And the booking belongs to "Mina" and includes "Mina" and "Kai"

  Scenario: A second crew member requests an overlapping slot
    When I sign in as "Mina"
    And I request "Kingfisher" from "10:00" to "11:00" on my own
    And I sign out
    And I sign in as "Kai"
    Then my requests show no bookings
    When I request "Kingfisher" from "10:30" to "11:30" on my own
    Then I see "Boat is already reserved during this time"
    And the only booking is the original request by "Mina"
