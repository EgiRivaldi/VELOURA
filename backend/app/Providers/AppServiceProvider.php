<?php

namespace App\Providers;

use App\Services\Auth\FirebaseTokenVerifier;
use App\Services\Auth\GooglePublicKeyFirebaseVerifier;
use App\Services\Payment\MidtransPaymentGateway;
use App\Services\Transaction\PaymentGatewayInterface;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     *
     * @return void
     */
    public function register()
    {
        $this->app->singleton(FirebaseTokenVerifier::class, function () {
            return new GooglePublicKeyFirebaseVerifier();
        });

        $this->app->bind(PaymentGatewayInterface::class, MidtransPaymentGateway::class);
    }

    /**
     * Bootstrap any application services.
     *
     * @return void
     */
    public function boot()
    {
        //
    }
}
