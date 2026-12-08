module Workspace
  def open_menu_link(label)
    within(".side-menu") do
      menu = find("summary")
      menu.click unless find(:xpath, ".")[:open]
      click_link label
    end
  end

  def sign_in_as(name)
    visit root_path
    click_link "Sign in"
    fill_in "Email", with: "#{name.downcase}@example.test"
    fill_in "Password", with: "practice-password"
    click_button "Sign in"
    expect(page).to have_css(".nav-account span", exact_text: name)
  end

  def hong_kong_today
    Time.find_zone!(Booking::TIME_ZONE).today
  end

  def within_lineup(&block)
    within(:fieldset, "Lineup", &block)
  end

  def select_rowers(names)
    within_lineup { names.each { |name| check name } }
  end
end

World(Workspace)
