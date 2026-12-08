(() => {
  const form = document.querySelector(".training-form");
  if (!form) return;

  const boat = form.elements["training_plan[boat_id]"];
  const date = form.elements["training_plan[date]"];
  const cox = form.elements["training_plan[cox_id]"];
  const athletes = form.querySelectorAll('input[type="checkbox"][name="training_plan[athlete_ids][]"]');
  const slots = form.querySelector("[data-training-slots]");
  const slotOptions = [...slots.querySelectorAll('input[type="radio"]')];
  const lineup = form.querySelector("[data-training-lineup]");
  const busy = form.querySelector("[data-training-busy]");
  const status = form.querySelector("[data-training-status]");
  const submit = form.querySelector('input[type="submit"]');
  let request;

  function showMessage(element, message) {
    element.textContent = message;
    element.hidden = !message;
  }

  function updateSlots(unavailableTimes) {
    const unavailable = new Set(unavailableTimes);
    for (const input of slotOptions) {
      input.disabled = unavailable.has(input.value);
      if (input.disabled) input.checked = false;
    }
  }

  function updateLineup(ids) {
    const unavailable = new Set(ids.map(String));
    for (const input of athletes) {
      input.disabled = unavailable.has(input.value);
      if (input.disabled) input.checked = false;
    }
    for (const option of cox.options) {
      option.disabled = unavailable.has(option.value);
      if (option.disabled && option.selected) cox.value = "";
    }
  }

  function selectedSlot() {
    return slotOptions.find(input => input.checked);
  }

  function updateControls(checking = false) {
    slots.disabled = checking || !boat.value || !date.value;
    lineup.disabled = slots.disabled || !selectedSlot();
    submit.disabled = lineup.disabled;
  }

  async function refresh() {
    request?.abort();
    if (!boat.value || !date.value) {
      updateSlots([]);
      updateLineup([]);
      showMessage(busy, "");
      showMessage(status, "");
      updateControls();
      return;
    }

    const pending = new AbortController();
    request = pending;
    const url = new URL(form.dataset.availabilityUrl, window.location.href);
    url.searchParams.set("date", date.value);
    url.searchParams.set("boat_id", boat.value);
    url.searchParams.set("slot", selectedSlot()?.value || "");
    updateControls(true);
    showMessage(status, "Checking availability…");

    try {
      const response = await fetch(url, { signal: pending.signal, headers: { Accept: "application/json" } });
      if (!response.ok) throw new Error("Availability request failed");
      const data = await response.json();
      if (pending.signal.aborted) return;

      updateSlots(data.slots.filter(slot => slot.unavailable).map(slot => slot.start));
      updateLineup(data.unavailable_athlete_ids);
      const ranges = data.busy_periods.map(([from, to]) => `${from} – ${to}`);
      showMessage(busy, ranges.length ? `Unavailable times: ${ranges.join(", ")}` : "");
      const message = data.time_conflict ? "That time is unavailable. Choose another slot." :
        selectedSlot() && data.unavailable_athlete_ids.length ? "People already assigned to training are disabled." : "";
      showMessage(status, message);
    } catch {
      if (pending.signal.aborted) return;
      updateSlots([]);
      updateLineup([]);
      showMessage(busy, "");
      showMessage(status, "Availability will be checked when you submit.");
    } finally {
      if (!pending.signal.aborted) updateControls();
    }
  }

  for (const field of [boat, date]) {
    field.addEventListener("change", () => {
      const selected = selectedSlot();
      if (selected) selected.checked = false;
      refresh();
    });
  }
  slots.addEventListener("change", refresh);
  refresh();
})();
