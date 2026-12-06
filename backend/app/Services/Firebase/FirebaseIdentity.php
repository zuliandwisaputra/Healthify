<?php

namespace App\Services\Firebase;

/**
 * Data user yang sudah terverifikasi dari Firebase ID token.
 */
final readonly class FirebaseIdentity
{
    public function __construct(
        public string $uid,
        public ?string $email,
        public ?string $name,
        public ?string $avatarUrl,
        public bool $emailVerified = false,
    ) {}
}
