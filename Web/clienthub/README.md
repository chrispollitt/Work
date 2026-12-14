Scripts that run on the client hub website.

## Files

- `index.php` â€“ redirects to the calendar.
- `listing.php` â€“ shared directory-listing engine. Must be deployed alongside the pages that use it.
- `icons.png` â€“ file-type icon sprite used by the listings.
- `listvideos.php` â€“ lists the `.mp4` files in this folder only (no sub folders). Links open in `watch.php`.
- `listworkshops.php` â€“ lists only sub folders that contain an `index.php`, skipping `cm-resources`, `marketing-samples` and `volunteers`. Links open the folder.
- `watch.php?v=<path without .mp4>` â€“ video player. Fills the window; loads `<name>.vtt` as English captions if it exists.
- `sub/index.php` â€“ example of a per-folder listing (see below).

## Listing any folder

Copy a small stub like `sub/index.php` into a folder to list its contents. The page title comes
from the folder name (`career-planning` becomes "Career Planning"), so no title is needed.

```php
<?php
$options = [
	'ignore_file_list'   => ['index.php'],
	'ignore_ext_list'    => [],   // show all file types (default hides html, vtt, php, log)
	'toggle_sub_folders' => true,
];
require dirname(__DIR__) . '/listing.php';
```

- The stub lists the folder it sits in, not the folder `listing.php` is in.
- `dirname(__DIR__)` assumes the stub is one level below `listing.php`; use `dirname(__DIR__, 2)` for two levels, and so on.
- `icons.png` is located automatically.

## Options

All optional; set them in `$options` before including `listing.php`.

| Option | Default | Meaning |
|---|---|---|
| `title` | folder name | Page title |
| `color` | `light` | `light` or `dark` |
| `ignore_file_list` | `.htaccess`, `Thumbs.db`, `.DS_Store`, `error_log` | File/folder names to hide |
| `ignore_patterns` | backups, logs, captions, dotfiles, OS/editor junk | Wildcard names always hidden, e.g. `*~`, `*.vtt`, `*.log`, `*.out`, `*.err`, `*.bak`, `.*`, `Thumbs.db`. Set your own list to replace it |
| `ignore_ext_list` | `html`, `vtt`, `php`, `log` | Extensions to hide |
| `only_ext` | all | e.g. `['mp4']` to list only those files (`[]` = no files) |
| `show_dirs` | `true` | List sub folders |
| `dir_requires` | none | List only folders containing this file, e.g. `index.php` |
| `sort_by` | `name_asc` | `name_asc`, `name_desc`, `date_asc`, `date_desc` |
| `toggle_sub_folders` | `false` | Expand sub folders inline |
| `ignore_empty_folders` | `true` | Hide empty folders |
| `force_download` | `false` | Add the `download` attribute to file links |
| `watch_page` | none | e.g. `watch.php`: open mp4 files in the player |
| `icon_url` | auto | Icon sprite URL |
| `base_dir` | requested script's folder | Folder to list |

The listing engine is based on Hal Gatewood's Free PHP File Directory Listing Script (MIT); the licence is in `listing.php`.
