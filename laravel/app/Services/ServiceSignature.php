<?php

namespace App\Services;

use Illuminate\Http\Request;
use Symfony\Component\HttpKernel\Exception\AccessDeniedHttpException;

class ServiceSignature
{
    public function sign(string $rawBody, ?int $timestamp = null): array
    {
        $timestamp ??= time();
        $signature = hash_hmac('sha256', $timestamp.'.'.$rawBody, $this->secret());

        return [
            'timestamp' => (string) $timestamp,
            'signature' => $signature,
        ];
    }

    public function assertValid(Request $request): void
    {
        $timestamp = $request->header('X-Service-Timestamp');
        $signature = $request->header('X-Service-Signature');

        if (! is_string($timestamp) || ! ctype_digit($timestamp) || ! is_string($signature) || $signature === '') {
            throw new AccessDeniedHttpException('Missing service signature headers.');
        }

        $skew = abs(time() - (int) $timestamp);
        if ($skew > (int) config('beautyprint.signature_max_skew_seconds')) {
            throw new AccessDeniedHttpException('Service signature timestamp expired.');
        }

        $raw = $request->getContent();
        $expected = hash_hmac('sha256', $timestamp.'.'.$raw, $this->secret());

        if (! hash_equals($expected, $signature)) {
            throw new AccessDeniedHttpException('Invalid service signature.');
        }
    }

    private function secret(): string
    {
        $secret = (string) config('beautyprint.ai_service_shared_secret');
        if ($secret === '') {
            throw new AccessDeniedHttpException('AI service shared secret is not configured.');
        }

        return $secret;
    }
}
