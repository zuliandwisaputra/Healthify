<?php

namespace App\Services\Firebase;

use App\Contracts\FirebaseTokenVerifier;
use App\Exceptions\InvalidFirebaseTokenException;
use Illuminate\Support\Facades\Log;
use InvalidArgumentException;
use Kreait\Firebase\Contract\Auth;
use Kreait\Firebase\Exception\Auth\FailedToVerifyToken;
use Kreait\Firebase\Exception\Auth\RevokedIdToken;

/**
 * Google Sign-In (sisi server): memverifikasi Firebase ID token memakai
 * kreait/laravel-firebase. Tanda tangan, masa berlaku, project ID, dan status
 * pencabutan token dicek di server, bukan dipercaya dari aplikasi (PRD bagian 9).
 */
class KreaitFirebaseTokenVerifier implements FirebaseTokenVerifier
{
    public function __construct(private Auth $auth) {}

    public function verify(string $idToken): FirebaseIdentity
    {
        try {
            $token = $this->auth->verifyIdToken($idToken, checkIfRevoked: true, leewayInSeconds: 60);
        } catch (FailedToVerifyToken|RevokedIdToken|InvalidArgumentException $e) {
            // Penyebab asli dicatat di storage/logs/laravel.log agar mudah dilacak.
            Log::warning('Verifikasi Firebase ID token gagal', ['error' => $e->getMessage()]);

            // Saat development (APP_DEBUG=true) detailnya ikut tampil di aplikasi.
            throw new InvalidFirebaseTokenException(
                config('app.debug')
                    ? 'Login Google tidak valid. Detail: '.$e->getMessage()
                    : 'Login Google tidak valid. Silakan coba lagi.',
                $e,
            );
        }

        $claims = $token->claims();

        return new FirebaseIdentity(
            uid: (string) $claims->get('sub'),
            email: $claims->get('email'),
            name: $claims->get('name'),
            avatarUrl: $claims->get('picture'),
            emailVerified: (bool) $claims->get('email_verified', false),
        );
    }
}
