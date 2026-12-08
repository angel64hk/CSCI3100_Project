Feature: Captain requests and manages boat bookings

  Background:
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"

  Scenario: A captain submits a complete four-person lineup and sees the saved booking
    When I sign in as "Mina"
    And I open the boat booking form
    And I select "Kingfisher (4+)" as the booking boat
    And I select tomorrow as the booking date
    And I show the available booking slots
    And I select the "10:00 AM – 11:30 AM" booking slot
    And I select "Kai" as cox
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I submit the booking form
    Then I see "Booking request submitted."
    When I open my booking requests
    Then my requests show "Kingfisher (4+)" as "Pending"
    And the details of "Kingfisher (4+)" show:
      | Starts at    | tomorrow at 10:00 |
      | Ends at      | tomorrow at 11:30 |
      | Cox          | Kai               |
      | Crew         | Jo, Lee, Mina, Pat |
      | Submitted by | Mina              |

  Scenario: A captain filters booking requests by decision
    Given a ready boat named "Osprey"
    And a ready boat named "Kestrel"
    And a coach named "Sam"
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    And I request "Osprey" for the "11:30 AM – 1:00 PM" slot with "Kai"
    And I request "Kestrel" for the "1:00 PM – 2:30 PM" slot with "Kai"
    And I sign out
    And I sign in to review requests as "Sam"
    And I select "Approve" for "Kingfisher"
    And I select "Decline" for "Osprey"
    And I sign out
    And I sign in as "Mina"
    When I filter my booking requests by "Approved"
    Then my requests show only "Approved" bookings
    When I filter my booking requests by "Declined"
    Then my requests show only "Declined" bookings
    When I filter my booking requests by "Pending"
    Then my requests show only "Pending" bookings
    When I filter my booking requests by "All requests"
    Then my requests show "Kingfisher" as "Approved"
    And my requests show "Osprey" as "Declined"
    And my requests show "Kestrel" as "Pending"

  Scenario: A captain can choose only members of their own college for a booking
    Given a crew member named "Rae" and a captain named "Taylor" from Shaw College
    When I sign in as "Mina"
    And I view the slots for "Kingfisher"
    And I select the "10:00 AM – 11:30 AM" booking slot
    Then the lineup offers exactly these choices:
      | Cox    | Mina, Kai              |
      | Rowers | Mina, Kai, Lee, Jo, Pat |

  Scenario: A captain can choose only the preset time slots
    When I sign in as "Mina"
    And I view the slots for "Kingfisher"
    Then the available booking slots start at "07:00, 08:30, 10:00, 11:30, 13:00, 14:30, 16:00, 17:30"

  @booking_window
  Scenario: A captain can reserve a slot up to one week ahead
    Given the current Hong Kong time is "2026-12-27T10:00"
    When I sign in as "Mina"
    And I open the boat booking form
    And I select "Kingfisher (4+)" as the booking boat
    And I open the next month on the booking calendar
    Then the booking date 8 days from now is unavailable
    When I select the booking date 7 days from now
    And I show the available booking slots
    Then the available booking slots start at "07:00, 08:30, 10:00"
    When I select the "10:00 AM – 11:30 AM" booking slot
    And I select "Kai" as cox
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I submit the booking form
    Then my requests show "Kingfisher" as "Pending"

  Scenario: A captain cannot submit a booking without choosing a boat
    When I sign in as "Mina"
    And I open the boat booking form
    And I select tomorrow as the booking date
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I select "Kai" as cox
    And I submit the booking form
    Then I see the booking error "Boat must be selected"
    When I open my booking requests
    Then my requests show no bookings

  Scenario: A captain cannot submit without a time slot
    When I sign in as "Mina"
    And I view the slots for "Kingfisher"
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I select "Kai" as cox
    And I submit the booking form
    Then I see the booking error "Choose one of the listed time slots."
    When I open my booking requests
    Then my requests show no bookings

  Scenario: A captain cannot submit without a booking date
    When I sign in as "Mina"
    And I open the boat booking form
    And I select "Kingfisher (4+)" as the booking boat
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I select "Kai" as cox
    And I submit the booking form
    Then I see the booking error "Choose a date on the calendar."
    When I open my booking requests
    Then my requests show no bookings

  Scenario: A captain cannot submit without a cox
    When I sign in as "Mina"
    And I view the slots for "Kingfisher"
    And I select "Mina, Lee, Jo, Pat" as rowers
    And I select the "10:00 AM – 11:30 AM" booking slot
    And I submit the booking form
    Then I see the booking error "Cox must be a captain from your college"
    When I open my booking requests
    Then my requests show no bookings

  Scenario Outline: A captain cannot book a boat with the wrong number of rowers
    Given "Kingfisher" is a ready <boat class> boat
    And Harbour College has 9 additional rowers
    When I sign in as "Mina"
    And I submit a request for "Kingfisher" with <selected> rowers and "Kai" as cox
    Then I see "must include exactly <required> rowers for a <boat class>"
    When I sign out
    And I sign in as "Mina"
    Then my requests show no bookings

    Examples:
      | boat class | selected | required |
      | 4+         | 3        | 4        |
      | 4+         | 5        | 4        |
      | 8+         | 7        | 8        |
      | 8+         | 9        | 8        |

  Scenario Outline: Pending and approved bookings reserve the boat and lineup during the booked slot
    Given a ready boat named "Osprey"
    And a coach named "Sam"
    And "Mina" has a "<status>" request for "Kingfisher" with "Kai"
    And Harbour College has 1 additional rower
    When I sign in as "Kai"
    Then my requests show no bookings
    When I view the slots for "Kingfisher"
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
    And the only booking is the original "<status>" request by "Mina"

    Examples:
      | status   |
      | Pending  |
      | Approved |

  Scenario: Coach-assigned training blocks its boat and lineup during the training slot
    Given a ready boat named "Osprey"
    And a coach named "Sam"
    And Harbour College has 3 additional rowers
    When I sign in to review requests as "Sam"
    And I assign training at "10:00" to a lineup of "Mina, Rower 1, Rower 2, Rower 3" using "Kingfisher" with cox "Kai"
    Then I see "Training plan assigned."
    When I sign out
    And I sign in as "Mina"
    And I view the slots for "Kingfisher"
    Then the "10:00 AM – 11:30 AM" slot is unavailable
    When I open my booking requests
    And I view the slots for "Osprey"
    And I select the "10:00 AM – 11:30 AM" booking slot
    And I check availability for the selected booking slot
    Then rower "Rower 1" is unavailable for booking
    And cox "Kai" is unavailable for booking
    And rower "Lee" is available for booking
    When I select the "11:30 AM – 1:00 PM" booking slot
    And I check availability for the selected booking slot
    Then rower "Rower 1" is available for booking
    And cox "Kai" is available for booking

  Scenario: A captain cancels a booking and another captain reuses the slot
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    And I select "Cancel booking" for "Kingfisher"
    Then my requests show "Kingfisher" as "Cancelled"
    When I sign out
    And I sign in as "Kai"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Mina"
    Then my requests show "Kingfisher" as "Pending"

  
