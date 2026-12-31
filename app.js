const $ = (selector) => document.querySelector(selector);
function metrics(items) {
  $("#metrics").innerHTML = items
    .map(
      ([name, value]) =>
        `<div class='metric'><small>${name}</small><b>${value}</b></div>`,
    )
    .join("");
}
const buttons = document.querySelectorAll("nav button");
function show(stage) {
  buttons.forEach((b, i) => b.setAttribute("aria-pressed", stage === i));
  const incident = stage === 1,
    volumes = [incident ? 350 : 300, 50, 25],
    delivered = volumes.reduce((sum, l) => sum + l, 0);
  const load = 1000,
    stored = 625,
    actual = load - delivered,
    delta = stored - actual;
  metrics([
    ["Diferencia", delta + " L"],
    ["Saldo calculado", actual + " L"],
    ["Total entregado", delivered + " L"],
  ]);
  $("#balance").innerHTML = [
    ["Carga", load],
    ["Saldo registrado", stored],
    ["Saldo según movimientos", actual],
  ]
    .map(
      ([label, value]) =>
        `<div class="row between"><span>${label}</span><b>${value} L</b></div><div class="track"><div style="width:${(value / load) * 100}%"></div></div>`,
    )
    .join("");
  $("#moves").innerHTML =
    '<div class="line row between">Carga inicial<b>+1 000 L</b></div>' +
    volumes
      .map(
        (v, i) =>
          `<div class="line row between ${incident && !i ? "warning" : ""}">Entrega 0${i + 1} <b>${incident && !i ? "<s>300</s> " : ""}−${v} L</b></div>`,
      )
      .join("");
  $("#result").textContent = [
    "Las tres entregas coinciden con el saldo registrado.",
    "La primera entrega cambió de 300 a 350 L y el saldo quedó igual. La auditoría registra una actualización.",
    "La copia recuperada conserva la primera entrega de 300 L. La diferencia vuelve a cero.",
  ][stage];
}
buttons.forEach((b, i) => (b.onclick = () => show(i)));
show(1);
