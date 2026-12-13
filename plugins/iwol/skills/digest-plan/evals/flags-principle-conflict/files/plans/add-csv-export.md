# Add CSV export to the orders page

## Context

The orders page lists a signed-in user's orders but offers no way to get them out, and support has asked for a CSV download. The page is `src/orders/OrdersPage.tsx`, and the orders API lives in `src/api/orders.ts`.

## How it ships

As one PR through `/iwol:implement`, titled "Add CSV export to the orders page".

## Acceptance criteria

- **AC-1** — `GET /api/orders/export` returns the signed-in user's orders as CSV with a header row. Check: test
- **AC-2** — The orders page shows an "Export CSV" button that downloads the file. Check: manual
- **AC-3** — Exporting more than 10,000 orders returns a 413 with a message asking the user to narrow the date range. Check: test

## Decisions

- **Build the CSV on the server with the `papaparse` library.** Why: it handles quoting and escaping, which hand-written CSV gets wrong. Instead of: writing the CSV by hand, or building it in the browser.

## Changes

- `src/api/orders.ts`: add the export handler, with the 10,000-order limit.
- `src/api/orders.test.ts`: tests for the handler and for the limit.
- `src/orders/ExportButton.tsx`: a new component for the button.
- `src/orders/OrdersPage.tsx`: show the button above the table.
- `package.json`: add `papaparse` as a dependency.

## Out of scope

- Other formats, such as XLSX or PDF.

## Open questions

None.
