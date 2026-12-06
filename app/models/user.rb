class User < ApplicationRecord
  belongs_to :college, optional: true
  enum :role, { crew: "crew", captain: "captain", coach: "coach" }, validate: true

  # A roster entry can participate in a booking before it has login credentials.
  has_secure_password validations: false
  normalizes :email, with: ->(value) { value.strip.downcase.presence }
  validates :email, presence: true, if: :password_digest?
  validates :email, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :password_digest, presence: true, if: :email?
  validates :password, length: { minimum: 8 }, allow_nil: true
  validate :password_fits_bcrypt

  validates :name, presence: true
  validates :college, presence: true, unless: :coach?

  def can_report_boat?
    crew? || captain?
  end

  private

  def password_fits_bcrypt
    errors.add(:password, "must be at most 72 bytes") if password.to_s.bytesize > 72
  end
end
