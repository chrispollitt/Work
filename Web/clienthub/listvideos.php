<?php
// List of videos. Shared engine and licence: listing.php
$options = [
	'title'                => 'List of Videos',
	'color'                => 'light',            // light | dark
	'ignore_file_list'     => ['.htaccess', 'Thumbs.db', 'ce', 'SelfCareActivityChooser', 'career-planning', 'career-planning-3d', 'changing-perspectives', 'success-stories', 'error_log'],
	'ignore_ext_list'      => ['html', 'vtt', 'php', 'log'],
	'sort_by'              => 'name_asc',         // name_asc | name_desc | date_asc | date_desc
	'toggle_sub_folders'   => false,
	'force_download'       => false,
	'ignore_empty_folders' => true,
	'only_ext'             => ['mp4'],            // only mp4 files...
	'show_dirs'            => false,              // ...in this folder only
	'watch_page'           => 'watch.php',        // mp4 links open in the player; null = direct file link
	'icon_url'             => 'icons.png',
];
require __DIR__ . '/listing.php';
