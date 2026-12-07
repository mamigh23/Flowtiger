<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Customer;
use App\Models\Payment;
use App\Models\Task;
use App\Services\AssistantCommandInterpreter;
use App\Services\CompanyContext;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Foundation\Auth\Access\AuthorizesRequests;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class DailyAssistantController extends Controller
{
    use AuthorizesRequests;

    public function briefing(Request $request, CompanyContext $context): JsonResponse
    {
        $this->authorize('viewAny', Task::class);

        return response()->json(['data' => $this->briefingData($request, $context)]);
    }

    private function briefingData(Request $request, CompanyContext $context): array
    {
        $today = now($context->getOrFail()->timezone)->startOfDay();
        $sections = [];
        foreach ($this->briefingQueries($today) as $section => $query) {
            $sections[$section] = [
                'count' => (clone $query)->count(),
                'tasks' => $query
                    ->when(in_array($section, ['overdue', 'plan']), fn ($q) => $q->orderBy('scheduled_date'))
                    ->when($section === 'completed', fn ($q) => $q->latest('completed_at'))
                    ->orderByRaw('CASE WHEN assigned_to = ? THEN 0 WHEN assigned_to IS NULL THEN 1 ELSE 2 END', [$request->user()->id])
                    ->orderByRaw('scheduled_time ASC NULLS LAST')->orderBy('id')
                    ->limit(3)->get(['id', 'title', 'scheduled_date', 'scheduled_time'])
                    ->map(fn (Task $task) => [
                        'id' => $task->id, 'title' => $task->title,
                        'scheduled_date' => $task->scheduled_date->toDateString(),
                        'scheduled_time' => $task->scheduled_time,
                    ]),
            ];
        }

        return [
            'name' => Str::before(trim($request->user()->name), ' '),
            'date' => $today->toDateString(),
            'voice_available' => $this->voiceAvailable(),
            'language_available' => filled(config('services.daily_assistant.key')),
            ...$sections,
        ];
    }

    public function speech(Request $request, CompanyContext $context): Response
    {
        $this->authorize('viewAny', Task::class);
        $selection = $request->validate(['section' => ['required', 'in:all,today,completed,unfinished,overdue,tomorrow,plan']])['section'];
        abort_unless($this->voiceAvailable(), 503, 'Brifing sesi yapılandırılmamış.');

        $today = now($context->getOrFail()->timezone)->startOfDay();
        $queries = $this->briefingQueries($today);
        $sections = $selection === 'all' ? ['plan', 'completed'] : [$selection];
        $lines = [];

        // Sağlayıcıya sadece görev adetleri ve sabit cümleler gider.
        foreach ($sections as $section) {
            $count = $queries[$section]->count();
            $lines[] = match ($section) {
                'today' => $count ? "Bugünün planında {$count} açık iş var." : 'Bugün için açık iş planlanmamış.',
                'completed' => $count ? "Dün tamamlanan ve hâlâ kapalı {$count} iş var." : 'Dün tamamlanan ve hâlâ kapalı iş görünmüyor.',
                'overdue' => $count ? "Geçmiş tarihe planlanmış {$count} iş hâlâ açık." : 'Geçmiş tarihten açık kalan bir iş yok.',
                'tomorrow' => $count ? "Yarın için {$count} açık iş planlanmış." : 'Yarın için açık iş planlanmamış.',
                'plan' => $count ? "Bugün ve geçmiş tarihler için {$count} açık iş var. Önce geciken işleri, ardından bugünkü planı gözden geçirelim." : 'Bugün veya geçmiş tarihler için açık iş yok. Yeni bir iş planlayabilirsin.',
                'unfinished' => $count ? "Düne planlanmış {$count} iş hâlâ açık." : 'Düne planlanıp açık kalan bir iş yok.',
            };
        }

        $voiceId = config('services.elevenlabs.voice_id');
        $http = Http::withHeaders(['xi-api-key' => config('services.elevenlabs.key')])
            ->accept('audio/mpeg')->withoutRedirecting()->connectTimeout(3)->timeout(12);
        if (PHP_OS_FAMILY === 'Windows' && defined('CURLSSLOPT_NATIVE_CA')) {
            $http->withOptions(['curl' => [CURLOPT_SSL_OPTIONS => CURLSSLOPT_NATIVE_CA]]);
        }

        try {
            $audio = $http->post('https://api.elevenlabs.io/v1/text-to-speech/'.$voiceId.'?output_format=mp3_44100_128', [
                'text' => implode(' ', $lines),
                'model_id' => config('services.elevenlabs.model'),
                'language_code' => 'tr',
            ]);
        } catch (ConnectionException) {
            abort(502, 'Brifing sesi şu anda alınamadı.');
        }

        abort_unless(
            $audio->successful() && str_starts_with((string) $audio->header('Content-Type'), 'audio/mpeg')
                && $audio->body() !== '',
            502,
            'Brifing sesi şu anda alınamadı.',
        );

        return response($audio->body(), 200, ['Content-Type' => 'audio/mpeg', 'Cache-Control' => 'private, no-store']);
    }

    private function voiceAvailable(): bool
    {
        return filled(config('services.elevenlabs.key'))
            && preg_match('/\A[a-zA-Z0-9_-]{1,64}\z/', (string) config('services.elevenlabs.voice_id')) === 1;
    }

    /** @return array<string, Builder<Task>> */
    private function briefingQueries(Carbon $today): array
    {
        $yesterday = $today->copy()->subDay();

        return [
            'today' => Task::query()->where('scheduled_date', $today->toDateString())->whereNull('completed_at'),
            'completed' => Task::query()
                ->where('completed_at', '>=', $yesterday->copy()->utc())
                ->where('completed_at', '<', $today->copy()->utc()),
            'unfinished' => Task::query()->where('scheduled_date', $yesterday->toDateString())->whereNull('completed_at'),
            'overdue' => Task::query()->where('scheduled_date', '<', $today->toDateString())->whereNull('completed_at'),
            'tomorrow' => Task::query()->where('scheduled_date', $today->copy()->addDay()->toDateString())->whereNull('completed_at'),
            'plan' => Task::query()->where('scheduled_date', '<=', $today->toDateString())->whereNull('completed_at'),
        ];
    }

    public function question(Request $request, CompanyContext $context, AssistantCommandInterpreter $interpreter): JsonResponse
    {
        $this->authorize('viewAny', Task::class);
        $input = $request->validate([
            'question' => ['required', 'string', 'max:300'],
            'follow_up' => ['nullable', 'in:create_customer,find_customer,create_task'],
            'expected_company_id' => ['nullable', 'integer', 'min:1'],
        ]);
        if (isset($input['expected_company_id'])) {
            abort_unless((int) $input['expected_company_id'] === $context->id(), 409, 'Aktif şirket değişti. Komutu tekrar ver.');
        }
        $command = $interpreter->interpret($input['question'], $input['follow_up'] ?? null);
        $intent = $command['intent'];

        if (in_array($intent, ['create_customer', 'find_customer', 'create_task'])) {
            $this->authorize($intent === 'find_customer' ? 'viewAny' : 'create', $intent === 'create_task' ? Task::class : Customer::class);
            $field = $intent === 'create_task' ? 'title' : 'name';
            if (blank($command[$field] ?? null)) {
                return response()->json(['data' => [
                    'intent' => 'clarify', 'action' => $intent,
                    'message' => $intent === 'create_task' ? 'Bugün için hangi işi planlayalım?' : 'Müşterinin adı ne?',
                ]]);
            }
        }
        if ($intent === 'find_customer') {
            $pattern = '%'.str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], trim($command['name'])).'%';
            $customers = Customer::query()->where('name', 'ilike', $pattern)
                ->orderBy('customer_no')->limit(6)->get(['id', 'name', 'customer_no']);

            return response()->json(['data' => [
                'intent' => $intent, 'customers' => $customers->take(5)->values(), 'has_more' => $customers->count() > 5,
            ]]);
        }
        if ($intent === 'create_task') {
            $day = now($context->getOrFail()->timezone);
            if (($command['day'] ?? 'today') === 'tomorrow') {
                $day->addDay();
            }

            return response()->json(['data' => [
                'intent' => $intent, 'title' => trim($command['title']),
                'scheduled_date' => $day->toDateString(), 'company_id' => $context->id(),
            ]]);
        }
        if ($intent === 'create_payment') {
            $this->authorize('create', Payment::class);
            $name = trim($command['name']);
            $customers = Customer::query()->whereRaw('lower(name) = lower(?)', [$name])
                ->orderBy('customer_no')->limit(2)->get(['id', 'name']);

            return response()->json(['data' => [
                'intent' => $intent, 'name' => $name, 'amount' => $command['amount'],
                'financial_date' => now($context->getOrFail()->timezone)->toDateString(), 'company_id' => $context->id(),
                'match' => match ($customers->count()) {
                    0 => 'missing', 1 => 'unique', default => 'multiple'
                },
                'customer' => $customers->count() === 1 ? $customers->first() : null,
            ]]);
        }
        if ($intent === 'create_customer') {
            return response()->json(['data' => ['intent' => $intent, 'name' => trim($command['name'])]]);
        }
        $data = ['intent' => $intent];
        if (in_array($intent, ['today', 'completed', 'unfinished', 'overdue', 'tomorrow', 'plan'])) {
            $data['briefing'] = $this->briefingData($request, $context);
        }

        return response()->json(['data' => $data]);
    }
}
