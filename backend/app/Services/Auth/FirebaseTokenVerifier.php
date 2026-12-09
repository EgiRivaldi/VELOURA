<?php

namespace App\Services\Auth;

interface FirebaseTokenVerifier
{
    /**
     * Memverifikasi Firebase ID Token secara kriptografis sesuai spesifikasi resmi Firebase.
     *
     * @throws FirebaseVerificationException
     */
    public function verify(string $idToken): VerifiedFirebaseToken;
}
