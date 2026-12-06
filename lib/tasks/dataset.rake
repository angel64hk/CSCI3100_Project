namespace :dataset do
  desc "Print the college roster, boats, bookings and assigned seats"
  task show: :environment do
    connection = ActiveRecord::Base.connection_db_config
    puts "#{Rails.env} database: #{connection.database}"
    puts "\nCOLLEGES AND ROSTERS"
    roster = User.order(:role, :name, :id).group_by(&:college_id)
    College.order(:name).each do |college|
      puts "\n#{college.name} (##{college.id})"
      Array(roster[college.id]).each do |person|
        puts [person.id, person.role, person.name, person.email].compact.join(" | ")
      end
    end
    if roster[nil].present?
      puts "\nNo college assigned"
      roster[nil].each { |person| puts [person.id, person.role, person.name, person.email].compact.join(" | ") }
    end

    puts "\nBOATS"
    Boat.order(:boat_class, :name).each do |boat|
      puts "#{boat.id} | #{boat.display_name} | #{boat.ready? ? 'ready' : 'under maintenance'}"
    end

    puts "\nBOOKINGS (Hong Kong time)"
    bookings = Booking.includes(:requester, :boat, :cox, :participants).order(:starts_at, :id)
    puts "(none)" if bookings.empty?
    bookings.each do |booking|
      times = [booking.starts_at, booking.ends_at].map { |time| time.in_time_zone(Booking::TIME_ZONE).strftime("%F %R") }
      puts [booking.id, booking.current_status, booking.boat.display_name, *times, "requested by #{booking.requester.name}"].join(" | ")
      puts "  Cox: #{booking.cox&.name || '(unrecorded)'}"
      puts "  Crew: #{booking.participants.reject { |person| person.id == booking.cox_id }.map(&:name).sort.join(', ')}"
    end
  end
end
