<?php

use App\Support\BucketRoundTrip;
use App\Support\CacheRoundTrip;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('hello', [
        'greeting' => DB::table('greetings')->orderBy('id')->value('message'),
        'secretMessage' => config('demo.secret_message'),
        'database' => DB::connection()->getDatabaseName(),
        'objects' => BucketRoundTrip::run(),
        'cache' => CacheRoundTrip::run(),
    ]);
});
