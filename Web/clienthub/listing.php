<?php
/*
Shared directory-listing engine for listvideos.php and listworkshops.php.

Based on "Free PHP File Directory Listing Script" v1.10
Copyright (c) 2015 Hal Gatewood - MIT License
https://github.com/halgatewood/file-directory-list

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

Expected options (set by the calling script before including this file):
  title, color, ignore_file_list, ignore_ext_list, sort_by,
  ignore_patterns, toggle_sub_folders, force_download, ignore_empty_folders, only_ext, show_dirs,
  dir_requires, watch_page, icon_url
*/

$options = array_merge([
	'title'                => '',
	'color'                => 'light',            // light | dark
	'ignore_file_list'     => ['.htaccess', 'Thumbs.db', '.DS_Store', 'error_log'],
	// Wildcard patterns matched (case-insensitively) against file/folder names, always applied
	'ignore_patterns'      => [
		'*~', '*.vtt', '*.log', '*.out', '*.err',            // backups, captions, logs
		'*.tmp', '*.temp', '*.bak', '*.swp', '*.swo', '*.orig', '*.rej',
		'.*',                                                // dotfiles: .git, .env, .DS_Store, .htaccess...
		'._*', '~$*', '#*#',                                 // macOS / Office / Emacs droppings
		'Thumbs.db', 'desktop.ini', 'ehthumbs.db',
		'__MACOSX', 'node_modules', 'error_log', 'php-error*', 'nohup.out',
	],
	'ignore_ext_list'      => ['html', 'vtt', 'php', 'log'],
	'sort_by'              => 'name_asc',         // name_asc | name_desc | date_asc | date_desc
	'toggle_sub_folders'   => false,
	'force_download'       => false,
	'ignore_empty_folders' => true,
	'only_ext'             => null,               // e.g. ['mp4']: list only files with these extensions (null = all)
	'show_dirs'            => true,               // list sub folders
	'dir_requires'         => null,               // e.g. 'index.php': list only folders containing this file
	'watch_page'           => null,               // e.g. 'watch.php': mp4 links open in the player
	'icon_url'             => null,               // null = auto: icons.png next to listing.php
	'base_dir'             => null,               // null = the folder of the script that was requested
], isset($options) && is_array($options) ? $options : []);

// Folder being listed: the folder of the page that was requested (so a tiny
// index.php in any sub folder can include this file), unless overridden.
$engine_dir = realpath(__DIR__);
$base_dir   = $options['base_dir'] !== null
	? realpath($options['base_dir'])
	: realpath(dirname($_SERVER['SCRIPT_FILENAME']));
if ($base_dir === false) $base_dir = $engine_dir;
chdir($base_dir); // all relative paths below are resolved from here

// Icon sprite: find icons.png relative to the listed folder
if ($options['icon_url'] === null) {
	$rel = '';
	if (strpos($base_dir . DIRECTORY_SEPARATOR, $engine_dir . DIRECTORY_SEPARATOR) === 0) {
		$rest  = trim(str_replace('\\', '/', substr($base_dir, strlen($engine_dir))), '/');
		$depth = $rest === '' ? 0 : count(explode('/', $rest));
		$rel   = str_repeat('../', $depth);
	}
	$options['icon_url'] = $rel . 'icons.png';
}

function e($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }

function clean_title($title) { return ucwords(str_replace(['-', '_'], ' ', $title)); }

function ext($filename) { return strtolower(pathinfo($filename, PATHINFO_EXTENSION)); }

// Encode each path segment but keep the slashes
function url_path($path) { return implode('/', array_map('rawurlencode', explode('/', $path))); }

function display_size($bytes, $precision = 2)
{
	$units = ['B', 'KB', 'MB', 'GB', 'TB'];
	$bytes = max($bytes, 0);
	$pow = $bytes ? (int)floor(log($bytes) / log(1024)) : 0;
	$pow = min($pow, count($units) - 1);
	$bytes /= pow(1024, $pow);
	return round($bytes, $precision) . '<span class="fs-0-8 bold">' . $units[$pow] . '</span>';
}

function is_hidden($name, $opts)
{
	if ($name === '.' || $name === '..') return true;
	$base = strtolower(basename($name));
	foreach ($opts['ignore_patterns'] as $pattern) {
		if (fnmatch(strtolower($pattern), $base)) return true;
	}
	return in_array(basename($name), $opts['ignore_file_list'], true)
		|| in_array(ext($name), $opts['ignore_ext_list'], true);
}

// Visible entries of a directory (the same rules used for display)
function visible_items($dir, $opts)
{
	$out = [];
	foreach ((array)@scandir($dir) as $item) {
		if (!is_hidden($item, $opts)) $out[] = $item;
	}
	return $out;
}

// One pass over a directory tree: [file count, total bytes]
function dir_stats($dir)
{
	$count = 0;
	$bytes = 0;
	try {
		$it = new RecursiveIteratorIterator(
			new RecursiveDirectoryIterator($dir, FilesystemIterator::SKIP_DOTS)
		);
		foreach ($it as $f) {
			$count++;
			$bytes += $f->getSize();
		}
	} catch (Exception $ex) {
		// unreadable directory: report what we have
	}
	return [$count, $bytes];
}

function display_block($file, $opts)
{
	$file_ext = ext($file);
	$is_dir   = is_dir($file);
	if ($is_dir) $file_ext = 'dir';

	$href = url_path($file);
	$extra = '';
	if ($is_dir) {
		$href .= '/'; // open the folder's index page
	} elseif ($opts['watch_page'] && $file_ext === 'mp4') {
		$href = e($opts['watch_page']) . '?v=' . rawurlencode(substr($file, 0, -4));
	} elseif ($opts['force_download']) {
		$extra = ' download="' . e(basename($file)) . '"';
	}

	$cls = e($file_ext);
	$rtn  = '<div class="block">';
	$rtn .= '<a href="' . ($is_dir ? e($href) : $href) . '" class="' . $cls . '"' . $extra . '>';
	$rtn .= '<div class="img ' . $cls . '"></div>';
	$rtn .= '<div class="name">';
	$rtn .= '<div class="file fs-1-2 bold">' . e(basename($file)) . '</div>';

	if ($is_dir) {
		list($n, $bytes) = dir_stats($file);
		$rtn .= '<div class="data upper size fs-0-7"><span class="bold">' . $n . '</span> files</div>';
		$rtn .= '<div class="data upper size fs-0-7"><span class="bold">Size:</span> ' . display_size($bytes) . '</div>';
	} else {
		$rtn .= '<div class="data upper size fs-0-7"><span class="bold">Size:</span> ' . display_size(filesize($file)) . '</div>';
		$rtn .= '<div class="data upper modified fs-0-7"><span class="bold">Last modified:</span> ' . e(date('D. F jS, Y - h:ia', filemtime($file))) . '</div>';
	}

	$rtn .= '</div></a></div>';
	return $rtn;
}

function build_blocks($items, $folder, $opts)
{
	$dirs  = [];
	$files = [];

	foreach ($items as $item) {
		if (is_hidden($item, $opts)) continue;
		$path = $folder ? "$folder/$item" : $item;

		if (is_dir($path)) {
			if (!$opts['show_dirs']) continue;
			if ($opts['dir_requires'] !== null && !is_file("$path/" . $opts['dir_requires'])) continue;
			$dirs[] = $path;
			continue;
		}
		if (is_array($opts['only_ext']) && !in_array(ext($path), $opts['only_ext'], true)) continue;
		$files[$path] = filemtime($path);
	}

	natcasesort($dirs);
	foreach ($dirs as $dir) {
		$sub_items = visible_items($dir, $opts);

		// Skip empty folders (also skips folders whose contents are all ignored)
		if ($opts['dir_requires'] === null && $opts['ignore_empty_folders'] && !$sub_items) continue;

		echo display_block($dir, $opts);

		if ($opts['toggle_sub_folders'] && $sub_items) {
			echo '<div class="sub" data-folder="' . e(url_path($dir)) . '">';
			build_blocks($sub_items, $dir, $opts);
			echo '</div>';
		}
	}

	switch ($opts['sort_by']) {
		case 'date_asc':  asort($files);  break;
		case 'date_desc': arsort($files); break;
		case 'name_desc': $names = array_keys($files); natcasesort($names); $files = array_flip(array_reverse($names, true)); break;
		default:          $names = array_keys($files); natcasesort($names); $files = array_flip($names); break;
	}

	foreach (array_keys($files) as $file) {
		echo display_block($file, $opts);
	}
}

$title = $options['title'] !== '' ? $options['title'] : clean_title(basename($base_dir));
$dark  = $options['color'] === 'dark' ? 'dark' : 'light';
?>
<!DOCTYPE html>
<html lang="en">
<head>
	<title><?php echo e($title); ?></title>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">
	<link href="//fonts.googleapis.com/css?family=Lato:400,900&display=swap" rel="stylesheet" type="text/css" />
	<style>
		*, *:before, *:after { box-sizing: border-box; }
		body { background: #dadada; font-family: "Lato", "Helvetica Neue", Helvetica, Arial, sans-serif; font-weight: 400; font-size: 14px; line-height: 18px; padding: 0; margin: 0; }
		.wrap { max-width: 100%; width: 500px; margin: 20px auto; background: white; padding: 40px; border-radius: 3px; text-align: left; }
		@media only screen and (max-width: 700px) { .wrap { padding: 15px; margin: 10px auto; } }
		h1 { text-align: center; margin: 40px 0; font-size: 22px; font-weight: bold; color: #666; }
		a { color: #399ae5; text-decoration: none; } a:hover { color: #206ba4; }
		.block { clear: both; min-height: 50px; border-top: solid 1px #ECE9E9; }
		.block:first-child { border: none; }
		.block .img { width: 50px; height: 50px; display: block; float: left; margin-right: 10px; background: transparent url("<?php echo e($options['icon_url']); ?>") no-repeat 0 0; }
		.block .file { padding-bottom: 5px; overflow-wrap: anywhere; }
		.block .data { line-height: 1.3em; color: #666; }
		.block a { display: block; padding: 20px; transition: background 0.35s; }
		.block a:hover, .block a.open { background: #efefef; }
		.block a:focus-visible { outline: 2px solid #399ae5; outline-offset: -2px; }

		.bold { font-weight: 900; }
		.upper { text-transform: uppercase; }
		.fs-1 { font-size: 1em; } .fs-1-1 { font-size: 1.1em; } .fs-1-2 { font-size: 1.2em; } .fs-1-3 { font-size: 1.3em; } .fs-0-9 { font-size: 0.9em; } .fs-0-8 { font-size: 0.8em; } .fs-0-7 { font-size: 0.7em; }

		.jpg, .jpeg, .gif, .png { background-position: -50px 0 !important; }
		.pdf { background-position: -100px 0 !important; }
		.txt, .rtf { background-position: -150px 0 !important; }
		.xls, .xlsx { background-position: -200px 0 !important; }
		.ppt, .pptx { background-position: -250px 0 !important; }
		.doc, .docx { background-position: -300px 0 !important; }
		.zip, .rar, .tar, .gzip { background-position: -350px 0 !important; }
		.swf { background-position: -400px 0 !important; }
		.fla { background-position: -450px 0 !important; }
		.mp3 { background-position: -500px 0 !important; }
		.wav { background-position: -550px 0 !important; }
		.mp4 { background-position: -600px 0 !important; }
		.mov, .aiff, .m2v, .avi, .pict, .qif { background-position: -650px 0 !important; }
		.wmv, .mpg { background-position: -700px 0 !important; }
		.flv, .f2v { background-position: -750px 0 !important; }
		.psd { background-position: -800px 0 !important; }
		.ai { background-position: -850px 0 !important; }
		.html, .xhtml, .dhtml, .php, .asp, .css, .js, .inc { background-position: -900px 0 !important; }
		.dir { background-position: -950px 0 !important; }

		.sub { margin-left: 20px; border-left: solid 5px #ECE9E9; display: none; }
		.sub.show { display: block; }

		body.dark { background: #1d1c1c; color: #fff; }
		body.dark h1 { color: #fff; }
		body.dark .wrap { background: #2b2a2a; }
		body.dark .block { border-top: solid 1px #666; }
		body.dark .block a:hover, body.dark .block a.open { background: #000; }
		body.dark .block .data { color: #fff; }
		body.dark .sub { border-left: solid 5px #0e0e0e; }
	</style>
</head>
<body class="<?php echo $dark; ?>">
<h1><?php echo e($title); ?></h1>
<div class="wrap">
<?php
build_blocks(visible_items($base_dir, $options), false, $options);
?>
<?php if ($options['toggle_sub_folders']) { ?>
<script>
	document.querySelectorAll('a.dir').forEach(function (a) {
		a.addEventListener('click', function (e) {
			var sub = null;
			// The sub-list is the next sibling of the block that holds this link
			var next = a.parentNode.nextElementSibling;
			if (next && next.classList.contains('sub')) sub = next;
			if (!sub) return; // no sub-list: follow the link normally
			e.preventDefault();
			a.classList.toggle('open');
			sub.classList.toggle('show');
		});
	});
</script>
<?php } ?>
</div>
</body>
</html>
