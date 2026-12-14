<?php
// List of workshops. Shared engine and licence: listing.php
$options = [
	'title'                => 'List of Workshops',
	'color'                => 'light',            // light | dark
	'ignore_file_list'     => ['.htaccess', 'Thumbs.db', 'ce', 'SelfCareActivityChooser', 'error_log', 'cm-resources', 'marketing-samples', 'volunteers'],
	'ignore_ext_list'      => ['html', 'mp4', 'vtt', 'php', 'log'],
	'sort_by'              => 'name_asc',         // name_asc | name_desc | date_asc | date_desc
	'toggle_sub_folders'   => false,
	'force_download'       => false,
	'ignore_empty_folders' => true,
	'only_ext'             => [],                 // folders only, no files
	'dir_requires'         => 'index.php',        // only folders that contain */index.php
	'watch_page'           => null,
	'icon_url'             => 'icons.png',
];
require __DIR__ . '/listing.php';
