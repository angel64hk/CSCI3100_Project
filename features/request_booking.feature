Feature: Request a rowing boat
  Background:
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"

  Scenario: A captain requests a four with a complete lineup
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    Then my requests show "Kingfisher" as "Pending"
    And the booking belongs to "Mina" and includes "Mina" and "Kai"

  Scenario: A second captain requests an overlapping slot
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    And I sign out
    And I sign in as "Kai"
    Then my requests show no bookings
    When I view the slots for "Kingfisher"
    Then the "10:00 AM – 11:30 AM" slot is unavailable
    And the only booking is the original request by "Mina"

  Scenario Outline: A coach reviews a captain's pending request
    Given a coach named "Morgan"
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    And I sign out
    And I sign in to review requests as "Morgan"
    And I select "<decision>" for "Kingfisher"
    Then I see "No booking requests are waiting for review."
    When I sign out
    And I sign in as "Mina"
    Then my requests show "Kingfisher" as "<status>"

    Examples:
      | decision | status   |
      | Approve  | Approved |
      | Decline  | Declined |
