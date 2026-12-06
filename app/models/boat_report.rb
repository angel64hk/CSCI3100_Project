class BoatReport < ApplicationRecord
  belongs_to :boat
  belongs_to :reporter, class_name: "User"
  belongs_to :captain, class_name: "User", optional: true
  belongs_to :assigned_by, class_name: "User", optional: true
  validates :note, presence: true

  def self.submit(boat:, reporter:, note:)
    boat.with_lock do
      report = new(boat: boat, reporter: reporter, note: note)
      report.valid?
      report.errors.add(:base, "Only crew members and captains can report a boat.") unless reporter.can_report_boat?
      report.errors.add(:base, "This boat already requires maintenance.") unless boat.ready?
      if report.errors.empty?
        report.save!
        boat.update!(ready: false)
      end
      report
    end
  end
end
