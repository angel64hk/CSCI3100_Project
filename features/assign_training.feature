Feature: Coach-assigned training takes priority over a lineup's boat booking
  Scenario: An assigned captain sees the training and the cancelled booking
    Given Harbour College has captains "Mina" and "Kai"
    And a ready boat named "Kingfisher"
    And a coach named "Sam"
    When I sign in as "Mina"
    And I request "Kingfisher" for the "10:00 AM – 11:30 AM" slot with "Kai"
    And I sign out
    And I sign in to review requests as "Sam"
    And I assign "Starts practice" during the booking to "Mina" and "Lee"
    Then I see "Training plan assigned."
    When I sign out
    And I sign in as "Mina"
    Then my requests show "Kingfisher" as "Cancelled"
    When I open training plans
    Then I see "Starts practice"
