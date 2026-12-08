Feature: Coach assigns water training and resolves scheduling conflicts

  Coaches use the same boat, date, 90-minute slot, cox, and rower requirements as captains.
  Existing coach training blocks conflicting slots and lineup members.
  Coaches can select times and people held by pending or approved captain bookings. Saving conflicting training cancels those bookings.

  Background:
    Given training coxes "Harper" and "Robin" are available

  Rule: Coaches follow the same water-session form rules as captains

    Scenario: A coach submits a complete four-person lineup and sees the saved training
      Given Harbour College has captains "Mina" and "Kai"
      And a ready boat named "Kingfisher"
      And a coach named "Sam"
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Morning practice" as the training title
      And I select "Kingfisher (4+)" as the training boat
      And I select tomorrow as the training date
      And I select the "10:00 AM – 11:30 AM" training slot
      And I select "Kai" as cox
      And I select "Mina, Lee, Jo, Pat" as rowers
      And I submit the training form
      Then I see "Training plan assigned."
      When I open training plans
      Then the saved training "Morning practice" shows:
        | Time        | 10:00–11:30           |
        | Boat        | Kingfisher (4+)       |
        | Cox         | Kai                   |
        | Crew        | Jo, Lee, Mina, and Pat |
        | Assigned by | Sam                   |

    Scenario: A coach can choose members from every college for training
      Given Harbour College has captains "Mina" and "Kai"
      And a crew member named "Rae" and a captain named "Taylor" from Shaw College
      And a ready boat named "Kingfisher"
      And a coach named "Sam"
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I select "Kingfisher (4+)" as the training boat
      And I select tomorrow as the training date
      And I select the "10:00 AM – 11:30 AM" training slot
      Then the lineup offers exactly these choices:
        | Cox    | Mina, Kai, Taylor, Harper, Robin                   |
        | Rowers | Mina, Kai, Lee, Jo, Pat, Rae, Taylor, Harper, Robin |

    Scenario: A coach can choose only the preset time slots
      Given a ready boat named "Kingfisher"
      And a coach named "Sam"
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I select "Kingfisher (4+)" as the training boat
      And I select tomorrow as the training date
      Then the training form offers only the eight 90-minute slots

    @booking_window
    Scenario: A coach can reserve a training slot up to one week ahead
      Given the current Hong Kong time is "2026-12-27T10:00"
      And "Kingfisher" is a ready 4+ boat
      And a coach named "Sam"
      And Harbour College has 4 additional rowers
      When I sign in to review requests as "Sam"
      And I check training availability for "Kingfisher" at "10:00" 7 days from now
      Then the training slot "10:00" is available
      And the training slot "11:30" is unavailable
      When I check training availability for "Kingfisher" at "07:00" 8 days from now
      Then the training slot "07:00" is unavailable
      When I submit boat training for 7 days from now
      Then I see "Training plan assigned."
      When I submit boat training for 8 days from now
      Then I see the training error "Boat training can only be assigned up to one week ahead."

    Scenario: A coach cannot submit without choosing a boat
      Given Harbour College has captains "Mina" and "Kai"
      And a ready boat named "Kingfisher"
      And a coach named "Sam"
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Training validation" as the training title
      And I select tomorrow as the training date
      And I select the "10:00 AM – 11:30 AM" training slot
      And I select "Mina, Lee, Jo, Pat" as rowers
      And I select "Kai" as cox
      And I submit the training form
      Then I see the training error "Boat must be selected"
      When I open training plans
      Then no training plan titled "Training validation" is listed

    Scenario Outline: A coach cannot submit without a time slot
      Given "Kingfisher" is a ready <boat class> boat
      And a coach named "Sam"
      And Harbour College has <rowers> additional rowers
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Training validation" as the training title
      And I select "Kingfisher (<boat class>)" as the training boat
      And I select tomorrow as the training date
      And I select <rowers> numbered rowers
      And I select "Harper" as cox
      And I submit the training form
      Then I see the training error "Choose one of the listed time slots."
      When I open training plans
      Then no training plan titled "Training validation" is listed

      Examples:
        | boat class | rowers |
        | 4+         | 4      |
        | 8+         | 8      |

    Scenario: A coach cannot submit without a training date
      Given Harbour College has captains "Mina" and "Kai"
      And a ready boat named "Kingfisher"
      And a coach named "Sam"
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Training validation" as the training title
      And I select "Kingfisher (4+)" as the training boat
      And I select "Mina, Lee, Jo, Pat" as rowers
      And I select "Kai" as cox
      And I submit the training form
      Then I see the training error "Choose a valid training date."
      When I open training plans
      Then no training plan titled "Training validation" is listed

    Scenario Outline: A coach cannot submit without a cox
      Given "Kingfisher" is a ready <boat class> boat
      And a coach named "Sam"
      And Harbour College has <rowers> additional rowers
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Training validation" as the training title
      And I select "Kingfisher (<boat class>)" as the training boat
      And I select tomorrow as the training date
      And I select the "10:00 AM – 11:30 AM" training slot
      And I select <rowers> numbered rowers
      And I submit the training form
      Then I see the training error "Cox must be a captain"
      When I open training plans
      Then no training plan titled "Training validation" is listed

      Examples:
        | boat class | rowers |
        | 4+         | 4      |
        | 8+         | 8      |

    Scenario Outline: A coach cannot assign training with the wrong number of rowers
      Given "Kingfisher" is a ready <boat class> boat
      And a coach named "Sam"
      And Harbour College has 9 additional rowers
      When I sign in to review requests as "Sam"
      And I open the new training form
      And I enter "Training validation" as the training title
      And I select "Kingfisher (<boat class>)" as the training boat
      And I select tomorrow as the training date
      And I select the "10:00 AM – 11:30 AM" training slot
      And I select "Harper" as cox
      And I select <selected> numbered rowers
      And I submit the training form
      Then I see the training error "Athletes must include exactly <required> people for a <boat class> boat"
      When I open training plans
      Then no training plan titled "Training validation" is listed

      Examples:
        | boat class | selected | required |
        | 4+         | 3        | 4        |
        | 4+         | 5        | 4        |
        | 8+         | 7        | 8        |
        | 8+         | 9        | 8        |

  Rule: Coaches can release a reserved slot

    Scenario: A coach cancels their training and another coach reuses the released slot
      Given Harbour College has captains "Mina" and "Kai"
      And a ready boat named "Kingfisher"
      And a coach named "Sam"
      And a coach named "Morgan"
      When I sign in to review requests as "Sam"
      And I assign "Original practice" at "10:00" to a lineup of "Mina, Lee, Jo, Pat" using "Kingfisher" with cox "Kai"
      Then I see "Training plan assigned."
      When I cancel the training plan "Original practice"
      Then I see "Training plan cancelled."
      And no training plan titled "Original practice" is listed
      When I sign out
      And I sign in to review requests as "Morgan"
      And I assign "Replacement practice" at "10:00" to a lineup of "Mina, Lee, Jo, Pat" using "Kingfisher" with cox "Kai"
      Then I see "Training plan assigned."
      And the training plan "Replacement practice" is listed

  Rule: Coach training takes priority when schedules conflict

    Scenario: Existing coach training makes conflicting slots and lineup members unavailable
      Given Harbour College has captains "Mina" and "Kai"
      And a crew member named "Rae" and a captain named "Taylor" from Shaw College
      And crew members "Ivy, Finn" are on the Shaw College roster
      And a ready boat named "Kingfisher"
      And a ready boat named "Osprey"
      And a coach named "Morgan"
      And a coach named "Sam"
      When I sign in to review requests as "Morgan"
      And I assign "Shaw training" at "10:00" to a lineup of "Rae, Taylor, Ivy, Finn" using "Kingfisher" with cox "Harper"
      Then I see "Training plan assigned."
      When I sign out
      And I sign in to review requests as "Sam"
      And I assign "Harbour training" at "11:30" to a lineup of "Mina, Kai, Lee, Jo" using "Osprey" with cox "Robin"
      Then I see "Training plan assigned."
      When I check training availability for "Kingfisher" at "10:00"
      Then the training slot "10:00" is unavailable
      And the training slot "11:30" is unavailable
      And the training slot "13:00" is available
      When I check training availability for "Osprey" at "10:00"
      Then the training slot "10:00" is available
      And "Rae" is unavailable for the selected training slot
      And "Harper" is unavailable for the selected training slot
      And "Lee" is available for the selected training slot
      When I check training availability for "Kingfisher" at "13:00"
      Then "Rae" is available for the selected training slot
      And "Harper" is available for the selected training slot

    Scenario Outline: Pending and approved captain bookings leave conflicting slots and lineup members available to coaches
      Given Harbour College has captains "Mina" and "Kai"
      And a ready boat named "Kingfisher"
      And a ready boat named "Osprey"
      And a coach named "Sam"
      And "Mina" has a "<booking status>" request for "Kingfisher" with "Kai"
      When I sign in to review requests as "Sam"
      And I check training availability for "Kingfisher" at "10:00"
      Then the training slot "10:00" is available
      When I check training availability for "Osprey" at "10:00"
      Then the training slot "10:00" is available
      And "Lee" is available for the selected training slot
      And "Kai" is available for the selected training slot

      Examples:
        | booking status |
        | Pending        |
        | Approved       |

    Scenario Outline: Saving coach training keeps the plan and cancels the conflicting captain booking
      Given Harbour College has captains "Mina" and "Kai"
      And crew member "Lee" can sign in
      And a crew member named "Rae" and a captain named "Taylor" from Shaw College
      And crew members "Ivy, Finn" are on the Shaw College roster
      And a ready boat named "Kingfisher"
      And a ready boat named "Osprey"
      And a coach named "Sam"
      And "Mina" has a "<booking status>" request for "Kingfisher" with "Kai"
      When I sign in to review requests as "Sam"
      And I assign "Coach training" during the booking to a lineup of "<rowers>" using "<boat>" with cox "<cox>"
      Then I see "Training plan assigned."
      When I open training plans
      Then the training plan "Coach training" is listed
      When I sign out
      And I sign in as "Mina"
      Then my requests show "Kingfisher" as "Cancelled"

      Examples:
        | booking status | boat       | rowers                | cox    |
        | Pending        | Kingfisher | Rae, Taylor, Ivy, Finn | Harper |
        | Approved       | Kingfisher | Rae, Taylor, Ivy, Finn | Harper |
        | Pending        | Osprey     | Mina, Lee, Jo, Pat    | Kai    |
        | Approved       | Osprey     | Mina, Lee, Jo, Pat    | Kai    |
