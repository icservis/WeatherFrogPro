import { StrictMode } from "react";
import { hydrateRoot } from "react-dom/client";
import { Home } from "./pages/Home";

// Only the two home pages load this; the styles are linked from index.html, for every page.
hydrateRoot(
  document.getElementById("root")!,
  <StrictMode>
    <Home lang={document.documentElement.lang === "cs" ? "cs" : "en"} />
  </StrictMode>,
);
