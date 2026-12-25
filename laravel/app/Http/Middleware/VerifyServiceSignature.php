<?php

namespace App\Http\Middleware;

use App\Services\ServiceSignature;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class VerifyServiceSignature
{
    public function __construct(private readonly ServiceSignature $signatures)
    {
    }

    public function handle(Request $request, Closure $next): Response
    {
        $this->signatures->assertValid($request);

        return $next($request);
    }
}
