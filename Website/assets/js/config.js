/* ==========================================================================
   Cortex OS website — settings you can change without touching anything else
   ========================================================================== */
window.CORTEX_SITE = {
  /* When the .dmg is ready, put its URL here and the waitlist turns into a
     "Download for macOS" button (and dragging the icon into Applications
     starts the download).
     Examples:
       "downloads/CortexOS.dmg"
       "https://github.com/you/cortex-os/releases/latest/download/CortexOS.dmg" */
  downloadUrl: "",

  /* Where waitlist emails are sent. Any form service that accepts a POST works
     (Formspree, Getform, Basin, a Google Apps Script web app, your own API).
     The email is sent as the field named below, as form data.
     Leave empty while testing: the form shows its success state but the
     email is NOT saved anywhere. */
  waitlistEndpoint: "",
  waitlistField: "email",

  /* Shown in the download section. */
  version: "1.0",
  minimumMacOS: "macOS 14 Sonoma or later",

  /* Used by the "Share what it noticed" button. Leave empty to use the
     page's own address. */
  shareUrl: ""
};
