Feature: Crew and captains view their personal training schedule

  Scenario Outline: A <role> filters their personal training by date
    Given a crew member named "Rae" and a captain named "Mina" from Shaw College
    And a coach named "Sam"
    And "Sam" has assigned "Shaw training" to "Rae"
    And a coach named "Morgan"
    And "Morgan" has assigned "Captain practice" to "Mina"
    When I sign in to the workspace as "<role>" named "<name>"
    And I filter my training schedule to the assigned date
    Then my schedule lists boat "<own boat>"
    And my schedule does not list boat "<other boat>"
    When I filter my training schedule to the following date
    Then I see "No training sessions"

    Examples:
      | role    | name | own boat                   | other boat                 |
      | crew    | Rae  | Shaw training boat (4+)    | Captain practice boat (4+) |
      | captain | Mina | Captain practice boat (4+) | Shaw training boat (4+)    |

  Scenario Outline: A <role> sees assigned training and boat bookings approved by a coach
    Given Harbour College has captains "Mina" and "Kai"
    And crew member "Lee" can sign in
    And a ready boat named "Kingfisher"
    And a coach named "Sam"
    And "Sam" has assigned "Water training" to "<name>"
    And "Mina" has a "Pending" request for "Kingfisher" with "Kai"
    When I sign in to the workspace as "<role>" named "<name>"
    And I filter my training schedule to the assigned date
    Then my schedule lists boat "Water training boat (4+)"
    And my schedule does not list boat "Kingfisher (4+)"
    When I sign out
    And I sign in to review requests as "Sam"
    And I select "Approve" for "Kingfisher"
    And I sign out
    And I sign in to the workspace as "<role>" named "<name>"
    And I filter my training schedule to the assigned date
    Then my schedule lists boat "Water training boat (4+)"
    And my schedule lists boat "Kingfisher (4+)"

    Examples:
      | role    | name |
      | crew    | Lee  |
      | captain | Kai  |
