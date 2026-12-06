(() => {
  const form = document.querySelector(".booking-form");
  if (!form) return;
  form.classList.add("enhanced");
  let request;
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
  }
  async function refresh() {
    request?.abort();
    request = new AbortController();
    const slots = form.querySelector(".time-slots");
    const data = new FormData(form);
    slots.disabled = true;
    try {
      const response = await fetch(slots.querySelector(".refresh-slots").formAction, {
        method: "POST", body: data, signal: request.signal
      });
      if (!response.ok) throw new Error();
      const doc = new DOMParser().parseFromString(await response.text(), "text/html");
      const updated = doc.querySelector(".time-slots");
      if (!updated) throw new Error();
      slots.replaceWith(updated);
      expireChoices();
    } catch (error) {
      if (error.name === "AbortError") return;
      slots.disabled = false;
      form.classList.remove("enhanced");
    }
  }
  form.addEventListener("change", event => {
    if (event.target.matches("select, input[data-expires], input[type=checkbox]")) refresh();
  });
  expireChoices();
  setInterval(expireChoices, 1000);
})();
