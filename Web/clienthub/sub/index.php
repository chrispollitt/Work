<?php
// Folder listing. The page title is taken from this folder's name
// (e.g. "career-planning" => "Career Planning"); override with 'title' if needed.
// Copy this file into any folder to list it. Engine and licence: ../listing.php
$options = [
	'ignore_file_list'   => ['index.php', 'php-error2.log'],
	'ignore_ext_list'    => [],            // show everything, including .html
	'toggle_sub_folders' => true,
];
require dirname(__DIR__) . '/listing.php';
