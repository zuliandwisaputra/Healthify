<?php

namespace Tests\Fakes;

use App\Contracts\PushGateway;
use App\Services\Push\PushMessage;
use App\Services\Push\PushResult;

/**
 * Pengganti FCM di tes: mencatat pesan yang "dikirim" tanpa menghubungi Firebase.
 */
class FakePushGateway implements PushGateway
{
    /** @var list<array{tokens: list<string>, message: PushMessage}> */
    public array $sent = [];

    /** @var list<string> token yang dianggap tidak valid oleh FCM */
    public array $deadTokens = [];

    public function send(array $tokens, PushMessage $message): PushResult
    {
        $this->sent[] = ['tokens' => $tokens, 'message' => $message];
        $dead = array_values(array_intersect($tokens, $this->deadTokens));

        return new PushResult(delivered: count($tokens) - count($dead), deadTokens: $dead);
    }

    /**
     * Pesan yang dikirim ke token tertentu.
     *
     * @return list<PushMessage>
     */
    public function messagesTo(string $token): array
    {
        return array_values(array_map(
            fn (array $item) => $item['message'],
            array_filter($this->sent, fn (array $item) => in_array($token, $item['tokens'], true)),
        ));
    }
}
