class Boat < ApplicationRecord
  ROWERS = { "4+" => 4, "8+" => 8 }.freeze
  validates :name, presence: true
  validates :boat_class, inclusion: { in: ROWERS.keys }

  def display_name
    "#{name} (#{boat_class})"
  end
end
