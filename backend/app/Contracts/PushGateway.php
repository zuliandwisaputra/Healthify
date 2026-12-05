<?php

namespace App\Contracts;

use App\Services\Push\PushMessage;
use App\Services\Push\PushResult;

/**
 * Pengirim push notification ke perangkat (FCM). Dibuat sebagai interface
 * agar tes memakai pengirim palsu tanpa menghubungi Firebase.
 */
interface PushGateway
{
    /**
     * Kirim satu pesan ke beberapa token FCM sekaligus.
     *
     * @param  list<string>  $tokens
     */
    public function send(array $tokens, PushMessage $message): PushResult;
}
