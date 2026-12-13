# Add CSV export to the orders page

## Context

The orders page lists a signed-in user's orders, filtered by a date range, but offers no way to get them out, and support has asked for a CSV download. The page is `src/orders/OrdersPage.tsx`. The orders API lives in `src/api/orders.ts`; its list handler already takes `from` and `to` query parameters.

## How it ships

As waves of beads through `/iwol:beads-decompose-plan`.

## Acceptance criteria

- **AC-1** — `GET /api/orders/export` returns the signed-in user's orders as CSV with a header row. Check: test
- **AC-2** — The export honours the same `from` and `to` parameters as the orders list. Check: test
- **AC-3** — Cells containing commas, quotes or line breaks are quoted, and cells starting with `=`, `+`, `-` or `@` are prefixed with `'`. Check: test
- **AC-4** — Exporting more than 10,000 orders returns a 413 with a message asking the user to narrow the date range. Check: test
- **AC-5** — Every export is recorded in the audit log with the user's id and the number of orders exported. Check: test
- **AC-6** — The orders page shows an "Export CSV" button that downloads the file for the date range on screen. Check: manual
- **AC-7** — `docs/orders.md` describes the export and its limit. Check: manual

## Decisions

- **Build the CSV on the server.** Why: the browser only has one page of orders loaded. Instead of: building it in the browser.
- **Write the CSV by hand in a small module.** Why: the repository's rule against new runtime dependencies. Instead of: a CSV library.

## Changes

- `src/api/csv.ts` (new): turn rows into CSV text, with the quoting and the formula prefix.
- `src/api/csv.test.ts` (new): tests for the quoting and the prefix.
- `src/api/orders.ts`: add the export handler, which reuses the list handler's date-range query and enforces the 10,000-order limit.
- `src/api/orders.test.ts`: tests for the handler, the date range and the limit.
- `src/orders/ExportButton.tsx` (new): the button. It sends the page's current date range and shows the server's message when the export is refused.
- `src/orders/OrdersPage.tsx`: show the button above the table.
- `docs/orders.md`: describe the export and its limit.

## Out of scope

- Other formats, such as XLSX or PDF.

## Open questions

None.
