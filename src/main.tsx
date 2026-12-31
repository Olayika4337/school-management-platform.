import React from "react";
import ReactDOM from "react-dom/client";
import App from "./App";
import "./styles.css";
ReactDOM.createRoot(document.getElementById("root")!).render(<React.StrictMode><App /></React.StrictMode>);\nif ("serviceWorker" in navigator && import.meta.env.PROD) {\n  window.addEventListener("load", () => { navigator.serviceWorker.register("/sw.js").catch(error => console.error("Service worker registration failed", error)); });\n}\n