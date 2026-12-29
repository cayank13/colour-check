const select = document.getElementById("colour");
const custom = document.getElementById("custom");
const preview = document.getElementById("preview");
const result = document.getElementById("result");

async function check(colour) {
  preview.style.background = colour;
  const response = await fetch("/api/contrast?background=" + encodeURIComponent(colour));
  if (!response.ok) {
    result.textContent = "Sorry, that colour could not be checked.";
    return;
  }
  const data = await response.json();
  const describe = (label, name) =>
    `${label} text ${data[name].ratio}:1 (${data[name].passes_aa ? "passes" : "fails"} WCAG AA)`;
  result.textContent = `${describe("White", "white")}. ${describe("Black", "black")}. Best choice: ${data.best_text} text.`;
}

select.addEventListener("change", () => { custom.value = select.value; check(select.value); });
custom.addEventListener("input", () => check(custom.value));
check(select.value);
