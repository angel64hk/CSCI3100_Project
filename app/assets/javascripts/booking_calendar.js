(() => {
  const form = document.querySelector(".booking-form");
  if (!form) return;
  const boat = form.elements["booking[boat_id]"];
  const schedule = form.querySelector(".schedule");
  const submit = form.querySelector('input[type="submit"]');
  let slots = form.querySelector(".time-slots");
  let lineup = form.querySelector("[data-booking-lineup]");
  let request;
  let checking = false;
  let enhanced = true;

  function updateControls() {
    schedule.disabled = enhanced && !boat.value;
    slots.disabled = checking;
    const selected = form.querySelector("input[data-starts]:checked:not(:disabled)");
    lineup.disabled = checking || (enhanced && (!boat.value || !selected));
    submit.disabled = lineup.disabled;
  }

  function expireChoices() {
    const now = Date.now();
    for (const day of form.querySelectorAll("input[data-expires]")) {
      if (Date.parse(day.dataset.expires) <= now) {
        day.checked = false;
        day.disabled = true;
      }
    }
    for (const slot of form.querySelectorAll("input[data-starts]")) {
      if (Date.parse(slot.dataset.starts) < now) {
        slot.checked = false;
        slot.disabled = true;
        slot.closest("label").hidden = true;
      }
    }
    updateControls();
  }

  async function refresh() {
    request?.abort();
    const pending = new AbortController();
    request = pending;
    // Include the current selections even while their sections are disabled.
    schedule.disabled = slots.disabled = lineup.disabled = false;
    const data = new FormData(form);
    checking = true;
    updateControls();

    try {
      const response = await fetch(slots.querySelector(".refresh-slots").formAction, {
        method: "POST", body: data, signal: pending.signal
      });
      if (!response.ok) throw new Error("Availability request failed");
      const doc = new DOMParser().parseFromString(await response.text(), "text/html");
      if (pending.signal.aborted) return;
      const nextSlots = doc.querySelector(".time-slots");
      const nextLineup = doc.querySelector("[data-booking-lineup]");
      if (!nextSlots || !nextLineup) throw new Error("Availability response is incomplete");
      slots.replaceWith(nextSlots);
      lineup.replaceWith(nextLineup);
      slots = nextSlots;
      lineup = nextLineup;
      enhanced = true;
    } catch {
      if (pending.signal.aborted) return;
      enhanced = false;
    } finally {
      if (!pending.signal.aborted) {
        checking = false;
        form.classList.toggle("enhanced", enhanced);
        expireChoices();
      }
    }
  }

  form.addEventListener("change", event => {
    if (event.target === boat || event.target.matches("input[data-expires]")) {
      const previousSlot = form.querySelector("input[data-starts]:checked");
      if (previousSlot) previousSlot.checked = false;
      refresh();
    } else if (event.target.matches("input[data-starts]")) {
      refresh();
    }
  });

  form.classList.add("enhanced");
  expireChoices();
  setInterval(expireChoices, 1000);
})();
