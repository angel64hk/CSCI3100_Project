When('I select {string} as rowers') do |names|
  select_rowers(names.split(", "))
end

When('I select {int} numbered rowers') do |count|
  select_rowers((1..count).map { |number| "Rower #{number}" })
end

When('I select {string} as cox') do |name|
  within_lineup { select name, from: "Cox" }
end

Then('the lineup offers exactly these choices:') do |table|
  choices = table.rows_hash
  within_lineup do
    coxes = find(:select, "Cox", disabled: false).all('option[value]:not([value=""])', visible: :all)
    rowers = all('input[type="checkbox"]', visible: :all)
    rower_labels = rowers.map do |checkbox|
      checkbox.find(:xpath, "ancestor::label[1]", visible: :all).text.sub(/ \((crew|captain)\)\z/, "")
    end
    expect(coxes.map(&:text)).to match_array(choices.fetch("Cox").split(", "))
    expect(rower_labels).to match_array(choices.fetch("Rowers").split(", "))
    controls = coxes.to_a + rowers.to_a
    expect(controls.reject(&:visible?)).to be_empty
    expect(controls.select(&:disabled?)).to be_empty
  end
end
