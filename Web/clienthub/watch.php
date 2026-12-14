<?php
// Video player. Usage: watch.php?v=<path/to/video without .mp4>
// The video must be an .mp4 inside this directory; an optional .vtt with the
// same name is loaded as English captions.

$video = null;
if (isset($_GET['v']) && is_string($_GET['v'])) {
	$name = $_GET['v'];
	// Allow only simple relative paths: letters, digits, space, . _ - and /
	if ($name !== '' && preg_match('#^[\w .\-/]+$#u', $name) && strpos($name, '..') === false) {
		$real = realpath(__DIR__ . '/' . $name . '.mp4');
		$root = realpath(__DIR__);
		if ($real !== false && is_file($real) && strpos($real, $root . DIRECTORY_SEPARATOR) === 0) {
			$video = $name;
		}
	}
}

function h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
function url_path($p) { return implode('/', array_map('rawurlencode', explode('/', $p))); }

if ($video === null) {
	http_response_code(404);
}
$has_captions = $video !== null && is_file(__DIR__ . '/' . $video . '.vtt');
$title = $video !== null ? basename($video) : 'Error';
?>
<!DOCTYPE html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">
	<title><?php echo h($title); ?></title>
<?php if ($video !== null) { ?>
	<link href="https://vjs.zencdn.net/8.16.1/video-js.min.css" rel="stylesheet">
<?php } ?>
	<style>
		html, body { height: 100%; margin: 0; }
		body { display: flex; flex-direction: column; background: #111; color: #eee; font-family: "Helvetica Neue", Helvetica, Arial, sans-serif; }
		h1 { flex: 0 0 auto; margin: 0; padding: 10px 16px; font-size: 18px; font-weight: 600; }
		/* The player takes all remaining space; video.js "fill" sizes it to this box
		   and the video letterboxes itself (object-fit: contain) to keep its aspect ratio. */
		#stage { flex: 1 1 auto; min-height: 0; position: relative; }
		#stage .video-js { width: 100%; height: 100%; }
		.message { padding: 16px; }
		.message a { color: #6cb8ff; }
	</style>
</head>
<body>
	<h1><?php echo h($title); ?></h1>
<?php if ($video !== null) { ?>
	<div id="stage">
		<video id="my-player" class="video-js vjs-big-play-centered" controls preload="auto" playsinline
			data-setup='{"fill": true, "playbackRates": [0.5, 1, 1.5, 2]}'>
			<source src="<?php echo h(url_path($video)); ?>.mp4" type="video/mp4">
<?php if ($has_captions) { ?>
			<track kind="captions" src="<?php echo h(url_path($video)); ?>.vtt" srclang="en" label="English" default>
<?php } ?>
			<p class="vjs-no-js">
				To view this video please enable JavaScript, and consider upgrading to a
				web browser that
				<a href="https://videojs.com/html5-video-support/" target="_blank" rel="noopener">supports HTML5 video</a>
			</p>
		</video>
	</div>
	<script src="https://vjs.zencdn.net/8.16.1/video.min.js"></script>
<?php } else { ?>
	<div class="message">
		<p>Video not found.</p>
		<p><a href="listvideos.php">Back to the list of videos</a></p>
	</div>
<?php } ?>
</body>
</html>
