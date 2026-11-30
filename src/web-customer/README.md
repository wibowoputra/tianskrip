# React + TypeScript + Vite

This template provides a minimal setup to get React working in Vite with HMR and some Oxlint rules.

Currently, two official plugins are available:

- [@vitejs/plugin-react](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react) uses [Oxc](https://oxc.rs)
- [@vitejs/plugin-react-swc](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react-swc) uses [SWC](https://swc.rs/)

## React Compiler

The React Compiler is not enabled on this template because of its impact on dev & build performances. To add it, see [this documentation](https://react.dev/learn/react-compiler/installation).

## Expanding the Oxlint configuration

If you are developing a production application, we recommend enabling type-aware lint rules by installing `tsrs` and editing `.oxlintrc.json`:

```json
{
  "$schema": "./node_modules/oxlint/configuration_schema.json",
  "plugins": ["react", "typescript", "oxc"],
  "options": {
    "typeAware": true
  },
  "rules": {
    "react/rules-of-hooks": "error",
    "react/only-export-components": ["warn", { "allowConstantExport": true }]
  }
}
```

See the [Oxlint rules documentation](https://oxc.rs/docs/guide/usage/linter/rules) for the full list of rules and categories.


Catatan:
- Test membuka Chrome yang sudah terpasang, karena unduhan Chromium dari Playwright diblokir sertifikat TLS.
- API dimock dengan page.route, jadi test tidak membutuhkan backend yang belum jalan.
- Config dibuat untuk desktop-chrome (dan mobile-chrome sudah didefinisikan). Saya baru menjalankan desktop-chrome.
- Saya belum menjalankan mobile-chrome, dan belum mengecek skenario Sumopod webhook karena itu tanggung jawab backend.
- Ada 2 file log dan hasil di folder (e2e-run.log, test-results/, playwright-report/) yang sebaiknya tidak di-commit.

Jalankan ulang dengan npx playwright test di src/web-customer. Mau saya jalankan juga project mobile-chrome?

npx playwright test di src/web-customer.
