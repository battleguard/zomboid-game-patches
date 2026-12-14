(() => {
  const storageKey = "zomboid-game-patches-theme";
  const root = document.documentElement;
  const themes = ["System", "Light", "Dark"];
  let savedTheme;

  try {
    savedTheme = localStorage.getItem(storageKey);
  } catch {
    // The selector still works on the current page when storage is unavailable.
  }

  function applyTheme(theme) {
    if (theme === "light" || theme === "dark") {
      root.dataset.theme = theme;
    } else {
      delete root.dataset.theme;
    }
  }

  applyTheme(savedTheme);

  document.addEventListener("DOMContentLoaded", () => {
    const header = document.querySelector(".site-links, .wrapper > header");
    const label = document.createElement("label");
    const select = document.createElement("select");
    label.className = "theme-control";
    label.append("Theme", select);
    for (const theme of themes) {
      select.add(new Option(theme, theme.toLowerCase()));
    }
    select.value = root.dataset.theme || "system";
    select.addEventListener("change", () => {
      applyTheme(select.value);
      try {
        if (select.value === "system") {
          localStorage.removeItem(storageKey);
        } else {
          localStorage.setItem(storageKey, select.value);
        }
      } catch {
        // Keep the selected appearance for the rest of this page visit.
      }
    });
    header.append(label);
  });
})();
