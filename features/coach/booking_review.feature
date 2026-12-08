Feature: Coach reviews boat requests

  Scenario Outline: A coach reviews a captain's pending request
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"
    And a coach named "Morgan"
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

  Scenario: A coach approves a request and the boat and lineup stay reserved
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"
    And a ready boat named "Osprey"
    And a coach named "Sam"
    And "Mina" has a "Pending" request for "Kingfisher" with "Kai"
    And Harbour College has 1 additional rower
    When I sign in to review requests as "Sam"
    And I select "Approve" for "Kingfisher"
    Then I see "Booking approved."
    When I sign out
    And I sign in as "Kai"
    And I view the slots for "Kingfisher"
    Then the "10:00 AM – 11:30 AM" slot is unavailable
    When I open my booking requests
    And I view the slots for "Osprey"
    And I select the "10:00 AM – 11:30 AM" booking slot
    And I check availability for the selected booking slot
    Then rower "Lee" is unavailable for booking
    And cox "Kai" is unavailable for booking
    And rower "Rower 1" is available for booking
    When I select the "11:30 AM – 1:00 PM" booking slot
    And I check availability for the selected booking slot
    Then rower "Lee" is available for booking
    And cox "Kai" is available for booking
