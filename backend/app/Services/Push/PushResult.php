<?php

namespace App\Services\Push;

/**
 * Hasil satu kali kirim FCM ke beberapa HP.
 */
final readonly class PushResult
{
    /**
     * @param  int  $delivered  jumlah HP yang diterima FCM
     * @param  list<string>  $deadTokens  token tidak valid/tidak terdaftar (dihapus server)
     * @param  list<string>  $errors  pesan kegagalan lain (untuk diagnosis)
     */
    public function __construct(
        public int $delivered,
        public array $deadTokens = [],
        public array $errors = [],
    ) {}
}
