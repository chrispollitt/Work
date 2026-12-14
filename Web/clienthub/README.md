Scripts that run on the client hub website.

- `index.php` – redirects to the calendar.
- `listvideos.php` / `listworkshops.php` – directory listings; per-page settings only.
- `listing.php` – shared listing engine (keep it deployed with the two above).
- `icons.png` – file-type icon sprite used by the listings.
- `watch.php?v=<path without .mp4>` – video player; fills the window, optional `.vtt` captions.
