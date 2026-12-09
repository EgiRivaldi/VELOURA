<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

/*
|--------------------------------------------------------------------------
| Console Routes & Scheduler — VELOURA
|--------------------------------------------------------------------------
|
| Untuk local development, jalankan `php artisan schedule:work` atau
| `php artisan veloura:expire-orders` secara manual sesuai kebutuhan.
|
*/

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('veloura:expire-orders')
    ->everyFiveMinutes()
    ->withoutOverlapping();

Schedule::command('veloura:reconcile-payments')
    ->everyFiveMinutes()
    ->withoutOverlapping();
