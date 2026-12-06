<?php

namespace App\Services\Push;

/**
 * Isi satu push notification: judul, isi, data (type, route, id) dan
 * channel Android tujuan.
 */
final readonly class PushMessage
{
    /**
     * @param  array<string, string>  $data  nilai data FCM wajib berupa string
     */
    public function __construct(
        public string $title,
        public string $body,
        public array $data,
        public string $androidChannel,
    ) {}
}
