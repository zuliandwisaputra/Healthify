<?php

namespace App\Contracts;

use App\Exceptions\InvalidFirebaseTokenException;
use App\Services\Firebase\FirebaseIdentity;

/**
 * Verifikasi Firebase ID token yang dikirim aplikasi (PRD FR-1.2).
 *
 * Dibuat sebagai interface agar feature test bisa memakai verifier palsu
 * tanpa menghubungi server Firebase.
 */
interface FirebaseTokenVerifier
{
    /**
     * @throws InvalidFirebaseTokenException jika token palsu, kedaluwarsa, atau dicabut
     */
    public function verify(string $idToken): FirebaseIdentity;
}
