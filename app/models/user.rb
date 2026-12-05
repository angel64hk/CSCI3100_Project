class User < ApplicationRecord
  belongs_to :college, optional: true
  enum :role, { crew: "crew", captain: "captain", coach: "coach" }, validate: true

  validates :name, presence: true
  validates :college, presence: true, unless: :coach?
end
